import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart' show formatNumeroPy;
import '../../auth/application/auth_controller.dart';
import '../../stock/domain/stock_models.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';
import 'subpedido_item_detalle_ayuda.dart';
import 'widgets/buscar_producto_sheet.dart';

/// Permisos de las acciones de esta pantalla — se exigen además de
/// `pedidos.editar` (ver `migracion_permisos_items_app.sql`). Sin el permiso,
/// la acción ni se muestra.
const _permisoEditar = 'pedidos.editar';
const _permisoCambiarProducto = 'pedidos.item_cambiar_producto';
const _permisoCambiarCantidad = 'pedidos.item_cambiar_cantidad';
const _permisoEliminar = 'pedidos.item_eliminar';
const _permisoCompraExterna = 'pedidos.item_compra_externa';

/// Agregar observación global del cliente para el producto — no exige
/// pedidos.editar (no toca el pedido, solo la ficha del cliente).
const _permisoObsGlobal = 'pedidos.item_obs_global';

/// Para MOSTRAR: "." de miles y "," decimal (33.333 / 2,5).
String _fmtCantidad(double v) => formatNumeroPy(v);

/// Para un campo EDITABLE: sin separador de miles (si no, "33.333" se leería
/// como 33,333), "," decimal.
String _fmtEditable(double v) => v == v.truncate()
    ? v.truncate().toString()
    : v
          .toStringAsFixed(3)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceAll('.', ',');

/// Detalle de un ítem de subpedido:
///  1. Lo que pide el cliente (si tiene diccionario / presupuesto).
///  2. Lo que se le entrega (nuestro producto).
///  3. Acciones, según permisos: cambiar producto, cambiar cantidad, eliminar.
///     Cambiar cantidad y eliminar tienen un paso extra de confirmación. Con
///     picking hecho, lo ya pickeado se manda a REACOMODO (despickeo o
///     devolución del camión) — lo resuelve el backend.
class SubpedidoItemDetalleScreen extends ConsumerStatefulWidget {
  const SubpedidoItemDetalleScreen({
    super.key,
    required this.item,
    this.estadoSubpedido,
  });

  final SubpedidoItemResumen item;
  final String? estadoSubpedido;

  @override
  ConsumerState<SubpedidoItemDetalleScreen> createState() =>
      _SubpedidoItemDetalleScreenState();
}

class _SubpedidoItemDetalleScreenState
    extends ConsumerState<SubpedidoItemDetalleScreen> {
  /// Estados en que el backend acepta modificar el ítem — hasta EN_CARGA
  /// (mientras la mercadería no salió). CONTROL/CONTROLADO quedan bloqueados
  /// en el backend por ahora (ver subpedido_cambiar_producto_service.py).
  static const _estadosSubpedidoEditables = {
    'BORRADOR',
    'CONFIRMADO',
    'PICKING',
    'EN_CARGA',
  };
  static const _estadosEnControl = {'CONTROL', 'CONTROLADO'};

  late SubpedidoItemResumen _item = widget.item;
  bool _guardando = false;
  String? _error;

  SubpedidoItemResumen get item => _item;

  String get _cantidadTexto => _fmtCantidad(item.cantidad);
  String get _unidadNuestra => item.unidadNombre ?? item.unidadSimbolo ?? '-';

  /// ¿Modificar este ítem puede mover producto ya pickeado?
  bool get _conPicking =>
      item.tienePicking ||
      widget.estadoSubpedido == 'PICKING' ||
      widget.estadoSubpedido == 'EN_CARGA';

  void _snack(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  String _textoTareas(int tareas) => tareas > 0
      ? ' Lo ya pickeado se envió a reacomodo ($tareas tarea${tareas != 1 ? 's' : ''}).'
      : '';

  /// Vuelve a leer el ítem (después de cambiar la cantidad) y refresca la
  /// lista de atrás.
  Future<void> _recargarItem(int idItem) async {
    ref.invalidate(subpedidoItemsProvider(item.idPedidoSubpedido));
    ref.invalidate(itemSeguimientoProvider(idItem));
    ref.invalidate(itemFaltanteProvider((item.idPedidoSubpedido, idItem)));
    try {
      final items = await ref
          .read(pedidosRepositoryProvider)
          .itemsDe(item.idPedidoSubpedido);
      final actualizado = items
          .where((i) => i.idPedidoSubpedidoItem == idItem)
          .firstOrNull;
      if (actualizado != null && mounted) setState(() => _item = actualizado);
    } catch (_) {
      // el cambio ya se hizo; si falla la relectura queda el dato viejo en pantalla
    }
  }

  Future<void> _ejecutar(Future<void> Function() accion) async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await accion();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
      // Puede haber quedado aplicado a medias: la lista se refresca igual.
      ref.invalidate(subpedidoItemsProvider(item.idPedidoSubpedido));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  // ───────────────────────── Cambiar producto ─────────────────────────

  Future<void> _cambiarProducto() async {
    final producto = await showModalBottomSheet<ProductoSimple>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const BuscarProductoSheet(),
    );
    if (producto == null || !mounted || producto.idProducto == item.idProducto)
      return;

    await _ejecutar(() async {
      final repo = ref.read(pedidosRepositoryProvider);
      final unidades = await repo.unidadesVenta(producto.idProducto);
      if (!mounted) return;
      if (unidades.isEmpty) {
        setState(
          () => _error =
              'Ese producto no tiene ninguna unidad habilitada para la venta.',
        );
        return;
      }
      // Misma unidad si el producto nuevo la admite; si hay una sola, esa; si no, se pregunta.
      UnidadVenta? unidad = unidades
          .where((u) => u.idUnidad == item.idUnidad)
          .firstOrNull;
      unidad ??= unidades.length == 1
          ? unidades.first
          : await _elegirUnidad(unidades);
      if (unidad == null || !mounted) return;

      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cambiar producto'),
          content: Text(
            '${item.productoNombre}\n→ ${producto.nombre} (${unidad!.simbolo ?? unidad.nombre})\n\n'
            'Se mantiene la cantidad ($_cantidadTexto) y lo que pidió el cliente. '
            'El precio se toma de la lista del cliente.'
            '${_conPicking ? '\n\nLo que ya se pickeó del producto anterior se manda a REACOMODO y el producto nuevo entra a picking.' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Cambiar'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;

      final resultado = await repo.cambiarProductoItem(
        item: item,
        idProductoNuevo: producto.idProducto,
        idUnidadNueva: unidad.idUnidad,
      );
      ref.invalidate(subpedidoItemsProvider(item.idPedidoSubpedido));

      // Con picking hecho el backend crea un ítem NUEVO (el viejo queda dado
      // de baja): se muestra el detalle de ese ítem en lugar del viejo.
      SubpedidoItemResumen? nuevo;
      final idNuevo = resultado.idItemNuevo ?? item.idPedidoSubpedidoItem;
      try {
        final items = await repo.itemsDe(item.idPedidoSubpedido);
        nuevo = items
            .where((i) => i.idPedidoSubpedidoItem == idNuevo)
            .firstOrNull;
      } catch (_) {
        nuevo = null;
      }
      if (!mounted) return;
      _snack(
        'Producto cambiado a ${producto.nombre}.${_textoTareas(resultado.tareas)}',
      );
      if (nuevo != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<bool>(
            builder: (_) => SubpedidoItemDetalleScreen(
              item: nuevo!,
              estadoSubpedido: widget.estadoSubpedido,
            ),
          ),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    });
  }

  Future<UnidadVenta?> _elegirUnidad(List<UnidadVenta> unidades) {
    return showModalBottomSheet<UnidadVenta>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text(
                '¿En qué unidad?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: AppColors.text,
                ),
              ),
            ),
            ...unidades.map(
              (u) => ListTile(
                title: Text(u.etiqueta),
                subtitle: u.esBase ? const Text('Unidad base') : null,
                onTap: () => Navigator.of(context).pop(u),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Cambiar cantidad ─────────────────────────

  Future<void> _cambiarCantidad() async {
    // Paso 1: la cantidad nueva.
    final nueva = await showDialog<double>(
      context: context,
      builder: (_) => _CantidadDialog(
        actual: item.cantidad,
        unidad: _unidadNuestra,
        permiteDecimales: item.unidadPermiteDecimales,
      ),
    );
    if (nueva == null || !mounted || nueva == item.cantidad) return;

    // Paso 2: confirmación explícita con el impacto.
    final reduce = nueva < item.cantidad;
    final impacto = reduce
        ? (_conPicking
              ? 'Si ya se pickeó más de ${_fmtCantidad(nueva)} $_unidadNuestra, la diferencia se manda a REACOMODO '
                    '(tarea de despickeo para el picker, o devolución si ya se cargó al camión).'
              : 'Se libera la reserva de la diferencia.')
        : (_conPicking
              ? 'La diferencia (${_fmtCantidad(nueva - item.cantidad)} $_unidadNuestra) entra a picking.'
              : 'Se reserva la diferencia si hay stock.');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmacionFuerteDialog(
        titulo: 'Confirmar cambio de cantidad',
        resumen:
            '${item.productoNombre}\n$_cantidadTexto → ${_fmtCantidad(nueva)} $_unidadNuestra',
        impacto: impacto,
        botonConfirmar: 'Cambiar cantidad',
      ),
    );
    if (ok != true || !mounted) return;

    await _ejecutar(() async {
      final tareas = await ref
          .read(pedidosRepositoryProvider)
          .cambiarCantidadItem(item: item, cantidad: nueva);
      if (!mounted) return;
      await _recargarItem(item.idPedidoSubpedidoItem);
      if (!mounted) return;
      _snack(
        'Cantidad actualizada a ${_fmtCantidad(nueva)} $_unidadNuestra.${_textoTareas(tareas)}',
      );
    });
  }

  // ───────────────────────── Eliminar ─────────────────────────

  // ───────────────────────── Falta stock ─────────────────────────

  /// a. Entregar solo lo disponible / c. Comprar fuera lo que falta.
  Future<void> _resolverFaltante(FaltanteItem f, String accion) async {
    final disp = _fmtCantidad(f.disponible);
    final falta = _fmtCantidad(f.faltante);
    final esEntregar = accion == 'entregar_disponible';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmacionFuerteDialog(
        titulo: esEntregar
            ? 'Entregar solo lo disponible'
            : 'Comprar fuera lo que falta',
        resumen: esEntregar
            ? '${item.productoNombre}\n$_cantidadTexto → $disp $_unidadNuestra'
            : '${item.productoNombre}\n$falta $_unidadNuestra se compran fuera',
        impacto: esEntregar
            ? 'La cantidad del ítem pasa a ser $disp $_unidadNuestra y no se espera stock para el resto. '
                  'Si ya está todo pickeado, el subpedido sigue a control.'
            : (f.disponible > 0
                  ? 'Se entregan $disp $_unidadNuestra del depósito y los $falta que faltan quedan como compra '
                        'externa (se dan por completados y se avisa a Compras).'
                  : 'Todo el ítem queda como compra externa: se da por completado y se avisa a Compras.'),
        botonConfirmar: esEntregar ? 'Entregar $disp' : 'Comprar fuera',
      ),
    );
    if (ok != true || !mounted) return;

    await _ejecutar(() async {
      await ref
          .read(pedidosRepositoryProvider)
          .resolverFaltante(item, accion: accion);
      if (!mounted) return;
      await _recargarItem(item.idPedidoSubpedidoItem);
      if (!mounted) return;
      _snack(
        esEntregar
            ? 'Listo: se entregan $disp $_unidadNuestra.'
            : 'Listo: $falta $_unidadNuestra quedan para comprar fuera.',
      );
    });
  }

  /// ⋮ Compra externa: el usuario elige cuánto se compra fuera (como mucho
  /// lo que todavía no se pickeó). Esa parte queda completada como compra
  /// externa (línea amarilla debajo) y el ítem baja a lo que resta.
  Future<void> _compraExterna() async {
    final pendiente = item.cantidad - item.cantidadPickeada;
    if (pendiente <= 0) {
      _snack('Este ítem ya está todo pickeado.');
      return;
    }
    final cantidad = await showDialog<double>(
      context: context,
      builder: (_) => _CantidadDialog(
        actual: pendiente,
        unidad: _unidadNuestra,
        permiteDecimales: item.unidadPermiteDecimales,
        titulo: 'Compra externa',
        ayuda: item.cantidadPickeada > 0
            ? 'Máximo ${_fmtCantidad(pendiente)} $_unidadNuestra (lo que falta pickear)'
            : 'Máximo ${_fmtCantidad(pendiente)} $_unidadNuestra (lo que se pide)',
        maximo: pendiente,
      ),
    );
    if (cantidad == null || !mounted) return;

    final todo =
        (pendiente - cantidad).abs() < 0.0005 && item.cantidadPickeada <= 0;
    final resto = item.cantidad - cantidad;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmacionFuerteDialog(
        titulo: 'Compra externa',
        resumen:
            '${item.productoNombre}\n${_fmtCantidad(cantidad)} $_unidadNuestra se compran fuera',
        impacto: todo
            ? 'Todo el ítem queda como compra externa: no se pickea del depósito, se da por completado '
                  'y se avisa a Compras. Se libera la reserva de stock.'
            : '${_fmtCantidad(cantidad)} $_unidadNuestra quedan como compra externa (completado, se avisa a Compras) '
                  'y del depósito se entregan ${_fmtCantidad(resto)} $_unidadNuestra. Se libera la reserva del resto.',
        botonConfirmar: 'Comprar fuera',
      ),
    );
    if (ok != true || !mounted) return;

    await _ejecutar(() async {
      await ref
          .read(pedidosRepositoryProvider)
          .compraExternaCantidad(item, cantidad);
      if (!mounted) return;
      await _recargarItem(item.idPedidoSubpedidoItem);
      if (!mounted) return;
      _snack(
        todo
            ? 'Listo: todo el ítem quedó como compra externa.'
            : 'Listo: ${_fmtCantidad(cantidad)} $_unidadNuestra quedaron como compra externa.',
      );
    });
  }

  /// b. Reemplazar lo que falta con otro producto.
  Future<void> _reemplazarFaltante(FaltanteItem f) async {
    final producto = await showModalBottomSheet<ProductoSimple>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const BuscarProductoSheet(),
    );
    if (producto == null || !mounted) return;
    if (producto.idProducto == item.idProducto) {
      _snack('Elegí otro producto para reemplazar lo que falta.');
      return;
    }

    List<UnidadVenta> unidades;
    try {
      unidades = await ref
          .read(pedidosRepositoryProvider)
          .unidadesVenta(producto.idProducto);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
      return;
    }
    if (!mounted) return;
    if (unidades.isEmpty) {
      setState(
        () => _error =
            'Ese producto no tiene ninguna unidad habilitada para la venta.',
      );
      return;
    }
    // Base primero; si hay una sola se usa esa, si no se pregunta.
    unidades = [
      ...unidades.where((u) => u.esBase),
      ...unidades.where((u) => !u.esBase),
    ];
    final unidad = unidades.length == 1
        ? unidades.first
        : await _elegirUnidad(unidades);
    if (unidad == null || !mounted) return;
    final etiquetaU = (unidad.simbolo?.isNotEmpty ?? false)
        ? unidad.simbolo!
        : unidad.nombre;

    final cantidad = await showDialog<double>(
      context: context,
      builder: (_) => _CantidadDialog(
        actual: f.faltante,
        unidad: etiquetaU,
        permiteDecimales: unidad.permiteDecimales,
        titulo: 'Cantidad de ${producto.nombre}',
        ayuda:
            'Faltan ${_fmtCantidad(f.faltante)} $_unidadNuestra de ${item.productoNombre}',
      ),
    );
    if (cantidad == null || !mounted) return;

    final disp = _fmtCantidad(f.disponible);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmacionFuerteDialog(
        titulo: 'Reemplazar lo que falta',
        resumen: f.disponible > 0
            ? '${item.productoNombre}: $_cantidadTexto → $disp $_unidadNuestra\n+ ${_fmtCantidad(cantidad)} $etiquetaU de ${producto.nombre}'
            : '${item.productoNombre} → ${_fmtCantidad(cantidad)} $etiquetaU de ${producto.nombre}',
        impacto: f.disponible > 0
            ? 'Se entregan $disp $_unidadNuestra de ${item.productoNombre} y se agrega ${producto.nombre} '
                  'por lo que falta (queda con lo que pidió el cliente).'
            : 'No hay nada de ${item.productoNombre}: el ítem se reemplaza entero por ${producto.nombre}.',
        botonConfirmar: 'Reemplazar',
      ),
    );
    if (ok != true || !mounted) return;

    await _ejecutar(() async {
      await ref
          .read(pedidosRepositoryProvider)
          .resolverFaltante(
            item,
            accion: 'reemplazar',
            idProducto: producto.idProducto,
            idUnidad: unidad.idUnidad,
            cantidad: cantidad,
          );
      if (!mounted) return;
      _snack('Listo: ${producto.nombre} agregado por lo que faltaba.');
      if (f.disponible <= 0) {
        // El ítem original se dio de baja: se vuelve a la lista.
        ref.invalidate(subpedidoItemsProvider(item.idPedidoSubpedido));
        Navigator.of(context).pop(true);
        return;
      }
      await _recargarItem(item.idPedidoSubpedidoItem);
    });
  }

  Future<void> _eliminar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmacionFuerteDialog(
        titulo: 'Eliminar del subpedido',
        resumen: '${item.productoNombre}\n$_cantidadTexto $_unidadNuestra',
        impacto: _conPicking
            ? 'Lo que ya se pickeó de este producto se manda a REACOMODO (tarea de despickeo, o devolución si ya se cargó al camión).'
            : 'Se libera la reserva de stock del ítem.',
        botonConfirmar: 'Eliminar',
        destructivo: true,
        palabraClave: 'ELIMINAR',
      ),
    );
    if (ok != true || !mounted) return;

    await _ejecutar(() async {
      final tareas = await ref
          .read(pedidosRepositoryProvider)
          .eliminarItem(item);
      ref.invalidate(subpedidoItemsProvider(item.idPedidoSubpedido));
      if (!mounted) return;
      _snack(
        '${item.productoNombre} eliminado del subpedido.${_textoTareas(tareas)}',
      );
      Navigator.of(context).pop(true);
    });
  }

  // ───────────────────────── Obs global ─────────────────────────

  Future<void> _agregarObsGlobal() async {
    ObsGlobalesItem ctx;
    try {
      ctx = await ref.read(
        itemObsGlobalesProvider(item.idPedidoSubpedidoItem).future,
      );
    } catch (_) {
      ctx = ObsGlobalesItem(items: const [], tieneSucursal: false);
    }
    if (!mounted) return;
    final productoCliente =
        ctx.productoCliente ?? item.productoClienteFinal ?? item.productoNombre;

    final texto = await showDialog<String>(
      context: context,
      builder: (_) => _ObsGlobalDialog(productoCliente: productoCliente),
    );
    if (texto == null || texto.trim().isEmpty || !mounted) return;

    // ¿Solo la sucursal del pedido o todas las del cliente?
    bool todas = true;
    if (ctx.tieneSucursal) {
      final elegido = await showModalBottomSheet<bool>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Text(
                  '¿A quién aplica?',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.text,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Se va a mostrar cada vez que pidan "$productoCliente".',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.store_outlined,
                  color: AppColors.accentDark,
                ),
                title: Text(
                  'Solo esta sucursal${ctx.sucursalPedido != null ? ' (${ctx.sucursalPedido})' : ''}',
                ),
                onTap: () => Navigator.of(context).pop(false),
              ),
              ListTile(
                leading: const Icon(
                  Icons.apartment_outlined,
                  color: AppColors.accentDark,
                ),
                title: const Text('Todas las sucursales del cliente'),
                onTap: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      if (elegido == null || !mounted) return;
      todas = elegido;
    }

    await _ejecutar(() async {
      await ref
          .read(pedidosRepositoryProvider)
          .crearObsGlobal(
            idPedidoSubpedidoItem: item.idPedidoSubpedidoItem,
            observacion: texto.trim(),
            todasSucursales: todas,
          );
      ref.invalidate(itemObsGlobalesProvider(item.idPedidoSubpedidoItem));
      if (!mounted) return;
      _snack(
        todas
            ? 'Observación guardada para todas las sucursales.'
            : 'Observación guardada para esta sucursal.',
      );
    });
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).value;
    bool tiene(String p) =>
        (usuario?.tienePermiso(_permisoEditar) ?? false) &&
        (usuario?.tienePermiso(p) ?? false);
    final pProducto = tiene(_permisoCambiarProducto);
    final pCantidad = tiene(_permisoCambiarCantidad);
    final pEliminar = tiene(_permisoEliminar);
    final pObs = usuario?.tienePermiso(_permisoObsGlobal) ?? false;
    final pCompra = tiene(_permisoCompraExterna);
    final hayAcciones = pProducto || pCantidad || pEliminar || pObs || pCompra;

    final estadoOk =
        widget.estadoSubpedido == null ||
        _estadosSubpedidoEditables.contains(widget.estadoSubpedido);
    final String? motivoBloqueo =
        _estadosEnControl.contains(widget.estadoSubpedido)
        ? 'El subpedido está en control — por ahora no se puede modificar en este estado.'
        : !estadoOk
        ? 'El subpedido está en ${widget.estadoSubpedido} — la mercadería ya salió, no se puede modificar.'
        : null;
    final hayCliente =
        item.tieneDatosCliente ||
        item.marcaCliente != null ||
        item.observacionCliente != null;
    final seguimiento = ref.watch(
      itemSeguimientoProvider(item.idPedidoSubpedidoItem),
    );
    final obsGlobales = ref
        .watch(itemObsGlobalesProvider(item.idPedidoSubpedidoItem))
        .value;
    final faltante = ref
        .watch(
          itemFaltanteProvider((
            item.idPedidoSubpedido,
            item.idPedidoSubpedidoItem,
          )),
        )
        .value;
    final hayFaltante = faltante?.hayFaltante ?? false;

    // Bloqueado por estado: el menú igual se muestra, y al elegir una acción
    // se explica por qué no se puede (más claro que opciones grises sin motivo).
    void accion(VoidCallback fn) {
      if (_guardando) return;
      if (motivoBloqueo != null) {
        _snack(motivoBloqueo);
        return;
      }
      fn();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del ítem'),
        bottom: _guardando
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
        actions: [
          if (hayAcciones)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'Acciones',
              onSelected: (v) {
                switch (v) {
                  case 'producto':
                    accion(_cambiarProducto);
                  case 'cantidad':
                    accion(_cambiarCantidad);
                  case 'f_entregar':
                    if (!_guardando && faltante != null)
                      _resolverFaltante(faltante, 'entregar_disponible');
                  case 'f_reemplazar':
                    if (!_guardando && faltante != null)
                      _reemplazarFaltante(faltante);
                  case 'compra_ext':
                    accion(_compraExterna);
                  case 'f_compra':
                    if (!_guardando && faltante != null)
                      _resolverFaltante(faltante, 'compra_externa');
                  case 'eliminar':
                    accion(_eliminar);
                  case 'obs':
                    if (!_guardando) _agregarObsGlobal();
                  case 'ayuda':
                    abrirAyudaDetalleItem(context);
                }
              },
              itemBuilder: (_) => [
                if (pProducto)
                  const PopupMenuItem(
                    value: 'producto',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz),
                      title: Text('Cambiar producto'),
                    ),
                  ),
                // Falta stock: las tres salidas (cada una con su permiso).
                if (hayFaltante && pCantidad && (faltante?.disponible ?? 0) > 0)
                  const PopupMenuItem(
                    value: 'f_entregar',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.check_circle_outline,
                        color: AppColors.alertTx,
                      ),
                      title: Text('Entregar solo lo disponible'),
                    ),
                  ),
                if (hayFaltante && pProducto)
                  const PopupMenuItem(
                    value: 'f_reemplazar',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.find_replace,
                        color: AppColors.alertTx,
                      ),
                      title: Text('Reemplazar lo que falta'),
                    ),
                  ),
                if (hayFaltante && pCompra)
                  const PopupMenuItem(
                    value: 'f_compra',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.shopping_cart_outlined,
                        color: AppColors.alertTx,
                      ),
                      title: Text('Comprar fuera lo que falta'),
                    ),
                  ),
                if (hayFaltante && (pCantidad || pProducto || pCompra))
                  const PopupMenuDivider(),
                // Compra externa de una cantidad: si todavía queda algo sin pickear.
                if (pCompra &&
                    !item.compraExterna &&
                    item.cantidad - item.cantidadPickeada > 0.0005)
                  const PopupMenuItem(
                    value: 'compra_ext',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.shopping_cart_checkout),
                      title: Text('Compra externa'),
                    ),
                  ),
                if (pCantidad)
                  const PopupMenuItem(
                    value: 'cantidad',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Cambiar cantidad'),
                    ),
                  ),
                if (pObs)
                  const PopupMenuItem(
                    value: 'obs',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.campaign_outlined),
                      title: Text('Agregar obs global'),
                    ),
                  ),
                if (pEliminar) ...[
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'eliminar',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_outline,
                        color: AppColors.erTx,
                      ),
                      title: Text(
                        'Eliminar del subpedido',
                        style: TextStyle(color: AppColors.erTx),
                      ),
                    ),
                  ),
                ],
                // Con acciones, la ayuda vive dentro del menú (al final).
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'ayuda',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.help_outline),
                    title: Text('Ayuda'),
                  ),
                ),
              ],
            )
          else
            // Sin permisos para modificar nada: solo el (?) de ayuda.
            IconButton(
              icon: const Icon(Icons.help_outline),
              tooltip: 'Ayuda',
              onPressed: () => abrirAyudaDetalleItem(context),
            ),
        ],
      ),
      body: RefreshIndicator(
        // Tirar hacia abajo (estilo Instagram) recarga todo: el ítem, el
        // seguimiento y las observaciones del cliente. Se espera a que lleguen
        // los datos para que el indicador no se cierre antes de tiempo.
        onRefresh: () async {
          final id = item.idPedidoSubpedidoItem;
          ref.invalidate(itemSeguimientoProvider(id));
          ref.invalidate(itemObsGlobalesProvider(id));
          await Future.wait([
            _recargarItem(id),
            ref
                .read(itemSeguimientoProvider(id).future)
                .then<void>((_) {}, onError: (_) {}),
            ref
                .read(itemObsGlobalesProvider(id).future)
                .then<void>((_) {}, onError: (_) {}),
            ref
                .read(itemFaltanteProvider((item.idPedidoSubpedido, id)).future)
                .then<void>((_) {}, onError: (_) {}),
          ]);
        },
        child: ListView(
          // Siempre desplazable (aunque el contenido entre en pantalla): si no,
          // el gesto de tirar hacia abajo no hace nada. El rebote da la
          // sensación de "estirar" como en Instagram.
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.all(20),
          children: [
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.erBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.erTx, fontSize: 13),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (hayFaltante && faltante != null) ...[
              _FaltanteCard(
                faltante: faltante,
                unidad: _unidadNuestra,
                pickingParcial: item.estado == 'PICKING_PARCIAL',
                onEntregar: pCantidad && faltante.disponible > 0 && !_guardando
                    ? () => _resolverFaltante(faltante, 'entregar_disponible')
                    : null,
                onReemplazar: pProducto && !_guardando
                    ? () => _reemplazarFaltante(faltante)
                    : null,
                onComprarFuera: pCompra && !_guardando
                    ? () => _resolverFaltante(faltante, 'compra_externa')
                    : null,
              ),
              const SizedBox(height: 14),
            ] else if (item.pickeoIncompleto) ...[
              _AvisoPickingParcial(
                item: item,
                unidad: _unidadNuestra,
                onEntregar: null,
              ),
              const SizedBox(height: 14),
            ],
            if (hayCliente) ...[
              _Seccion(
                icono: Icons.person_outline,
                titulo: 'LO QUE PIDE EL CLIENTE',
                color: AppColors.muted,
                filas: [
                  _Fila(
                    'Producto',
                    item.productoClienteFinal ?? item.productoNombre,
                    destacado: true,
                  ),
                  if (item.marcaCliente != null)
                    _Fila('Marca', item.marcaCliente!),
                  _Fila('Unidad', item.unidadClienteFinal ?? _unidadNuestra),
                  _Fila('Cantidad', _cantidadTexto),
                  if (item.observacionCliente != null)
                    _Fila(
                      'Observación',
                      item.observacionCliente!,
                      resaltado: true,
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            _Seccion(
              icono: Icons.local_shipping_outlined,
              titulo: 'LO QUE SE LE ENTREGA',
              color: AppColors.accentDark,
              filas: [
                _Fila(
                  'Producto',
                  item.productoNombre,
                  destacado: true,
                  detalle: (item.codigoInterno?.isNotEmpty ?? false)
                      ? item.codigoInterno
                      : null,
                ),
                if (item.marcaPropia != null) _Fila('Marca', item.marcaPropia!),
                _Fila('Unidad', _unidadNuestra),
                _Fila('Cantidad', _cantidadTexto, destacado: true),
                if (item.observacionPropia != null)
                  _Fila(
                    'Observación',
                    item.observacionPropia!,
                    resaltado: true,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            // Compra externa: no pasa por el depósito, no hay seguimiento físico.
            if (item.compraExterna)
              const _CompraExternaCard()
            else
              seguimiento.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Text(
                  describeError(e),
                  style: const TextStyle(color: AppColors.erTx, fontSize: 13),
                ),
                data: (s) => _SeguimientoCard(seguimiento: s),
              ),
            if (obsGlobales != null && obsGlobales.items.isNotEmpty) ...[
              const SizedBox(height: 14),
              _ObsGlobalesAlerta(obs: obsGlobales.items),
            ],
          ],
        ),
      ),
    );
  }
}

/// "¿En qué anda?" — línea de tiempo con solo los pasos que tienen algo
/// (si no se controló nada, el paso de control ni aparece).
/// Ítem de compra externa: se compra fuera, se da por completado (no se
/// reserva, pickea ni controla en el depósito).
class _CompraExternaCard extends StatelessWidget {
  const _CompraExternaCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.okBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.okTx.withValues(alpha: 0.25)),
      ),
      child: const Row(
        children: [
          Icon(Icons.shopping_cart_checkout, color: AppColors.okTx, size: 26),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Compra externa',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.okTx,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Se compra fuera: no se pickea del depósito y se da por completado. Compras ya fue avisado.',
                  style: TextStyle(fontSize: 13, color: AppColors.okTx),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeguimientoCard extends StatelessWidget {
  const _SeguimientoCard({required this.seguimiento});

  final ItemSeguimiento seguimiento;

  @override
  Widget build(BuildContext context) {
    final s = seguimiento;
    final u = s.unidadBase ?? '';
    String q(double v) => '${_fmtCantidad(v)} $u'.trim();

    final pasos = <_Paso>[];
    final entrega = s.entrega;
    final carga = s.carga;
    final control = s.control;

    // Reservado solo mientras no se haya pickeado nada (después se "consume").
    if (s.reservado > 0 && s.pickeado == 0) {
      pasos.add(
        _Paso(
          icono: Icons.lock_outline,
          color: AppColors.accent,
          titulo: 'Reservado',
          valor: q(s.reservado),
          detalle: s.aPickear > 0
              ? 'Esperando que lo pickeen'
              : 'Apartado en stock para este pedido',
        ),
      );
    }
    if (s.pickeado > 0) {
      pasos.add(
        _Paso(
          icono: Icons.shopping_basket_outlined,
          color: AppColors.accent,
          titulo: 'Pickeado',
          valor: q(s.pickeado),
          lineas: [
            for (final c in s.cajones)
              c.contenedor == null
                  ? 'Sin cajón · ${q(c.cantidad)}'
                  : 'Cajón ${c.contenedor}${c.ubicacion != null ? ' (${c.ubicacion})' : ''} · ${q(c.cantidad)}',
          ],
        ),
      );
    }
    if (s.pickeado > 0 && s.aPickear > 0) {
      pasos.add(
        _Paso(
          icono: Icons.hourglass_bottom,
          color: AppColors.waTx,
          titulo: 'Falta pickear',
          valor: q(s.aPickear),
        ),
      );
    }
    if (s.aReacomodo > 0) {
      pasos.add(
        _Paso(
          icono: Icons.undo,
          color: AppColors.alertTx,
          titulo: 'Vuelve a reacomodo',
          valor: q(s.aReacomodo),
          detalle: 'Tarea de despickeo pendiente',
        ),
      );
    }
    if (control != null &&
        (control.aprobado > 0 || control.rechazado > 0 || control.enCurso)) {
      pasos.add(
        _Paso(
          icono: Icons.fact_check_outlined,
          color: control.rechazado > 0
              ? AppColors.erTx
              : const Color(0xFF16A34A),
          titulo: control.enCurso && control.pendientes > 0
              ? 'Controlando'
              : 'Controlado',
          valor: q(control.aprobado),
          lineas: [
            if (control.rechazado > 0) 'Rechazado: ${q(control.rechazado)}',
            if (control.enCurso && control.pendientes > 0) 'Control en curso',
          ],
        ),
      );
    }
    if (carga != null && (carga.cargado > 0 || carga.completa)) {
      pasos.add(
        _Paso(
          icono: Icons.local_shipping_outlined,
          color: AppColors.accent,
          titulo: 'Cargado en el móvil',
          valor: q(carga.cargado),
          detalle: carga.completa ? null : 'Carga en curso',
        ),
      );
    }
    if (entrega != null && (entrega.entregado || entrega.enCamino)) {
      final f = entrega.fecha;
      String dos(int n) => n.toString().padLeft(2, '0');
      pasos.add(
        _Paso(
          icono: entrega.entregado ? Icons.check_circle : Icons.route_outlined,
          color: entrega.entregado ? const Color(0xFF16A34A) : AppColors.accent,
          titulo: entrega.entregado ? 'Entregado' : 'En camino',
          lineas: [
            if (f != null)
              '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}',
            if (entrega.vehiculo != null) entrega.vehiculo!,
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timeline, size: 16, color: AppColors.accentDark),
              SizedBox(width: 6),
              Text(
                '¿EN QUÉ ANDA?',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: AppColors.accentDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (pasos.isEmpty)
            const Text(
              'Todavía no tiene movimientos: falta reservarlo.',
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            )
          else
            for (var i = 0; i < pasos.length; i++)
              _PasoTile(paso: pasos[i], ultimo: i == pasos.length - 1),
        ],
      ),
    );
  }
}

/// Recuadro tipo alerta con las observaciones globales del cliente para
/// este producto (de esta sucursal y/o de todas).
class _ObsGlobalesAlerta extends StatelessWidget {
  const _ObsGlobalesAlerta({required this.obs});

  final List<ObsGlobalProducto> obs;

  @override
  Widget build(BuildContext context) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.alertTx.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.alertTx,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  obs.length == 1
                      ? 'Ojo con este producto'
                      : 'Ojo con este producto (${obs.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.alertTx,
                  ),
                ),
              ),
            ],
          ),
          for (final o in obs) ...[
            const SizedBox(height: 10),
            Text(
              o.observacion,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              [
                o.todasSucursales
                    ? 'Todas las sucursales'
                    : 'Solo ${o.sucursalNombre ?? 'esta sucursal'}',
                if (o.creadoPor != null) o.creadoPor!,
                if (o.creadoEn != null)
                  '${dos(o.creadoEn!.day)}/${dos(o.creadoEn!.month)}/${o.creadoEn!.year}',
              ].join(' · '),
              style: const TextStyle(fontSize: 12, color: AppColors.alertTx),
            ),
          ],
        ],
      ),
    );
  }
}

/// Texto de la observación global (paso 1 de "Agregar obs global").
class _ObsGlobalDialog extends StatefulWidget {
  const _ObsGlobalDialog({required this.productoCliente});

  /// Lo que pide el cliente — la observación se guarda contra esto.
  final String productoCliente;

  @override
  State<_ObsGlobalDialog> createState() => _ObsGlobalDialogState();
}

class _ObsGlobalDialogState extends State<_ObsGlobalDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Observación global'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Para cuando el cliente pida '),
                TextSpan(
                  text: '"${widget.productoCliente}"',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const TextSpan(
                  text:
                      ', sin importar qué producto le entreguemos. Aparece como alerta en cada pedido.',
                ),
              ],
            ),
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 4,
            minLines: 2,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Ej: solo acepta calibre grande',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: _ctrl.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}

class _Paso {
  const _Paso({
    required this.icono,
    required this.color,
    required this.titulo,
    this.valor,
    this.detalle,
    this.lineas = const [],
  });

  final IconData icono;
  final Color color;
  final String titulo;
  final String? valor;
  final String? detalle;
  final List<String> lineas;
}

class _PasoTile extends StatelessWidget {
  const _PasoTile({required this.paso, required this.ultimo});

  final _Paso paso;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final subtextos = [if (paso.detalle != null) paso.detalle!, ...paso.lineas];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Círculo + línea vertical que une los pasos.
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: paso.color.withValues(alpha: 0.12),
                  ),
                  child: Icon(paso.icono, size: 16, color: paso.color),
                ),
                if (!ultimo)
                  Expanded(child: Container(width: 2, color: AppColors.border)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: ultimo ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          paso.titulo,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      if (paso.valor != null)
                        Text(
                          paso.valor!,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: paso.color,
                          ),
                        ),
                    ],
                  ),
                  for (final t in subtextos)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        t,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Widgets ─────────────────────────

/// "Falta stock": cuánto hay, cuánto falta y las tres salidas (solo las
/// que el usuario tiene permiso de usar).
class _FaltanteCard extends StatelessWidget {
  const _FaltanteCard({
    required this.faltante,
    required this.unidad,
    required this.pickingParcial,
    required this.onEntregar,
    required this.onReemplazar,
    required this.onComprarFuera,
  });

  final FaltanteItem faltante;
  final String unidad;
  final bool pickingParcial;
  final VoidCallback? onEntregar;
  final VoidCallback? onReemplazar;
  final VoidCallback? onComprarFuera;

  @override
  Widget build(BuildContext context) {
    final disp = _fmtCantidad(faltante.disponible);
    final falta = _fmtCantidad(faltante.faltante);
    final sinAcciones =
        onEntregar == null && onReemplazar == null && onComprarFuera == null;

    Widget boton(
      IconData icono,
      String texto,
      String detalle,
      VoidCallback onTap,
    ) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(icono, color: AppColors.alertTx, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texto,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      Text(
                        detalle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.faint),
              ],
            ),
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.alertTx.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.alertTx,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pickingParcial
                      ? 'Picking parcial: falta stock'
                      : 'Falta stock',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.alertTx,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Hay $disp de ${_fmtCantidad(faltante.cantidad)} $unidad · faltan $falta.',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            pickingParcial
                ? 'El subpedido no pasa a control hasta resolver lo que falta (o hasta que entre stock).'
                : 'Si no se resuelve, se espera a que entre stock.',
            style: const TextStyle(fontSize: 13, color: AppColors.alertTx),
          ),
          if (sinAcciones)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Pedile a un supervisor que lo resuelva.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.muted,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          if (onEntregar != null)
            boton(
              Icons.check_circle_outline,
              'Entregar solo $disp $unidad',
              'No se espera stock para el resto',
              onEntregar!,
            ),
          if (onReemplazar != null)
            boton(
              Icons.find_replace,
              'Reemplazar lo que falta',
              'Completar con otro producto',
              onReemplazar!,
            ),
          if (onComprarFuera != null)
            boton(
              Icons.shopping_cart_outlined,
              'Comprar fuera lo que falta',
              'Se da por completado y se avisa a Compras',
              onComprarFuera!,
            ),
        ],
      ),
    );
  }
}

/// "Picking parcial": se pickeó menos de lo pedido porque no había stock
/// para todo. Explica por qué el subpedido no avanza y cómo destrabarlo.
class _AvisoPickingParcial extends StatelessWidget {
  const _AvisoPickingParcial({
    required this.item,
    required this.unidad,
    required this.onEntregar,
  });

  final SubpedidoItemResumen item;
  final String unidad;
  final VoidCallback? onEntregar;

  @override
  Widget build(BuildContext context) {
    final pickeado = _fmtCantidad(item.cantidadPickeada);
    final falta = _fmtCantidad(item.cantidad - item.cantidadPickeada);
    final parcial = item.estado == 'PICKING_PARCIAL';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.alertTx.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.alertTx,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  parcial ? 'Picking parcial' : 'Se pickeó menos de lo pedido',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.alertTx,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Se pickearon $pickeado de ${_fmtCantidad(item.cantidad)} $unidad · faltan $falta.',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          if (parcial) ...[
            const SizedBox(height: 4),
            const Text(
              'No había stock para todo. El subpedido no pasa a control hasta que entre stock '
              '(se manda a pickear solo) o se decida entregar solo lo pickeado.',
              style: TextStyle(fontSize: 13, color: AppColors.alertTx),
            ),
            if (onEntregar != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onEntregar,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.alertTx,
                  side: const BorderSide(color: AppColors.alertTx),
                ),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: Text('Entregar solo $pickeado $unidad'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Fila {
  const _Fila(
    this.etiqueta,
    this.valor, {
    this.destacado = false,
    this.resaltado = false,
    this.detalle,
  });

  final String etiqueta;
  final String valor;
  final bool destacado;
  final bool resaltado;

  /// Texto chico debajo del valor (ej. código del producto).
  final String? detalle;
}

class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.icono,
    required this.titulo,
    required this.color,
    required this.filas,
  });

  final IconData icono;
  final String titulo;
  final Color color;
  final List<_Fila> filas;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...filas.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      f.etiqueta,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: f.resaltado
                        ? Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.waBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              f.valor,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.waTx,
                              ),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.valor,
                                style: TextStyle(
                                  fontSize: f.destacado ? 15 : 14,
                                  fontWeight: f.destacado
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: AppColors.text,
                                ),
                              ),
                              if (f.detalle != null)
                                Text(
                                  f.detalle!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.muted,
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paso 1 de "Cambiar cantidad": ingresar la cantidad nueva.
class _CantidadDialog extends StatefulWidget {
  const _CantidadDialog({
    required this.actual,
    required this.unidad,
    this.permiteDecimales = true,
    this.titulo,
    this.ayuda,
    this.maximo,
  });

  /// Tope (inclusive) para la cantidad, si corresponde.
  final double? maximo;

  final double actual;
  final String unidad;

  /// Por defecto "Nueva cantidad" / "Actual: …".
  final String? titulo;
  final String? ayuda;

  /// false: solo enteros (`unidades.permite_decimales`).
  final bool permiteDecimales;

  @override
  State<_CantidadDialog> createState() => _CantidadDialogState();
}

class _CantidadDialogState extends State<_CantidadDialog> {
  late final _ctrl = TextEditingController(text: _fmtEditable(widget.actual));
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _continuar() {
    final v = double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) {
      setState(() => _error = 'Ingresá una cantidad mayor a 0');
      return;
    }
    if (widget.maximo != null && v > widget.maximo! + 0.0005) {
      setState(
        () => _error =
            'No puede superar ${_fmtCantidad(widget.maximo!)} ${widget.unidad}',
      );
      return;
    }
    if (!widget.permiteDecimales && v != v.truncateToDouble()) {
      setState(() => _error = 'Esta unidad no acepta decimales');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo ?? 'Nueva cantidad'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.numberWithOptions(
          decimal: widget.permiteDecimales,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            widget.permiteDecimales ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]'),
          ),
        ],
        decoration: InputDecoration(
          suffixText: widget.unidad,
          helperText:
              (widget.ayuda ??
                  'Actual: ${_fmtCantidad(widget.actual)} ${widget.unidad}') +
              (widget.permiteDecimales ? '' : ' · solo enteros'),
          errorText: _error,
        ),
        onSubmitted: (_) => _continuar(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(onPressed: _continuar, child: const Text('Continuar')),
      ],
    );
  }
}

/// Confirmación "fuerte" para acciones poco frecuentes: resumen + impacto +
/// tilde "Entiendo…" obligatorio, y opcionalmente escribir una palabra clave
/// (ej. ELIMINAR) para habilitar el botón.
class _ConfirmacionFuerteDialog extends StatefulWidget {
  const _ConfirmacionFuerteDialog({
    required this.titulo,
    required this.resumen,
    required this.impacto,
    required this.botonConfirmar,
    this.destructivo = false,
    this.palabraClave,
  });

  final String titulo;
  final String resumen;
  final String impacto;
  final String botonConfirmar;
  final bool destructivo;
  final String? palabraClave;

  @override
  State<_ConfirmacionFuerteDialog> createState() =>
      _ConfirmacionFuerteDialogState();
}

class _ConfirmacionFuerteDialogState extends State<_ConfirmacionFuerteDialog> {
  bool _entiendo = false;
  String _texto = '';

  bool get _listo =>
      _entiendo &&
      (widget.palabraClave == null ||
          _texto.trim().toUpperCase() == widget.palabraClave);

  @override
  Widget build(BuildContext context) {
    final color = widget.destructivo ? AppColors.erTx : AppColors.accentDark;
    return AlertDialog(
      title: Text(widget.titulo),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.resumen,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.waBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                widget.impacto,
                style: const TextStyle(fontSize: 13, color: AppColors.waTx),
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _entiendo,
              onChanged: (v) => setState(() => _entiendo = v ?? false),
              title: const Text(
                'Entiendo lo que va a pasar',
                style: TextStyle(fontSize: 14),
              ),
            ),
            if (widget.palabraClave != null)
              TextField(
                decoration: InputDecoration(
                  hintText: 'Escribí ${widget.palabraClave} para confirmar',
                ),
                textCapitalization: TextCapitalization.characters,
                onChanged: (v) => setState(() => _texto = v),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: _listo ? () => Navigator.of(context).pop(true) : null,
          child: Text(
            widget.botonConfirmar,
            style: TextStyle(color: _listo ? color : AppColors.faint),
          ),
        ),
      ],
    );
  }
}
