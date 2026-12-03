import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart' show formatFechaHora, formatNumeroPy;
import '../../auth/application/auth_controller.dart';
import '../../expedicion/presentation/configuracion_carga_screen.dart';
import '../../expedicion/presentation/expedicion_detalle_screen.dart';
import '../../expedicion/presentation/remision_subpedido_screen.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';
import 'agregar_item_subpedido_screen.dart';
import 'subpedido_info_screen.dart';
import 'subpedido_item_detalle_screen.dart';
import 'subpedido_items_ayuda.dart';
import 'subpedido_observaciones_screen.dart';
import 'widgets/cargar_estandar_en_subpedido_sheet.dart';

/// Ítems de un subpedido — se llega tocando una fila de subpedido en
/// `PedidoInfoScreen`, mismo alcance que la tabla de ítems de la web
/// (`ItemsTable.jsx` en `/ventas/pedidos/:id`): producto, cantidad y estado.
/// De solo lectura salvo la única acción de estado que soporta esta app:
/// confirmar un subpedido en BORRADOR (ver `_confirmar`) y adjuntar el Excel
/// del cliente (ver `_adjuntarExcel`; solo se sube, se carga desde la web) —
/// "Descargar" sigue sin implementar.
class SubpedidoItemsScreen extends ConsumerStatefulWidget {
  const SubpedidoItemsScreen({
    super.key,
    required this.idPedidoSubpedido,
    this.idPedido,
    this.tipoNombre,
    this.estadoSubpedido,
    this.rowVersion,
  });

  final int idPedidoSubpedido;

  /// Pedido dueño de este subpedido — sin esto no se puede invalidar
  /// `pedidoSubpedidosProvider`/`pedidoInfoProvider` al confirmar, así que
  /// `PedidoInfoScreen` seguiría mostrando el subpedido en BORRADOR (con
  /// datos cacheados) al volver atrás hasta que algo más refresque esos
  /// providers.
  final int? idPedido;
  final String? tipoNombre;
  final String? estadoSubpedido;

  /// `row_version` del subpedido — `expected_version` para `POST .../confirmar`
  /// (control de concurrencia optimista). Llega desde el `SubpedidoResumen`
  /// que manda `PedidoInfoScreen` por `extra`; sin él no se puede confirmar.
  final int? rowVersion;

  @override
  ConsumerState<SubpedidoItemsScreen> createState() =>
      _SubpedidoItemsScreenState();
}

class _SubpedidoItemsScreenState extends ConsumerState<SubpedidoItemsScreen> {
  final _busquedaController = TextEditingController();
  String _busqueda = '';

  // Estado local del subpedido — arranca con lo que llegó por navegación y
  // se actualiza en memoria al confirmar, para que el badge del appbar y el
  // botón de acción reflejen el cambio sin tener que volver a pedir el
  // pedido completo (esta pantalla no tiene un provider de cabecera propio).
  late String? _estado = widget.estadoSubpedido;
  bool _confirmando = false;
  bool _subiendoExcel = false;

  /// Mismos estados en que la web ofrece "Cargar desde Excel"
  /// (ESTADOS_PERMITEN_EXCEL en subpedido_excel_app_service.py).
  static const _estadosPermitenExcel = {
    'BORRADOR',
    'CONFIRMADO',
    'PICKING',
    'CONTROL',
    'CONTROLADO',
    'EN_CARGA',
  };

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  /// Abre el detalle del ítem (nuestro vs. cliente + cambiar producto). Si
  /// se cambió el producto, recarga la lista.
  Future<void> _abrirDetalleItem(SubpedidoItemResumen item) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            SubpedidoItemDetalleScreen(item: item, estadoSubpedido: _estado),
      ),
    );
    // Siempre, no solo si volvió con `true`: un cambio de producto puede
    // quedar aplicado en el backend aunque la respuesta haya sido un error.
    if (mounted)
      ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
  }

  /// "Cargar camión": subpedido CONTROLADO → abre "Configuración de carga"
  /// (móvil, lugar, choferes, modo). Si quedó EN_CARGA, sigue directo a la
  /// pantalla del checklist de carga.
  Future<void> _cargarCamion() async {
    final nuevoEstado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ConfiguracionCargaScreen(
          idPedidoSubpedido: widget.idPedidoSubpedido,
        ),
      ),
    );
    if (nuevoEstado == null || !mounted) return;
    setState(() => _estado = nuevoEstado);
    ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
    if (widget.idPedido != null)
      ref.invalidate(pedidoSubpedidosProvider(widget.idPedido!));
    if (nuevoEstado == 'EN_CARGA') await _irACarga();
  }

  Future<void> _irACarga() async {
    final nuevoEstado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ExpedicionDetalleScreen(
          idPedidoSubpedido: widget.idPedidoSubpedido,
        ),
      ),
    );
    if (!mounted) return;
    if (nuevoEstado != null) setState(() => _estado = nuevoEstado);
    ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
    if (widget.idPedido != null)
      ref.invalidate(pedidoSubpedidosProvider(widget.idPedido!));
  }

  Future<void> _confirmar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar subpedido'),
        content: const Text(
          'Se crean las reservas de stock de todos los ítems. Los que no '
          'tengan stock disponible quedan marcados para esperar reposición. '
          '¿Confirmar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmar != true || widget.rowVersion == null) return;

    setState(() => _confirmando = true);
    try {
      final repo = ref.read(pedidosRepositoryProvider);
      final resultado = await repo.confirmarSubpedido(
        idPedidoSubpedido: widget.idPedidoSubpedido,
        expectedVersion: widget.rowVersion!,
      );

      // Regla de fulfillment simplificada para esta app: todo ítem que la
      // confirmación dejó sin stock (cantidad_pendiente > 0) se marca
      // "esperar" automáticamente, sin pedirle al usuario que elija entre
      // combinar/sustituir/compra externa/eliminar como hace la web.
      if (resultado.idsItemsSinStock.isNotEmpty) {
        await repo.aplicarDecisionEsperar(
          idPedidoSubpedido: widget.idPedidoSubpedido,
          idsItems: resultado.idsItemsSinStock,
        );
      }

      if (!mounted) return;
      setState(() => _estado = resultado.nuevoEstado);
      ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
      // `PedidoInfoScreen` sigue montado debajo (autoDispose no lo libera
      // mientras siga escuchando) con el `SubpedidoResumen` viejo cacheado
      // (BORRADOR) — sin invalidar acá, al volver atrás con la flecha se ve
      // el estado desactualizado hasta que algo más dispare un refresco.
      if (widget.idPedido != null) {
        ref.invalidate(pedidoSubpedidosProvider(widget.idPedido!));
        ref.invalidate(pedidoInfoProvider(widget.idPedido!));
      }

      final cantSinStock = resultado.idsItemsSinStock.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cantSinStock == 0
                ? 'Subpedido confirmado'
                : 'Subpedido confirmado — $cantSinStock ítem${cantSinStock != 1 ? 's' : ''} '
                      'en espera de stock',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _confirmando = false);
    }
  }

  /// Sube el Excel del cliente al subpedido. No se procesa acá: al abrir el
  /// subpedido en la web aparece un aviso para cargarlo con el wizard.
  Future<void> _adjuntarExcel() async {
    final PlatformFile? archivo;
    try {
      // FileType.any + validación propia: el filtro por extensión de Android
      // depende de que reconozca el MIME de .xlsm.
      archivo = await FilePicker.pickFile();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo abrir el selector: ${describeError(e)}'),
        ),
      );
      return;
    }
    if (archivo == null || !mounted) return;

    final ext = (archivo.extension ?? '').toLowerCase();
    if (ext != 'xlsx' && ext != 'xlsm') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elegí un archivo Excel (.xlsx o .xlsm)')),
      );
      return;
    }

    setState(() => _subiendoExcel = true);
    try {
      final bytes = await archivo.readAsBytes();
      await ref
          .read(pedidosRepositoryProvider)
          .subirExcelSubpedido(
            idPedidoSubpedido: widget.idPedidoSubpedido,
            bytes: bytes,
            nombreArchivo: archivo.name,
          );
      if (!mounted) return;
      ref.invalidate(
        subpedidoExcelsPendientesProvider(widget.idPedidoSubpedido),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Excel "${archivo.name}" adjuntado. Se carga desde la PC al abrir el subpedido.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _subiendoExcel = false);
    }
  }

  bool _eliminandoExcel = false;

  /// Estados en que `.../items/agregar` acepta un ítem nuevo (hasta EN_CARGA;
  /// CONTROL/CONTROLADO bloqueados en el backend por ahora).
  static const _estadosAgregarItem = {
    'BORRADOR',
    'CONFIRMADO',
    'PICKING',
    'EN_CARGA',
  };

  /// Estados en los que todavía no hay picking ni asignación: ⋮ → Información
  /// no se ofrece.
  static const _estadosSinInformacion = {'BORRADOR', 'CONFIRMADO', 'ANULADO'};

  /// Estados en los que la app ofrece anular con `pedidos.editar`.
  static const _estadosAnulables = {
    'BORRADOR',
    'CONFIRMADO',
    'PICKING',
    'CONTROL',
    'EN_CARGA',
  };

  /// Ya expedido: la mercadería salió. El backend no devuelve stock y, si
  /// hay productos que manejan stock, exige además `pedidos.anular_expedido`
  /// (ver `ESTADOS_EXPEDIDOS` en subpedido_confirmacion_anulacion_reac.py).
  /// La app solo lo ofrece a quien tiene ese permiso.
  static const _estadosExpedidos = {
    'EN_ENTREGA',
    'ENTREGADO',
    'PEND_FACTURAR',
    'FACTURADO',
  };
  static const _permisoAnularExpedido = 'pedidos.anular_expedido';

  /// Estados donde ya pudo haber producto retirado de su ubicación.
  static const _estadosConPicking = {'PICKING', 'CONTROL', 'EN_CARGA'};

  bool _anulando = false;

  /// Anula el subpedido (mismo endpoint que la web): libera las reservas de
  /// stock, lo ya pickeado vuelve a una ubicación REACOMODO y se cierran las
  /// zonas de picking abiertas. Si era el último subpedido vivo, el pedido
  /// también queda anulado.
  Future<void> _anularSubpedido() async {
    // El diálogo es dueño de su TextEditingController (lo libera en su
    // dispose, cuando terminó la animación de salida). Liberarlo acá apenas
    // vuelve `showDialog` rompía: el TextField seguía usándolo mientras el
    // diálogo se animaba al cerrarse (pantalla roja).
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => _AnularSubpedidoDialog(
        expedido: _estadosExpedidos.contains(_estado),
        conPicking: _estadosConPicking.contains(_estado),
      ),
    );
    if (motivo == null || !mounted) return;

    setState(() => _anulando = true);
    final repo = ref.read(pedidosRepositoryProvider);
    try {
      // row_version fresco: el que llegó por navegación queda viejo si en
      // esta misma pantalla se confirmó o cargó algo.
      var version = widget.rowVersion;
      if (widget.idPedido != null) {
        final subs = await repo.subpedidosDe(widget.idPedido!);
        for (final s in subs) {
          if (s.idPedidoSubpedido == widget.idPedidoSubpedido) {
            version = s.rowVersion;
            break;
          }
        }
      }
      if (version == null) {
        throw StateError(
          'No se pudo leer la versión del subpedido. Volvé atrás y reintentá.',
        );
      }

      final resultado = await repo.anularSubpedido(
        idPedidoSubpedido: widget.idPedidoSubpedido,
        expectedVersion: version,
        observacion: motivo.isEmpty ? null : motivo,
      );
      if (!mounted) return;
      setState(() => _estado = 'ANULADO');
      ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
      if (widget.idPedido != null) {
        ref.invalidate(pedidoSubpedidosProvider(widget.idPedido!));
        ref.invalidate(pedidoInfoProvider(widget.idPedido!));
      }
      ref.invalidate(pedidosSeguimientoProvider);

      final partes = <String>[
        resultado.pedidoAnulado
            ? 'Subpedido eliminado — el pedido quedó anulado'
            : 'Subpedido eliminado',
        if (resultado.productosReacomodados > 0)
          '${resultado.productosReacomodados} producto${resultado.productosReacomodados != 1 ? 's' : ''} '
              'a reacomodo',
      ];
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(partes.join(' · '))));
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is StateError ? e.message : describeError(e))),
      );
    } finally {
      if (mounted) setState(() => _anulando = false);
    }
  }

  /// Elimina el Excel adjuntado (queda DESCARTADO, ya no aparece en la web).
  Future<void> _eliminarExcel(SubpedidoExcelAdjunto excel) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Excel'),
        content: Text(
          '¿Eliminar "${excel.nombreOriginal}"? Ya no se va a poder cargar '
          'desde la PC.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() => _eliminandoExcel = true);
    try {
      await ref
          .read(pedidosRepositoryProvider)
          .eliminarExcelSubpedido(excel.id);
      if (!mounted) return;
      ref.invalidate(
        subpedidoExcelsPendientesProvider(widget.idPedidoSubpedido),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Excel eliminado')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _eliminandoExcel = false);
    }
  }

  /// Carga en ESTE subpedido los productos de un estándar del cliente.
  Future<void> _cargarDesdeEstandar(int idCliente) async {
    final idSucursal = widget.idPedido == null
        ? null
        : ref
              .read(pedidoInfoProvider(widget.idPedido!))
              .value
              ?.idClienteSucursal;
    final cargados = await abrirCargarEstandarEnSubpedidoSheet(
      context,
      ref.read(pedidosRepositoryProvider),
      idCliente: idCliente,
      idClienteSucursal: idSucursal,
      idPedidoSubpedido: widget.idPedidoSubpedido,
      tipoNombreActual: widget.tipoNombre,
    );
    if (cargados == null || !mounted) return;
    ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
    if (widget.idPedido != null) {
      ref.invalidate(pedidoSubpedidosProvider(widget.idPedido!));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$cargados producto${cargados != 1 ? 's' : ''} cargado${cargados != 1 ? 's' : ''} desde el estándar',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(subpedidoItemsProvider(widget.idPedidoSubpedido));
    final usuario = ref.watch(authControllerProvider).value;
    // Sin ítems no hay nada que confirmar (ni reservas que crear).
    final tieneItems = async.value?.isNotEmpty ?? false;
    final puedeConfirmar =
        (usuario?.tienePermiso('pedidos.editar') ?? false) &&
        _estado == 'BORRADOR' &&
        widget.rowVersion != null &&
        tieneItems;
    // Cargar ítems = mismo permiso que el alta de ítems en el back
    // (`POST /pedidos/items` pide pedidos.crear).
    final puedeCargarItems = usuario?.tienePermiso('pedidos.crear') ?? false;
    final puedeAdjuntarExcel =
        puedeCargarItems && _estadosPermitenExcel.contains(_estado);
    final sinItems = async.value?.isEmpty ?? false;
    // El estándar se carga solo en BORRADOR (ver
    // estandar_cargar_en_subpedido); necesita el cliente del pedido.
    final idCliente = widget.idPedido == null
        ? null
        : ref.watch(pedidoInfoProvider(widget.idPedido!)).value?.idCliente;
    final puedeCargarEstandar =
        puedeCargarItems && _estado == 'BORRADOR' && idCliente != null;
    // Anular = `pedidos.editar`, igual que el backend y la web.
    // Ya expedido: además el permiso especial.
    final puedeEditarPedidos = usuario?.tienePermiso('pedidos.editar') ?? false;
    final puedeAnular =
        puedeEditarPedidos &&
        (_estadosAnulables.contains(_estado) ||
            (_estadosExpedidos.contains(_estado) &&
                (usuario?.tienePermiso(_permisoAnularExpedido) ?? false)));

    final excelsPendientes = puedeAdjuntarExcel
        ? ref
                  .watch(
                    subpedidoExcelsPendientesProvider(widget.idPedidoSubpedido),
                  )
                  .value ??
              const <SubpedidoExcelAdjunto>[]
        : const <SubpedidoExcelAdjunto>[];

    // Agregar ítem: solo con el subpedido ya cargado (si está vacío se usan
    // las opciones de carga de la pantalla) y con permiso propio, igual que
    // el backend (`.../items/agregar`).
    final puedeAgregarItem =
        tieneItems &&
        _estadosAgregarItem.contains(_estado) &&
        (usuario?.tienePermiso('pedidos.editar') ?? false) &&
        (usuario?.tienePermiso('pedidos.item_agregar') ?? false);

    // Cargar camión: subpedido ya controlado (apto para cargar) + mismo
    // permiso que el backend de expedición. EN_CARGA: retomar el checklist.
    final puedeExpedir =
        usuario?.tienePermiso('pedidos_subpedidos.expedir') ?? false;
    final puedeCargarCamion = puedeExpedir && _estado == 'CONTROLADO';
    final puedeCargarPerm =
        usuario?.tienePermiso('pedidos_subpedidos.cargar') ?? false;
    final puedeContinuarCarga =
        (puedeExpedir || puedeCargarPerm) && _estado == 'EN_CARGA';
    // Remisión (descargar / imprimir) una vez cargado el camión.
    final puedeRemision =
        _estadosExpedidos.contains(_estado) &&
        (puedeExpedir ||
            puedeCargarPerm ||
            (usuario?.tienePermiso('pedidos_subpedidos.entregar') ?? false));

    // Información solo tiene sentido cuando ya hay picking/asignación.
    final conInformacion =
        _estado != null && !_estadosSinInformacion.contains(_estado);
    // Puntito rojo: el subpedido tiene alguna observación.
    final tieneObs =
        (ref
                .watch(subpedidoObservacionesProvider(widget.idPedidoSubpedido))
                .value
                ?.total ??
            0) >
        0;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tipoNombre ?? 'Ítems del subpedido'),
        actions: [
          if (_estado != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(child: _EstadoBadge(estado: _estado!)),
            ),
          if (_subiendoExcel || _anulando)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          PopupMenuButton<String>(
            icon: tieneObs
                ? const _ConPuntoRojo(child: Icon(Icons.more_vert))
                : const Icon(Icons.more_vert),
            onSelected: (valor) {
              if (valor == 'informacion') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubpedidoInfoScreen(
                      idPedidoSubpedido: widget.idPedidoSubpedido,
                      titulo: widget.tipoNombre,
                    ),
                  ),
                );
                return;
              }
              if (valor == 'observaciones') {
                Navigator.of(context)
                    .push(
                      MaterialPageRoute<void>(
                        builder: (_) => SubpedidoObservacionesScreen(
                          idPedidoSubpedido: widget.idPedidoSubpedido,
                          titulo: widget.tipoNombre,
                        ),
                      ),
                    )
                    .then((_) {
                      // Puede haber dejado una nota: refresca el puntito rojo.
                      if (mounted)
                        ref.invalidate(
                          subpedidoObservacionesProvider(
                            widget.idPedidoSubpedido,
                          ),
                        );
                    });
                return;
              }
              if (valor == 'ayuda') {
                abrirAyudaItemsSubpedido(context);
                return;
              }
              if (valor == 'agregar') {
                Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => AgregarItemSubpedidoScreen(
                      idPedidoSubpedido: widget.idPedidoSubpedido,
                      estadoSubpedido: _estado,
                    ),
                  ),
                );
                return;
              }
              if (valor == 'excel') {
                _adjuntarExcel();
                return;
              }
              if (valor == 'anular') {
                _anularSubpedido();
                return;
              }
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Próximamente')));
            },
            itemBuilder: (context) => [
              if (puedeAgregarItem) ...[
                const PopupMenuItem(
                  value: 'agregar',
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_circle_outline,
                        size: 20,
                        color: AppColors.accentDark,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Agregar ítem',
                        style: TextStyle(
                          color: AppColors.accentDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
              ],
              if (conInformacion)
                const PopupMenuItem(
                  value: 'informacion',
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 20, color: AppColors.sub),
                      SizedBox(width: 10),
                      Text('Información'),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'observaciones',
                child: Row(
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 20,
                      color: AppColors.sub,
                    ),
                    const SizedBox(width: 10),
                    tieneObs
                        ? const _ConPuntoRojo(
                            child: Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: Text('Observaciones'),
                            ),
                          )
                        : const Text('Observaciones'),
                  ],
                ),
              ),
              // Adjuntar Excel / Descargar: solo mientras el subpedido no tiene ítems.
              if (!tieneItems) ...[
                const PopupMenuDivider(),
                if (puedeAdjuntarExcel)
                  PopupMenuItem(
                    value: 'excel',
                    enabled: !_subiendoExcel,
                    child: const Text('Adjuntar Excel'),
                  ),
                const PopupMenuItem(
                  value: 'descargar',
                  child: Text('Descargar'),
                ),
              ],
              if (puedeAnular) ...[
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'anular',
                  enabled: !_anulando,
                  child: const Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: AppColors.erTx,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Eliminar subpedido',
                        style: TextStyle(color: AppColors.erTx),
                      ),
                    ],
                  ),
                ),
              ],
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'ayuda',
                child: Row(
                  children: [
                    Icon(Icons.help_outline, size: 20, color: AppColors.sub),
                    SizedBox(width: 10),
                    Text('Ayuda'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: puedeRemision && !puedeConfirmar
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RemisionSubpedidoScreen(
                        idPedidoSubpedido: widget.idPedidoSubpedido,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined, size: 20),
                  label: const Text('Remisión (descargar / imprimir)'),
                ),
              ),
            )
          : puedeCargarCamion || puedeContinuarCarga
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: ElevatedButton.icon(
                  onPressed: puedeCargarCamion ? _cargarCamion : _irACarga,
                  icon: const Icon(Icons.local_shipping_outlined, size: 20),
                  label: Text(
                    puedeCargarCamion
                        ? 'Cargar camión'
                        : 'Continuar carga del camión',
                  ),
                ),
              ),
            )
          : puedeConfirmar
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: ElevatedButton.icon(
                  onPressed: _confirmando ? null : _confirmar,
                  icon: _confirmando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline, size: 20),
                  label: Text(
                    _confirmando ? 'Confirmando...' : 'Confirmar subpedido',
                  ),
                ),
              ),
            )
          : null,
      body: Column(
        children: [
          // Con el subpedido vacío el Excel se muestra grande en el cuerpo
          // (_ExcelAdjuntoVacio); el banner es para cuando ya hay ítems.
          if (!sinItems)
            for (final ex in excelsPendientes) _ExcelAdjuntoBanner(excel: ex),
          if (!sinItems)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: TextField(
                controller: _busquedaController,
                onChanged: (v) =>
                    setState(() => _busqueda = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Buscar producto...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    describeError(e),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.erTx),
                  ),
                ),
              ),
              data: (items) {
                final filtrados = _busqueda.isEmpty
                    ? items
                    : items
                          .where(
                            (i) =>
                                i.productoNombre.toLowerCase().contains(
                                  _busqueda,
                                ) ||
                                (i.codigoInterno?.toLowerCase().contains(
                                      _busqueda,
                                    ) ??
                                    false) ||
                                (i.productoClienteFinal?.toLowerCase().contains(
                                      _busqueda,
                                    ) ??
                                    false),
                          )
                          .toList();

                if (items.isEmpty) {
                  if (!puedeAdjuntarExcel && !puedeCargarEstandar) {
                    return const _SinPermisoCargaCard();
                  }
                  // Excel ya subido: en lugar de las opciones, se muestra el
                  // Excel con la opción de eliminarlo.
                  if (excelsPendientes.isNotEmpty) {
                    return _ExcelAdjuntoVacio(
                      excel: excelsPendientes.first,
                      eliminando: _eliminandoExcel,
                      onEliminar: () => _eliminarExcel(excelsPendientes.first),
                    );
                  }
                  return _OpcionesCargaVacia(
                    excelYaAdjuntado: excelsPendientes.isNotEmpty,
                    subiendoExcel: _subiendoExcel,
                    onSubirExcel: puedeAdjuntarExcel ? _adjuntarExcel : null,
                    onCargarEstandar: puedeCargarEstandar
                        ? () => _cargarDesdeEstandar(idCliente)
                        : null,
                  );
                }
                if (filtrados.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Sin resultados',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ),
                  );
                }
                final filas = _ordenarConVinculos(filtrados);
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: filas.length,
                  // Un agregado va pegado a su principal (menos espacio).
                  separatorBuilder: (_, i) =>
                      SizedBox(height: filas[i + 1].hijo ? 6 : 10),
                  itemBuilder: (context, i) => _ItemTile(
                    item: filas[i].item,
                    hijo: filas[i].hijo,
                    onTap: () => _abrirDetalleItem(filas[i].item),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Orden de la lista: cada ítem en su `orden`, y justo debajo los que
/// salieron de él (reemplazo / compra externa de lo que faltaba). Si el
/// principal no está en la lista (filtrado por la búsqueda o dado de baja),
/// el agregado se muestra suelto en su lugar.
List<({SubpedidoItemResumen item, bool hijo})> _ordenarConVinculos(
  List<SubpedidoItemResumen> items,
) {
  final ids = {for (final i in items) i.idPedidoSubpedidoItem};
  final hijosDe = <int, List<SubpedidoItemResumen>>{};
  for (final i in items) {
    final origen = i.idItemOrigen;
    if (origen != null && ids.contains(origen)) {
      hijosDe.putIfAbsent(origen, () => []).add(i);
    }
  }
  final resultado = <({SubpedidoItemResumen item, bool hijo})>[];
  for (final i in items) {
    final esHijo = i.idItemOrigen != null && ids.contains(i.idItemOrigen);
    if (esHijo) continue;
    resultado.add((item: i, hijo: false));
    for (final h
        in hijosDe[i.idPedidoSubpedidoItem] ?? const <SubpedidoItemResumen>[]) {
      resultado.add((item: h, hijo: true));
    }
  }
  return resultado;
}

/// Punto rojo arriba a la derecha (hay observaciones en el subpedido).
class _ConPuntoRojo extends StatelessWidget {
  const _ConPuntoRojo({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tarjeta de un ítem (una sola para todos los casos):
///
///   ▌ Producto nuestro ··························  20  Kg
///   ▌ Como lo pide el cliente ····················  20  kg   ← gris, solo si difiere
///   ▌ (● Reservado)  📝 observación…
///   ▌ ⚠ Pickeado 20 de 33.333 · faltan …                    ← solo si falta
///
/// La franja de la izquierda toma el color del estado. Nombre / cantidad /
/// unidad del cliente quedan alineados exactamente debajo de los nuestros
/// (Table de 3 columnas). Sin código interno (lo pidió el usuario).
class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item, required this.onTap, this.hijo = false});

  final SubpedidoItemResumen item;
  final VoidCallback onTap;

  /// Salió de otro ítem (reemplazo / compra externa del faltante): va con
  /// sangría debajo del principal.
  final bool hijo;

  // Naranja medio (reemplazo) y amarillo (compra externa).
  static const _naranjaFondo = Color(0xFFFFE8D1);
  static const _naranjaBorde = Color(0xFFF5B27A);
  static const _naranjaTexto = Color(0xFF9A4A0B);
  static const _amarilloFondo = Color(0xFFFEF3C7);
  static const _amarilloBorde = Color(0xFFF4D35E);
  static const _amarilloTexto = Color(0xFF854D0E);

  static const _estiloNuestro = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
  static const _estiloCliente = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );

  @override
  Widget build(BuildContext context) {
    final estadoMostrado = item.compraExterna ? 'COMPRA_EXTERNA' : item.estado;
    final visual = _EstadoVisual.de(estadoMostrado);
    final unidad = item.unidadSimbolo ?? item.unidadNombre ?? '';
    final cantidad = formatNumeroPy(item.cantidad);

    // Línea del cliente: solo si dice algo distinto a lo nuestro.
    final base = item.productoClienteFinal;
    final productoCliente = base == null
        ? null
        : (item.marcaCliente != null ? '$base - ${item.marcaCliente}' : base);
    final unidadCliente = item.unidadClienteFinal ?? unidad;
    final mostrarCliente =
        productoCliente != null &&
        (productoCliente.toLowerCase() != item.productoNombre.toLowerCase() ||
            unidadCliente.toLowerCase() != unidad.toLowerCase());

    final observacion = item.observacionPropia;

    // Colores según de dónde salió el ítem.
    final esReemplazo = item.tipoVinculo == 'REEMPLAZO';
    final esCompraExterna = item.compraExterna;
    final Color fondo = esReemplazo
        ? _naranjaFondo
        : (esCompraExterna ? _amarilloFondo : Colors.white);
    final Color? borde = esReemplazo
        ? _naranjaBorde
        : (esCompraExterna ? _amarilloBorde : null);
    final String? etiquetaVinculo = !hijo
        ? (esCompraExterna ? 'Compra externa' : null)
        : (esReemplazo
              ? 'Reemplazo de lo que faltaba'
              : (esCompraExterna ? 'Compra externa de lo que faltaba' : null));
    final Color colorVinculo = esReemplazo ? _naranjaTexto : _amarilloTexto;

    final tarjeta = Material(
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: borde == null ? BorderSide.none : BorderSide(color: borde),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        // Franja de color del estado superpuesta (Positioned): no participa
        // del cálculo de alto. Antes era un Row dentro de IntrinsicHeight, y
        // con la Table alineada por baseline el alto intrínseco salía
        // apenas menor que el real → "RenderFlex overflowed by 0.05 pixels".
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 4,
                color: visual.fg.withValues(alpha: 0.55),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (etiquetaVinculo != null) ...[
                    Row(
                      children: [
                        Icon(
                          esReemplazo
                              ? Icons.find_replace
                              : Icons.shopping_cart_outlined,
                          size: 14,
                          color: colorVinculo,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          etiquetaVinculo.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: colorVinculo,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  Table(
                    columnWidths: const {
                      0: FlexColumnWidth(),
                      1: IntrinsicColumnWidth(),
                      2: IntrinsicColumnWidth(),
                    },
                    defaultVerticalAlignment:
                        TableCellVerticalAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      TableRow(
                        children: [
                          Text(item.productoNombre, style: _estiloNuestro),
                          Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text(
                              cantidad,
                              textAlign: TextAlign.right,
                              style: _estiloNuestro.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              unidad,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.sub,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (mostrarCliente)
                        TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    const WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: Icon(
                                          Icons.person_outline,
                                          size: 14,
                                          color: AppColors.faint,
                                        ),
                                      ),
                                    ),
                                    TextSpan(text: productoCliente),
                                    if (item.observacionCliente != null)
                                      const WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Padding(
                                          padding: EdgeInsets.only(left: 5),
                                          child: Icon(
                                            Icons.sticky_note_2_outlined,
                                            size: 14,
                                            color: AppColors.waTx,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                style: _estiloCliente,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 12, top: 4),
                              child: Text(
                                cantidad,
                                textAlign: TextAlign.right,
                                style: _estiloCliente.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 4),
                              child: Text(
                                unidadCliente,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _EstadoBadge(estado: estadoMostrado),
                      if (observacion != null) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chat_bubble_outline,
                          size: 14,
                          color: AppColors.faint,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            observacion,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.sub,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ] else
                        const Spacer(),
                      const Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: AppColors.faint,
                      ),
                    ],
                  ),
                  if (item.pickeoIncompleto) ...[
                    const SizedBox(height: 8),
                    _AvisoPickeoIncompleto(item: item, unidad: unidad),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (!hijo) return tarjeta;
    // Agregado: con sangría y un conector "↳" que lo une al principal.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, top: 14, right: 4),
          child: Icon(
            Icons.subdirectory_arrow_right,
            size: 20,
            color: borde ?? AppColors.faint,
          ),
        ),
        Expanded(child: tarjeta),
      ],
    );
  }
}

/// "Pickeado 20 de 33.333 · faltan 33.313" — el ítem figura pickeado pero
/// se pickeó menos de lo pedido (no había stock para todo).
class _AvisoPickeoIncompleto extends StatelessWidget {
  const _AvisoPickeoIncompleto({required this.item, required this.unidad});

  final SubpedidoItemResumen item;
  final String? unidad;

  @override
  Widget build(BuildContext context) {
    final u = (unidad == null || unidad!.isEmpty) ? '' : ' $unidad';
    final falta = item.cantidad - item.cantidadPickeada;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 14,
            color: AppColors.alertTx,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Pickeado ${formatNumeroPy(item.cantidadPickeada)} de ${formatNumeroPy(item.cantidad)}$u · '
              'faltan ${formatNumeroPy(falta)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.alertTx,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmación de "Eliminar subpedido" con motivo opcional. Devuelve el
/// motivo (`''` si no escribió nada) o null si canceló. Es dueño de su
/// controller para liberarlo recién cuando el diálogo terminó de cerrarse.
class _AnularSubpedidoDialog extends StatefulWidget {
  const _AnularSubpedidoDialog({
    required this.expedido,
    required this.conPicking,
  });

  final bool expedido;
  final bool conPicking;

  @override
  State<_AnularSubpedidoDialog> createState() => _AnularSubpedidoDialogState();
}

class _AnularSubpedidoDialogState extends State<_AnularSubpedidoDialog> {
  final _motivo = TextEditingController();

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eliminar subpedido'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.expedido) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.waBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Este subpedido ya salió del depósito. Al anularlo el stock '
                'NO vuelve: si la mercadería regresa, cargala con un ajuste de stock.',
                style: TextStyle(
                  color: AppColors.waTx,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            widget.expedido
                ? 'Se anula el subpedido. No se puede deshacer desde la app.'
                : widget.conPicking
                ? 'Se anula el subpedido y se liberan sus reservas de stock. '
                      'Lo que ya se pickeó vuelve a la ubicación de reacomodo '
                      'para guardarlo. No se puede deshacer desde la app.'
                : 'Se anula el subpedido y se liberan sus reservas de stock. '
                      'No se puede deshacer desde la app.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _motivo,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Motivo (opcional)',
              counterText: '',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_motivo.text.trim()),
          style: TextButton.styleFrom(foregroundColor: AppColors.erTx),
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}

class _EstadoBadge extends StatelessWidget {
  const _EstadoBadge({required this.estado});

  final String estado;

  @override
  Widget build(BuildContext context) {
    final visual = _EstadoVisual.de(estado);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: visual.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        visual.etiqueta,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: visual.fg,
        ),
      ),
    );
  }
}

class _EstadoVisual {
  const _EstadoVisual(this.etiqueta, this.bg, this.fg);

  final String etiqueta;
  final Color bg;
  final Color fg;

  /// Mismo mapeo que `ESTADOS_ITEM`/`ESTADOS_SUBPEDIDO` en
  /// `pedidosApi.js` (web) — cubre además `CONTROL_PARCIAL`, que ahí falta
  /// y cae al fallback genérico.
  static _EstadoVisual de(String estado) {
    switch (estado) {
      case 'PENDIENTE':
        return const _EstadoVisual('Pendiente', AppColors.soft, AppColors.sub);
      case 'RESERVA_PARCIAL':
        return const _EstadoVisual(
          'Res. parcial',
          AppColors.waBg,
          AppColors.waTx,
        );
      case 'RESERVADO':
        return const _EstadoVisual('Reservado', AppColors.inBg, AppColors.inTx);
      case 'PICKING_PARCIAL':
        return const _EstadoVisual(
          'Pick. parcial',
          AppColors.waBg,
          AppColors.waTx,
        );
      case 'PICKEADO':
        return const _EstadoVisual('Pickeado', AppColors.okBg, AppColors.okTx);
      case 'CONTROL_PARCIAL':
        return const _EstadoVisual(
          'Ctrl. parcial',
          AppColors.waBg,
          AppColors.waTx,
        );
      case 'CONTROLADO':
        return const _EstadoVisual(
          'Controlado',
          AppColors.inBg,
          AppColors.inTx,
        );
      case 'EXPEDIDO':
        return const _EstadoVisual('Expedido', AppColors.inBg, AppColors.inTx);
      case 'ENTREGADO':
        return const _EstadoVisual('Entregado', AppColors.okBg, AppColors.okTx);
      // Pseudo-estado: ítem de compra externa (se compra fuera, completado).
      case 'COMPRA_EXTERNA':
        return const _EstadoVisual(
          'Compra externa',
          AppColors.okBg,
          AppColors.okTx,
        );
      // Estados de subpedido (badge del appbar) que no son de ítem.
      case 'CONFIRMADO':
        return const _EstadoVisual(
          'Confirmado',
          AppColors.inBg,
          AppColors.inTx,
        );
      case 'PICKING':
        return const _EstadoVisual(
          'En picking',
          AppColors.waBg,
          AppColors.waTx,
        );
      case 'CONTROL':
        return const _EstadoVisual('Control', AppColors.waBg, AppColors.waTx);
      case 'EN_CARGA':
        return const _EstadoVisual('En carga', AppColors.inBg, AppColors.inTx);
      case 'EN_ENTREGA':
        return const _EstadoVisual(
          'En entrega',
          AppColors.inBg,
          AppColors.inTx,
        );
      case 'ANULADO':
        return const _EstadoVisual('Anulado', AppColors.erBg, AppColors.erTx);
      default:
        return _EstadoVisual(estado, AppColors.soft, AppColors.sub);
    }
  }
}

/// Confirma que el Excel quedó adjuntado: se carga desde la PC al abrir el
/// subpedido (aviso en SubpedidoPanel.jsx).
class _ExcelAdjuntoBanner extends StatelessWidget {
  const _ExcelAdjuntoBanner({required this.excel});

  final SubpedidoExcelAdjunto excel;

  @override
  Widget build(BuildContext context) {
    final detalle = [
      if (excel.usuario != null) 'Subido por ${excel.usuario}',
      if (excel.creadoEn != null) formatFechaHora(excel.creadoEn!),
    ].join(' · ');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.task_outlined, color: Color(0xFF166534), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Excel adjuntado: ${excel.nombreOriginal}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF166534),
                  ),
                ),
                Text(
                  detalle.isEmpty
                      ? 'Pendiente de cargar desde la PC'
                      : '$detalle · Pendiente de cargar desde la PC',
                  style: const TextStyle(fontSize: 12, color: AppColors.sub),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Estado vacío para quien puede cargar ítems: las formas de cargar el
/// subpedido desde la app.
class _OpcionesCargaVacia extends StatelessWidget {
  const _OpcionesCargaVacia({
    required this.excelYaAdjuntado,
    required this.subiendoExcel,
    required this.onSubirExcel,
    required this.onCargarEstandar,
  });

  final bool excelYaAdjuntado;
  final bool subiendoExcel;
  final VoidCallback? onSubirExcel;
  final VoidCallback? onCargarEstandar;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: AppColors.accent,
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Este subpedido todavía no tiene productos',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          '¿Cómo querés cargarlos?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        const SizedBox(height: 22),
        _OpcionCarga(
          icono: Icons.upload_file,
          titulo: subiendoExcel ? 'Subiendo Excel...' : 'Subir Excel',
          subtitulo: excelYaAdjuntado
              ? 'Ya hay un Excel adjuntado. Tocá para subir otro.'
              : 'Adjuntá el Excel del cliente; se carga desde la PC.',
          onTap: subiendoExcel ? null : onSubirExcel,
          motivoDeshabilitado: onSubirExcel == null
              ? 'No disponible en este estado'
              : null,
        ),
        const SizedBox(height: 10),
        _OpcionCarga(
          icono: Icons.star_outline,
          titulo: 'Cargar desde estándar',
          subtitulo: 'Los productos de un pedido estándar del cliente.',
          onTap: onCargarEstandar,
          motivoDeshabilitado: onCargarEstandar == null
              ? 'Solo en subpedidos en borrador'
              : null,
        ),
        const SizedBox(height: 10),
        const _OpcionCarga(
          icono: Icons.edit_note,
          titulo: 'Carga manual',
          subtitulo: 'Agregar los productos uno por uno.',
          onTap: null,
          etiqueta: 'Próximamente',
        ),
      ],
    );
  }
}

class _OpcionCarga extends StatelessWidget {
  const _OpcionCarga({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
    this.etiqueta,
    this.motivoDeshabilitado,
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback? onTap;

  /// Chip a la derecha (ej. "Próximamente").
  final String? etiqueta;

  /// Si está deshabilitada por estado, se muestra en lugar del subtítulo.
  final String? motivoDeshabilitado;

  @override
  Widget build(BuildContext context) {
    final habilitada = onTap != null;
    return Opacity(
      opacity: habilitada ? 1 : 0.55,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: habilitada ? AppColors.accentSoft : AppColors.soft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icono,
                    color: habilitada ? AppColors.accent : AppColors.faint,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (!habilitada && motivoDeshabilitado != null)
                            ? motivoDeshabilitado!
                            : subtitulo,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (etiqueta != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.soft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      etiqueta!,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  )
                else if (habilitada)
                  const Icon(Icons.chevron_right, color: AppColors.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado vacío para quien solo puede ver el subpedido.
class _SinPermisoCargaCard extends StatelessWidget {
  const _SinPermisoCargaCard();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
          decoration: BoxDecoration(
            color: AppColors.waBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Column(
            children: [
              Icon(Icons.support_agent, size: 56, color: AppColors.waTx),
              SizedBox(height: 14),
              Text(
                'Este subpedido todavía no tiene productos',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.waTx,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Solicitá que carguen los productos a quien corresponda',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  color: AppColors.waTx,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Tu usuario solo puede ver este subpedido.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.waTx),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Subpedido vacío con un Excel ya adjuntado: tarjeta del archivo, próximos
/// pasos y botón para eliminarlo (vuelven a aparecer las opciones de carga).
class _ExcelAdjuntoVacio extends StatelessWidget {
  const _ExcelAdjuntoVacio({
    required this.excel,
    required this.eliminando,
    required this.onEliminar,
  });

  final SubpedidoExcelAdjunto excel;
  final bool eliminando;
  final VoidCallback onEliminar;

  static const _verde = Color(0xFF16A34A);
  static const _verdeOscuro = Color(0xFF15803D);
  static const _verdeSuave = Color(0xFFDCFCE7);

  @override
  Widget build(BuildContext context) {
    final extension = excel.nombreOriginal.contains('.')
        ? excel.nombreOriginal.split('.').last.toUpperCase()
        : 'XLSX';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        // ── Tarjeta del archivo ────────────────────────────────────────
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: _verde.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF22C55E), _verdeOscuro],
                  ),
                ),
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 84,
                          height: 96,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.grid_on_rounded,
                                size: 38,
                                color: _verde,
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _verde,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  extension,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          right: -10,
                          bottom: -10,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: _verdeSuave, width: 3),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 20,
                              color: _verde,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      '¡Excel recibido!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ya está guardado en este subpedido',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.attach_file_rounded,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              excel.nombreOriginal,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (excel.usuario != null || excel.creadoEn != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (excel.usuario != null)
                            Expanded(
                              child: _DatoExcel(
                                icono: Icons.person_outline_rounded,
                                texto: excel.usuario!,
                              ),
                            ),
                          if (excel.creadoEn != null)
                            Expanded(
                              child: _DatoExcel(
                                icono: Icons.schedule_rounded,
                                texto: formatFechaHora(excel.creadoEn!),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── Próximos pasos ─────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Qué sigue?',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              SizedBox(height: 12),
              _PasoExcel(
                estado: _EstadoPaso.hecho,
                titulo: 'Excel subido desde la app',
              ),
              _PasoExcel(
                estado: _EstadoPaso.actual,
                titulo: 'Cargar los productos desde la PC',
                detalle:
                    'Al abrir este subpedido en la web aparece el aviso para cargarlo.',
              ),
              _PasoExcel(
                estado: _EstadoPaso.pendiente,
                titulo: 'Revisar y confirmar el subpedido',
                ultimo: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // ── Eliminar ───────────────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: eliminando ? null : onEliminar,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
              backgroundColor: const Color(0xFFFEF2F2),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: eliminando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFDC2626),
                    ),
                  )
                : const Icon(Icons.delete_outline_rounded),
            label: Text(
              eliminando ? 'Eliminando...' : 'Eliminar Excel',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Si lo eliminás, podés subir otro o elegir otra forma de carga.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.faint),
        ),
      ],
    );
  }
}

class _DatoExcel extends StatelessWidget {
  const _DatoExcel({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, size: 15, color: AppColors.faint),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
      ],
    );
  }
}

enum _EstadoPaso { hecho, actual, pendiente }

/// Un paso de la línea de tiempo "¿Qué sigue?".
class _PasoExcel extends StatelessWidget {
  const _PasoExcel({
    required this.estado,
    required this.titulo,
    this.detalle,
    this.ultimo = false,
  });

  final _EstadoPaso estado;
  final String titulo;
  final String? detalle;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final (Color fondo, Color color, IconData icono) = switch (estado) {
      _EstadoPaso.hecho => (
        const Color(0xFFDCFCE7),
        const Color(0xFF16A34A),
        Icons.check_rounded,
      ),
      _EstadoPaso.actual => (
        AppColors.accentSoft,
        AppColors.accent,
        Icons.computer_rounded,
      ),
      _EstadoPaso.pendiente => (
        AppColors.soft,
        AppColors.faint,
        Icons.fact_check_outlined,
      ),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: fondo,
                  shape: BoxShape.circle,
                  border: estado == _EstadoPaso.actual
                      ? Border.all(color: AppColors.accent, width: 1.5)
                      : null,
                ),
                child: Icon(icono, size: 16, color: color),
              ),
              if (!ultimo)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: AppColors.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: ultimo ? 8 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: estado == _EstadoPaso.actual
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: estado == _EstadoPaso.pendiente
                          ? AppColors.muted
                          : AppColors.text,
                    ),
                  ),
                  if (detalle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      detalle!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
