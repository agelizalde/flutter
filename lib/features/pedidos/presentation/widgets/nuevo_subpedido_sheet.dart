import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../data/pedidos_repository.dart';
import '../../domain/pedido_models.dart';

// =========================================================
// "Nuevo subpedido": recuadro centrado para elegir la forma
// =========================================================

/// Recuadro centrado con las formas de cargar un subpedido ("blanco" /
/// "estandar"). Devuelve la elegida o `null` si se cerró.
Future<String?> abrirElegirFormaSubpedidoDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (context) => _DialogBase(
      titulo: 'Nuevo subpedido',
      subtitulo: '¿Cómo querés cargarlo?',
      icono: Icons.playlist_add,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _OpcionCard(
              icono: Icons.star_rounded,
              iconoColor: AppColors.prioridadMedia,
              iconoFondo: AppColors.waBg,
              titulo: 'Cargar estándar',
              descripcion: 'Subpedidos e ítems de un estándar del cliente',
              onTap: () => Navigator.of(context).pop('estandar'),
            ),
            const SizedBox(height: 12),
            _OpcionCard(
              icono: Icons.add_box_outlined,
              iconoColor: AppColors.accent,
              iconoFondo: AppColors.accentSoft,
              titulo: 'Subpedido en blanco',
              descripcion: 'Solo el tipo; los ítems se cargan desde la web',
              onTap: () => Navigator.of(context).pop('blanco'),
            ),
          ],
        ),
      ),
    ),
  );
}

// =========================================================
// "Cargar estándar": recuadro centrado con la lista
// =========================================================

/// Alta de subpedidos sobre un pedido ya creado desde un "Pedido Estándar"
/// del cliente (ver `pedidos_estandar_service.py`). La app de depósito no
/// arma ítems desde cero, así que restringe a plantillas cargadas en la web.
///
/// Lista arriba, con estrella, los estándares asignados a la sucursal del
/// pedido; debajo, los del cliente (sin sucursal). Los de otras sucursales
/// nunca llegan (`filtrar_sucursal=true` en el backend, que además solo
/// devuelve activos). Elegir uno crea, en una sola transacción, todos sus
/// subpedidos + ítems (`POST /pedidos/estandar/{id}/aplicar`).
/// Devuelve el resultado, o `null` si se canceló.
Future<EstandarAplicarResultado?> abrirNuevoSubpedidoSheet(
  BuildContext context,
  PedidosRepository repositorio, {
  required int idPedido,
  required int idCliente,
  int? idClienteSucursal,
}) {
  return showDialog<EstandarAplicarResultado>(
    context: context,
    builder: (context) => _ElegirEstandarDialog(
      repositorio: repositorio,
      idPedido: idPedido,
      idCliente: idCliente,
      idClienteSucursal: idClienteSucursal,
    ),
  );
}

class _ElegirEstandarDialog extends StatefulWidget {
  const _ElegirEstandarDialog({
    required this.repositorio,
    required this.idPedido,
    required this.idCliente,
    this.idClienteSucursal,
  });

  final PedidosRepository repositorio;
  final int idPedido;
  final int idCliente;
  final int? idClienteSucursal;

  @override
  State<_ElegirEstandarDialog> createState() => _ElegirEstandarDialogState();
}

class _ElegirEstandarDialogState extends State<_ElegirEstandarDialog> {
  late Future<List<PedidoEstandarResumen>> _future;
  PedidoEstandarResumen? _elegido;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _future = widget.repositorio.estandaresDeCliente(
      widget.idCliente,
      idClienteSucursal: widget.idClienteSucursal,
      filtrarSucursal: true,
    );
  }

  bool _esDeLaSucursal(PedidoEstandarResumen e) =>
      widget.idClienteSucursal != null &&
      e.idClienteSucursal == widget.idClienteSucursal;

  Future<void> _crear() async {
    final elegido = _elegido;
    if (elegido == null) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final resultado = await widget.repositorio.aplicarEstandar(
        idPedidoEstandar: elegido.idPedidoEstandar,
        idPedido: widget.idPedido,
      );
      if (!mounted) return;
      Navigator.of(context).pop(resultado);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = describeError(e);
        _guardando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _DialogBase(
      titulo: 'Cargar estándar',
      subtitulo: 'Elegí la plantilla a aplicar',
      icono: Icons.star_rounded,
      iconoColor: AppColors.prioridadMedia,
      iconoFondo: AppColors.waBg,
      child: Flexible(
        child: FutureBuilder<List<PedidoEstandarResumen>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return _Mensaje(
                texto: describeError(snap.error!),
                accion: TextButton.icon(
                  onPressed: () => setState(_cargar),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              );
            }
            final todos = snap.data ?? const <PedidoEstandarResumen>[];
            if (todos.isEmpty) {
              return const _Mensaje(
                texto: 'El cliente no tiene estándares activos',
              );
            }
            final deSucursal = todos.where(_esDeLaSucursal).toList();
            final delCliente = todos
                .where((e) => !_esDeLaSucursal(e))
                .toList();

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    children: [
                      if (deSucursal.isNotEmpty) ...[
                        _SeccionTitulo(
                          texto:
                              'Asignado a ${deSucursal.first.sucursalNombre ?? 'la sucursal'}',
                          icono: Icons.star_rounded,
                          color: AppColors.prioridadMedia,
                        ),
                        for (final e in deSucursal)
                          _EstandarTile(
                            estandar: e,
                            destacado: true,
                            seleccionado:
                                _elegido?.idPedidoEstandar ==
                                e.idPedidoEstandar,
                            onTap: _guardando
                                ? null
                                : () => setState(() => _elegido = e),
                          ),
                      ],
                      if (delCliente.isNotEmpty) ...[
                        _SeccionTitulo(
                          texto: deSucursal.isNotEmpty
                              ? 'Otros estándares del cliente'
                              : 'Estándares del cliente',
                          icono: Icons.business_outlined,
                          color: AppColors.muted,
                        ),
                        for (final e in delCliente)
                          _EstandarTile(
                            estandar: e,
                            destacado: false,
                            seleccionado:
                                _elegido?.idPedidoEstandar ==
                                e.idPedidoEstandar,
                            onTap: _guardando
                                ? null
                                : () => setState(() => _elegido = e),
                          ),
                      ],
                    ],
                  ),
                ),
                _Pie(
                  elegido: _elegido,
                  guardando: _guardando,
                  error: _error,
                  onCancelar: () => Navigator.of(context).pop(),
                  onCrear: _crear,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// =========================================================
// Piezas visuales
// =========================================================

class _DialogBase extends StatelessWidget {
  const _DialogBase({
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.child,
    this.iconoColor = AppColors.accent,
    this.iconoFondo = AppColors.accentSoft,
  });

  final String titulo;
  final String subtitulo;
  final IconData icono;
  final Color iconoColor;
  final Color iconoFondo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height;
    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440, maxHeight: alto * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 8, 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconoFondo,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icono, color: iconoColor),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitulo,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _OpcionCard extends StatelessWidget {
  const _OpcionCard({
    required this.icono,
    required this.iconoColor,
    required this.iconoFondo,
    required this.titulo,
    required this.descripcion,
    required this.onTap,
  });

  final IconData icono;
  final Color iconoColor;
  final Color iconoFondo;
  final String titulo;
  final String descripcion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconoFondo,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: iconoColor, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      descripcion,
                      style: const TextStyle(
                        fontSize: 12.5,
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
    );
  }
}

class _SeccionTitulo extends StatelessWidget {
  const _SeccionTitulo({
    required this.texto,
    required this.icono,
    required this.color,
  });

  final String texto;
  final IconData icono;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Row(
        children: [
          Icon(icono, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              texto.toUpperCase(),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstandarTile extends StatelessWidget {
  const _EstandarTile({
    required this.estandar,
    required this.destacado,
    required this.seleccionado,
    required this.onTap,
  });

  final PedidoEstandarResumen estandar;
  final bool destacado;
  final bool seleccionado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borde = seleccionado
        ? AppColors.accent
        : destacado
        ? AppColors.prioridadMedia.withValues(alpha: 0.5)
        : AppColors.border;
    final fondo = seleccionado
        ? AppColors.accentSoft
        : destacado
        ? AppColors.waBg
        : AppColors.surface;
    final e = estandar;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: fondo,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borde, width: seleccionado ? 1.6 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                Icon(
                  destacado ? Icons.star_rounded : Icons.description_outlined,
                  color: destacado ? AppColors.prioridadMedia : AppColors.faint,
                  size: destacado ? 26 : 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.nombre,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      if (e.descripcion != null &&
                          e.descripcion!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          e.descripcion!.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.sub,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _Chip(
                            icono: Icons.layers_outlined,
                            texto:
                                '${e.cantidadSubpedidos} subpedido${e.cantidadSubpedidos != 1 ? 's' : ''}',
                          ),
                          _Chip(
                            icono: Icons.inventory_2_outlined,
                            texto:
                                '${e.cantidadItems} ítem${e.cantidadItems != 1 ? 's' : ''}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  seleccionado
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color: seleccionado ? AppColors.accent : AppColors.borderStrong,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 13, color: AppColors.muted),
          const SizedBox(width: 4),
          Text(
            texto,
            style: const TextStyle(fontSize: 11.5, color: AppColors.sub),
          ),
        ],
      ),
    );
  }
}

class _Pie extends StatelessWidget {
  const _Pie({
    required this.elegido,
    required this.guardando,
    required this.error,
    required this.onCancelar,
    required this.onCrear,
  });

  final PedidoEstandarResumen? elegido;
  final bool guardando;
  final String? error;
  final VoidCallback onCancelar;
  final VoidCallback onCrear;

  @override
  Widget build(BuildContext context) {
    final e = elegido;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        color: AppColors.soft,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            e == null
                ? 'Tocá un estándar para elegirlo'
                : 'Se van a crear ${e.cantidadSubpedidos} subpedido${e.cantidadSubpedidos != 1 ? 's' : ''} '
                      'con ${e.cantidadItems} ítem${e.cantidadItems != 1 ? 's' : ''} en total.',
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.erBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                error!,
                style: const TextStyle(fontSize: 12.5, color: AppColors.erTx),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: guardando ? null : onCancelar,
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: e == null || guardando ? null : onCrear,
                  icon: guardando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Crear subpedido'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.texto, this.accion});

  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          if (accion != null) ...[const SizedBox(height: 8), accion!],
        ],
      ),
    );
  }
}
