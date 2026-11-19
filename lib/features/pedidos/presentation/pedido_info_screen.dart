import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/auth/usuario_actual.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../../auth/application/auth_controller.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';
import 'widgets/modificar_eta_sheet.dart';
import 'widgets/modificar_lugar_sheet.dart';
import 'widgets/modificar_movil_sheet.dart';
import 'widgets/nuevo_subpedido_blanco_sheet.dart';
import 'widgets/nuevo_subpedido_sheet.dart';

/// Vista de un pedido — llega por `idPedido` (escaneo contextual, ver
/// `escaner/`) y pide los datos ella misma, mismo patrón que `OcInfoScreen`.
/// Es mayormente de solo lectura salvo por el menú de ajustes del AppBar
/// (ver `_AjustesMenuButton`: modificar ETA / lugar de entrega / móvil, o
/// anular el pedido) y el botón "Nuevo subpedido" al pie de la lista (en
/// blanco o desde un "Pedido Estándar" del cliente, ver
/// `_opcionesCargaSubpedido`).
///
/// Pedido simplificado (`detalle.esSimplificado`): en vez de la lista de
/// subpedidos se muestra una tarjeta "Entrega" con el botón "Entregar
/// pedido" (`_EntregaSimplificadoCard`), mismo criterio que la vista
/// simplificada de `PedidoDetallePage.jsx` en la web.
class PedidoInfoScreen extends ConsumerWidget {
  const PedidoInfoScreen({super.key, required this.idPedido});

  final int idPedido;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pedidoInfoProvider(idPedido));
    final detalle = async.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(detalle?.codigoPedido ?? 'Pedido'),
        actions: [if (detalle != null) _AjustesMenuButton(detalle: detalle)],
      ),
      body: async.when(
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
        data: (detalle) => _Contenido(detalle: detalle),
      ),
    );
  }
}

/// Botón "de ajustes" del AppBar — solo aparece si el usuario tiene algún
/// permiso que habilite al menos una de las 4 acciones (Modificar ETA /
/// lugar / móvil, Anular). Agregar subpedidos ya no vive acá: es el botón
/// "Nuevo subpedido" al pie de la pantalla. Cada opción además
/// se filtra por su propia condición (estado del pedido, o si el cliente
/// tiene algún estándar activo), así que puede terminar vacío igual: en ese
/// caso tampoco se muestra el botón.
class _AjustesMenuButton extends ConsumerWidget {
  const _AjustesMenuButton({required this.detalle});

  final PedidoDetalle detalle;

  Future<void> _modEta(BuildContext context, WidgetRef ref) async {
    final repositorio = ref.read(pedidosRepositoryProvider);
    final guardado = await abrirModificarEtaSheet(
      context,
      repositorio,
      detalle,
    );
    if (!guardado || !context.mounted) return;
    ref.invalidate(pedidoInfoProvider(detalle.idPedido));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('ETA actualizada')));
  }

  Future<void> _modLugar(BuildContext context, WidgetRef ref) async {
    final repositorio = ref.read(pedidosRepositoryProvider);
    final guardado = await abrirModificarLugarSheet(
      context,
      repositorio,
      detalle,
    );
    if (!guardado || !context.mounted) return;
    ref.invalidate(pedidoInfoProvider(detalle.idPedido));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lugar de entrega actualizado')),
    );
  }

  Future<void> _modMovil(
    BuildContext context,
    WidgetRef ref, {
    required bool obligatorio,
  }) async {
    final repositorio = ref.read(pedidosRepositoryProvider);
    final guardado = await abrirModificarMovilSheet(
      context,
      repositorio,
      detalle,
      obligatorio: obligatorio,
    );
    if (!guardado || !context.mounted) return;
    ref.invalidate(pedidoInfoProvider(detalle.idPedido));
    // Los subpedidos sin móvil propio heredan el del pedido.
    ref.invalidate(pedidoSubpedidosProvider(detalle.idPedido));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Móvil actualizado')));
  }

  Future<void> _anular(BuildContext context, WidgetRef ref) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Anular pedido'),
        content: const Text(
          'Se anulan todos los subpedidos activos y se liberan las reservas '
          'de stock asociadas. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Anular'),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;

    try {
      final resultado = await ref
          .read(pedidosRepositoryProvider)
          .anular(
            idPedido: detalle.idPedido,
            expectedVersion: detalle.rowVersion,
          );
      if (!context.mounted) return;
      ref.invalidate(pedidoInfoProvider(detalle.idPedido));
      ref.invalidate(pedidoSubpedidosProvider(detalle.idPedido));
      ref.invalidate(pedidosSinSubpedidosProvider);
      ref.invalidate(pedidosSeguimientoProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pedido anulado (${resultado.subpedidosAnulados} subpedido${resultado.subpedidosAnulados != 1 ? 's' : ''})',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describeError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).value;
    final editable = detalle.estado == 'BORRADOR' || detalle.estado == 'ACTIVO';
    final anulable =
        detalle.estado != 'ANULADO' && detalle.estado != 'FINALIZADO';

    // Si Ajustes -> Ventas -> Nuevo pedido apaga el móvil, tampoco se ofrece
    // modificarlo. Mientras carga la config se asume habilitado.
    final config = ref.watch(pedidosConfigCreacionProvider).value;
    final movilHabilitado = config?.vehiculoEntregaHabilitado ?? true;
    final movilObligatorio = config?.vehiculoEntregaObligatorio ?? false;

    final puedeEditar = usuario?.tienePermiso('pedidos.editar') ?? false;
    final puedeModEta = puedeEditar && editable;
    final puedeModLugar = puedeEditar && editable;
    final puedeModMovil = puedeEditar && editable && movilHabilitado;
    final puedeAnular = puedeEditar && anulable;

    final items = <PopupMenuEntry<String>>[
      if (puedeModEta)
        const PopupMenuItem(
          value: 'mod_eta',
          child: _MenuItemRow(
            icono: Icons.event_outlined,
            texto: 'Modificar ETA',
          ),
        ),
      if (puedeModLugar)
        const PopupMenuItem(
          value: 'mod_lugar',
          child: _MenuItemRow(
            icono: Icons.place_outlined,
            texto: 'Modificar lugar de entrega',
          ),
        ),
      if (puedeModMovil)
        const PopupMenuItem(
          value: 'mod_movil',
          child: _MenuItemRow(
            icono: Icons.local_shipping_outlined,
            texto: 'Modificar móvil',
          ),
        ),
      if (puedeAnular) ...[
        if (puedeModEta || puedeModLugar || puedeModMovil)
          const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'anular',
          child: _MenuItemRow(
            icono: Icons.cancel_outlined,
            texto: 'Anular pedido',
            color: AppColors.erTx,
          ),
        ),
      ],
    ];

    if (items.isEmpty) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      icon: const Icon(Icons.settings_outlined),
      itemBuilder: (context) => items,
      onSelected: (value) {
        switch (value) {
          case 'mod_eta':
            _modEta(context, ref);
          case 'mod_lugar':
            _modLugar(context, ref);
          case 'mod_movil':
            _modMovil(context, ref, obligatorio: movilObligatorio);
          case 'anular':
            _anular(context, ref);
        }
      },
    );
  }
}

// =========================================================
// NUEVO SUBPEDIDO (botón al pie de la lista y del estado vacío)
// =========================================================

/// Qué formas de agregar un subpedido ofrece la app para este pedido:
/// permiso `pedidos.crear`, pedido BORRADOR/ACTIVO, no simplificado, y los
/// switches de "Cargar subpedido desde la app" (Ajustes -> Ventas -> Nuevo
/// pedido). "Estándar" además exige que el cliente tenga alguno activo.
({bool blanco, bool estandar}) _opcionesCargaSubpedido(
  WidgetRef ref,
  PedidoDetalle detalle,
  UsuarioActual? usuario,
) {
  final tieneCrear = usuario?.tienePermiso('pedidos.crear') ?? false;
  final editable = detalle.estado == 'BORRADOR' || detalle.estado == 'ACTIVO';
  if (!tieneCrear || !editable || detalle.esSimplificado) {
    return (blanco: false, estandar: false);
  }
  final config = ref.watch(pedidosConfigCreacionProvider).value;
  final blanco = config?.appSubpedidoBlancoHabilitado ?? false;
  var estandar = false;
  // Solo se pide la lista de estándares del cliente si la opción está prendida.
  if (config?.appSubpedidoEstandarHabilitado ?? false) {
    estandar =
        ref
            .watch(pedidoEstandaresActivosProvider(detalle.idCliente))
            .value
            ?.isNotEmpty ??
        false;
  }
  return (blanco: blanco, estandar: estandar);
}

void _refrescarTrasCargarSubpedido(WidgetRef ref, PedidoDetalle detalle) {
  ref.invalidate(pedidoSubpedidosProvider(detalle.idPedido));
  // El pedido pudo haber estado en el grupo "Sin subpedidos" del Home de
  // Pedidos — ahora ya tiene, así que esas fuentes quedan desactualizadas
  // hasta que se refresquen.
  ref.invalidate(pedidosSinSubpedidosProvider);
  ref.invalidate(pedidosSeguimientoProvider);
}

Future<void> _cargarSubpedidoEstandar(
  BuildContext context,
  WidgetRef ref,
  PedidoDetalle detalle,
) async {
  final repositorio = ref.read(pedidosRepositoryProvider);
  final resultado = await abrirNuevoSubpedidoSheet(
    context,
    repositorio,
    idPedido: detalle.idPedido,
    idCliente: detalle.idCliente,
  );
  if (resultado == null || !context.mounted) return;
  _refrescarTrasCargarSubpedido(ref, detalle);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        '${resultado.totalSubpedidos} subpedido${resultado.totalSubpedidos != 1 ? 's' : ''} '
        'creado${resultado.totalSubpedidos != 1 ? 's' : ''} desde "${resultado.nombreEstandar}"',
      ),
    ),
  );
}

Future<void> _cargarSubpedidoBlanco(
  BuildContext context,
  WidgetRef ref,
  PedidoDetalle detalle,
) async {
  final repositorio = ref.read(pedidosRepositoryProvider);
  final tipo = await abrirNuevoSubpedidoBlancoSheet(
    context,
    repositorio,
    idPedido: detalle.idPedido,
  );
  if (tipo == null || !context.mounted) return;
  _refrescarTrasCargarSubpedido(ref, detalle);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Subpedido "${tipo.nombre}" creado en blanco')),
  );
}

/// "Nuevo subpedido": con las dos formas habilitadas (en blanco y
/// estándar) abre un selector; con una sola va directo.
Future<void> _nuevoSubpedido(
  BuildContext context,
  WidgetRef ref,
  PedidoDetalle detalle,
  ({bool blanco, bool estandar}) opciones,
) async {
  if (opciones.blanco && opciones.estandar) {
    final elegido = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_box_outlined),
              title: const Text('Subpedido en blanco'),
              subtitle: const Text(
                'Solo el tipo; los ítems se cargan desde la web',
              ),
              onTap: () => Navigator.of(context).pop('blanco'),
            ),
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text('Cargar estándar'),
              subtitle: const Text(
                'Subpedidos e ítems de un estándar del cliente',
              ),
              onTap: () => Navigator.of(context).pop('estandar'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || elegido == null) return;
    if (elegido == 'blanco') {
      return _cargarSubpedidoBlanco(context, ref, detalle);
    }
    return _cargarSubpedidoEstandar(context, ref, detalle);
  }
  if (opciones.blanco) return _cargarSubpedidoBlanco(context, ref, detalle);
  return _cargarSubpedidoEstandar(context, ref, detalle);
}

/// Estado vacío de la lista de subpedidos: mensaje + botón "Nuevo
/// subpedido" si hay alguna forma habilitada.
class _SinSubpedidosCard extends ConsumerWidget {
  const _SinSubpedidosCard({required this.detalle});

  final PedidoDetalle detalle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).value;
    final opciones = _opcionesCargaSubpedido(ref, detalle, usuario);
    final puedeCargar = opciones.blanco || opciones.estandar;

    return _Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const Text(
              'Este pedido no tiene subpedidos',
              style: TextStyle(color: AppColors.muted),
            ),
            if (puedeCargar) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () =>
                    _nuevoSubpedido(context, ref, detalle, opciones),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo subpedido'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Botón "Nuevo subpedido" al pie de la lista — solo si el usuario tiene
/// `pedidos.crear` y hay alguna forma de carga habilitada (ver
/// `_opcionesCargaSubpedido`); si no, no ocupa lugar.
class _NuevoSubpedidoBoton extends ConsumerWidget {
  const _NuevoSubpedidoBoton({required this.detalle});

  final PedidoDetalle detalle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).value;
    final opciones = _opcionesCargaSubpedido(ref, detalle, usuario);
    if (!opciones.blanco && !opciones.estandar) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => _nuevoSubpedido(context, ref, detalle, opciones),
          icon: const Icon(Icons.add),
          label: const Text('Nuevo subpedido'),
        ),
      ),
    );
  }
}

class _MenuItemRow extends StatelessWidget {
  const _MenuItemRow({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, size: 18, color: color ?? AppColors.text),
        const SizedBox(width: 12),
        Text(texto, style: TextStyle(color: color ?? AppColors.text)),
      ],
    );
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido({required this.detalle});

  final PedidoDetalle detalle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subpedidosAsync = ref.watch(
      pedidoSubpedidosProvider(detalle.idPedido),
    );

    if (detalle.esSimplificado) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _CabeceraCard(detalle: detalle),
          const SizedBox(height: 16),
          subpedidosAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text(
              describeError(e),
              style: const TextStyle(color: AppColors.erTx),
            ),
            data: (subpedidos) => _EntregaSimplificadoCard(
              detalle: detalle,
              subpedidos: subpedidos,
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _CabeceraCard(detalle: detalle),
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'SUBPEDIDOS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.muted,
            ),
          ),
        ),
        subpedidosAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              describeError(e),
              style: const TextStyle(color: AppColors.erTx),
            ),
          ),
          data: (todos) {
            // Los anulados no se listan; solo si el pedido entero está
            // anulado se muestran (si no, la pantalla quedaría vacía).
            final subpedidos = detalle.estado == 'ANULADO'
                ? todos
                : todos.where((s) => s.estado != 'ANULADO').toList();
            return subpedidos.isEmpty
              ? _SinSubpedidosCard(detalle: detalle)
              : Column(
                  children: [
                    for (final sp in subpedidos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SubpedidoRow(
                          subpedido: sp,
                          codigoPedido: detalle.codigoPedido,
                        ),
                      ),
                    _NuevoSubpedidoBoton(detalle: detalle),
                  ],
                );
          },
        ),
      ],
    );
  }
}

/// Tarjeta "Entrega" del pedido simplificado: tipo(s) de subpedido, estado y
/// el botón "Entregar pedido" mientras haya algo CONFIRMADO (permiso
/// `pedidos_subpedidos.entregar`, el mismo que pide el servidor).
class _EntregaSimplificadoCard extends ConsumerStatefulWidget {
  const _EntregaSimplificadoCard({
    required this.detalle,
    required this.subpedidos,
  });

  final PedidoDetalle detalle;
  final List<SubpedidoResumen> subpedidos;

  @override
  ConsumerState<_EntregaSimplificadoCard> createState() =>
      _EntregaSimplificadoCardState();
}

class _EntregaSimplificadoCardState
    extends ConsumerState<_EntregaSimplificadoCard> {
  bool _entregando = false;

  Future<void> _entregar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Entregar pedido'),
        content: const Text(
          'Se da el pedido por entregado y pasa directo a Pendiente de facturación.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Entregar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() => _entregando = true);
    try {
      await ref
          .read(pedidosRepositoryProvider)
          .entregarSimplificado(widget.detalle.idPedido);
      if (!mounted) return;
      ref.invalidate(pedidoInfoProvider(widget.detalle.idPedido));
      ref.invalidate(pedidoSubpedidosProvider(widget.detalle.idPedido));
      ref.invalidate(pedidosSeguimientoProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pedido entregado')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _entregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).value;
    final puedeEntregar =
        usuario?.tienePermiso('pedidos_subpedidos.entregar') ?? false;
    final anulado = widget.detalle.estado == 'ANULADO';
    final pendientes = widget.subpedidos
        .where((sp) => sp.estado == 'CONFIRMADO')
        .toList();
    final tipos = widget.subpedidos
        .map((sp) => sp.tipoNombre)
        .where((t) => t.isNotEmpty)
        .toSet()
        .join(', ');
    final estados = widget.subpedidos.map((sp) => sp.estado).toSet();

    final String mensaje;
    if (anulado) {
      mensaje = 'El pedido está anulado.';
    } else if (pendientes.isNotEmpty) {
      mensaje = puedeEntregar
          ? 'Listo para entregar. Al entregar pasa directo a Pendiente de facturación.'
          : 'Listo para entregar. No tenés permiso para confirmar entregas.';
    } else {
      mensaje = 'El pedido ya fue entregado.';
    }

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Entrega',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              for (final e in estados) ...[
                const SizedBox(width: 6),
                _EstadoBadge(estado: e),
              ],
            ],
          ),
          if (tipos.isNotEmpty)
            _FilaDato(icono: Icons.layers_outlined, texto: tipos),
          const SizedBox(height: 10),
          Text(
            mensaje,
            style: const TextStyle(fontSize: 13, color: AppColors.sub),
          ),
          if (!anulado && pendientes.isNotEmpty && puedeEntregar) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _entregando ? null : _entregar,
                icon: _entregando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.inventory_2_outlined),
                label: Text(_entregando ? 'Entregando…' : 'Entregar pedido'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CabeceraCard extends StatelessWidget {
  const _CabeceraCard({required this.detalle});

  final PedidoDetalle detalle;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  detalle.clienteNombre,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              _EstadoBadge(estado: detalle.estado),
            ],
          ),
          const SizedBox(height: 10),
          _FilaDato(
            icono: Icons.confirmation_number_outlined,
            texto: detalle.codigoPedido,
          ),
          if (detalle.clienteSucursalNombre != null)
            _FilaDato(
              icono: Icons.store_outlined,
              texto: detalle.clienteSucursalNombre!,
            ),
          if (detalle.eta != null)
            _FilaDato(
              icono: Icons.event_outlined,
              texto: 'ETA: ${formatFechaHora(detalle.eta!)}',
            ),
          if (detalle.vehiculoNombre != null)
            _FilaDato(
              icono: Icons.local_shipping_outlined,
              texto: detalle.vehiculoNombre!,
            ),
          if (detalle.observaciones != null &&
              detalle.observaciones!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              detalle.observaciones!,
              style: const TextStyle(fontSize: 13, color: AppColors.sub),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubpedidoRow extends StatelessWidget {
  const _SubpedidoRow({required this.subpedido, required this.codigoPedido});

  final SubpedidoResumen subpedido;
  final String codigoPedido;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push(
          '/pedidos/subpedido/${subpedido.idPedidoSubpedido}/items',
          extra: subpedido,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${subpedido.tipoNombre} ($codigoPedido)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _EstadoBadge(estado: subpedido.estado),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppColors.faint, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaDato extends StatelessWidget {
  const _FilaDato({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icono, size: 16, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 13, color: AppColors.sub),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoBadge extends StatelessWidget {
  const _EstadoBadge({required this.estado});

  final String estado;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        estado,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.sub,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}
