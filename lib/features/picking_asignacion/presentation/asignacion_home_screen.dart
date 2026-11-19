import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../../auth/application/auth_controller.dart';
import '../application/asignacion_providers.dart';
import '../domain/asignacion_models.dart';
import 'asignacion_ayuda.dart';

/// Permiso de ACCIÓN del módulo — el mismo que exige el backend para guardar
/// ubicación de armado y asignar (`picking_asignacion.asignar`), es decir, lo
/// que permite operar la pestaña "Asignar picking" de
/// `/operaciones/pedidos/pedido/:id/:sub` en la web. La tarjeta del Home se
/// gatea aparte con `app.picking_asignacion.ver` (patrón de toda la app).
const permisoAsignarPickers = 'picking_asignacion.asignar';

/// Qué le toca hacer al usuario con cada subpedido. El color de la tarjeta
/// sale de acá: cálido = hay que actuar, verde = ya está.
enum _Accion {
  /// En PICKING sin ningún picker: lo más urgente.
  asignar,

  /// En PICKING con algunas zonas sin picker.
  completar,

  /// CONFIRMADO: elegir lugar + equipo y pasarlo a picking.
  iniciar,

  /// Todo asignado: no hace falta nada (se puede modificar).
  listo,

  /// En PICKING pero sin nada para retirar del depósito.
  sinProductos,
}

_Accion _accionDe(SubpedidoAsignable s) {
  if (s.esConfirmado) return _Accion.iniciar;
  if (s.rowsTotal == 0) return _Accion.sinProductos;
  if (s.asignacionCompleta) return _Accion.listo;
  if (s.parcial) return _Accion.completar;
  return _Accion.asignar;
}

class _Estilo {
  const _Estilo(this.label, this.color, this.bg, this.icono);

  final String label;
  final Color color;
  final Color bg;
  final IconData icono;
}

const _rojo = Color(0xFFDC2626);
const _ambar = Color(0xFFD97706);
const _azul = Color(0xFF2563EB);
const _verde = Color(0xFF16A34A);

_Estilo _estiloDe(_Accion a) => switch (a) {
      _Accion.asignar => const _Estilo('Asignar pickers', _rojo, Color(0xFFFEF2F2), Icons.person_add_alt_1),
      _Accion.completar => const _Estilo('Completar', _ambar, Color(0xFFFFFBEB), Icons.group_add_outlined),
      _Accion.iniciar => const _Estilo('Iniciar picking', _azul, Color(0xFFEFF6FF), Icons.play_arrow_rounded),
      _Accion.listo => const _Estilo('Asignado', _verde, Color(0xFFF0FDF4), Icons.check_circle),
      _Accion.sinProductos => const _Estilo('Sin productos', AppColors.muted, AppColors.soft, Icons.remove_circle_outline),
    };

/// Orden en la lista: primero lo que pide acción, al final lo resuelto.
/// Dentro de cada grupo se respeta el orden del backend (ETA ascendente).
int _prioridad(_Accion a) => switch (a) {
      _Accion.asignar => 0,
      _Accion.completar => 1,
      _Accion.iniciar => 2,
      _Accion.sinProductos => 3,
      _Accion.listo => 4,
    };

/// Entrada a "Asignar pickers" (`/picking-asignacion`): paso 1 del flujo —
/// elegir el pedido/subpedido a armar. Trae CONFIRMADOS (todavía sin pasar
/// a picking: pasan a PICKING al terminar la asignación) y en PICKING.
class AsignacionHomeScreen extends ConsumerStatefulWidget {
  const AsignacionHomeScreen({super.key});

  @override
  ConsumerState<AsignacionHomeScreen> createState() => _AsignacionHomeScreenState();
}

class _AsignacionHomeScreenState extends ConsumerState<AsignacionHomeScreen> {
  final _buscar = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  List<SubpedidoAsignable> _filtrarYOrdenar(List<SubpedidoAsignable> items) {
    final q = _q.toLowerCase();
    final filtrados = items.where((s) {
      if (q.isEmpty) return true;
      return (s.clienteNombre ?? '').toLowerCase().contains(q) ||
          (s.sucursalNombre ?? '').toLowerCase().contains(q);
    }).toList();
    // sort estable: List.sort no lo garantiza, así que se desempata por
    // la posición original.
    final idx = {for (var i = 0; i < filtrados.length; i++) filtrados[i].idPedidoSubpedido: i};
    filtrados.sort((a, b) {
      final c = _prioridad(_accionDe(a)).compareTo(_prioridad(_accionDe(b)));
      return c != 0 ? c : idx[a.idPedidoSubpedido]!.compareTo(idx[b.idPedidoSubpedido]!);
    });
    return filtrados;
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).value;
    final appBar = AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Volver al menú principal',
        onPressed: () => context.go('/'),
      ),
      title: const Text('Asignar pickers'),
      actions: [
        IconButton(
          icon: const Icon(Icons.help_outline),
          tooltip: '¿Cómo funciona?',
          onPressed: () => abrirAyudaAsignacion(context),
        ),
      ],
    );

    if (usuario != null && !usuario.tienePermiso(permisoAsignarPickers)) {
      return Scaffold(
        appBar: appBar,
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No tenés permiso para asignar pickers.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ),
      );
    }

    final async = ref.watch(subpedidosAsignablesProvider);

    return Scaffold(
      appBar: appBar,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: TextField(
              controller: _buscar,
              onChanged: (v) => setState(() => _q = v.trim()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar por cliente o sucursal',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _buscar.clear();
                          setState(() => _q = '');
                        },
                      ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(subpedidosAsignablesProvider),
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ListView(
                  children: [
                    const SizedBox(height: 60),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        describeError(e),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.erTx),
                      ),
                    ),
                  ],
                ),
                data: (items) {
                  final visibles = _filtrarYOrdenar(items);
                  if (visibles.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 80),
                        Icon(
                          items.isEmpty ? Icons.task_alt : Icons.search_off,
                          size: 56,
                          color: AppColors.faint,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          items.isEmpty
                              ? 'Todo al día: no hay pedidos para asignar'
                              : 'Ningún cliente o sucursal coincide con "$_q"',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ],
                    );
                  }
                  final pendientes = visibles.where((s) => _prioridad(_accionDe(s)) <= 2).length;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      _Resumen(pendientes: pendientes, total: visibles.length),
                      const SizedBox(height: 10),
                      for (final s in visibles) ...[
                        _SubpedidoTile(
                          subpedido: s,
                          onTap: () => context.push('/picking-asignacion/subpedido/${s.idPedidoSubpedido}'),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Una línea arriba de la lista: cuánto queda por hacer.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.pendientes, required this.total});

  final int pendientes;
  final int total;

  @override
  Widget build(BuildContext context) {
    final hayTrabajo = pendientes > 0;
    return Row(
      children: [
        Icon(
          hayTrabajo ? Icons.pending_actions : Icons.task_alt,
          size: 16,
          color: hayTrabajo ? _rojo : _verde,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            hayTrabajo
                ? '$pendientes de $total esperan que asignes'
                : 'Todos los pedidos ya tienen pickers',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: hayTrabajo ? AppColors.text : _verde,
            ),
          ),
        ),
      ],
    );
  }
}

class _SubpedidoTile extends StatelessWidget {
  const _SubpedidoTile({required this.subpedido, required this.onTap});

  final SubpedidoAsignable subpedido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = subpedido;
    final accion = _accionDe(s);
    final estilo = _estiloDe(accion);
    final resuelto = accion == _Accion.listo || accion == _Accion.sinProductos;

    final cliente = s.clienteNombre?.trim().isNotEmpty == true ? s.clienteNombre!.trim() : 'Sin cliente';
    final sucursal = s.sucursalNombre?.trim();
    final tipo = s.tipoNombre?.trim().isNotEmpty == true ? s.tipoNombre!.trim() : 'Subpedido';
    final vencido = s.eta != null && s.eta!.isBefore(DateTime.now()) && !resuelto;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Franja de color: se lee de un vistazo qué hay que hacer.
              Container(width: 5, color: estilo.color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Fila 1: Cliente / Sucursal ............ Estado
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: cliente,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: resuelto ? AppColors.sub : AppColors.text,
                                    ),
                                  ),
                                  if (sucursal != null && sucursal.isNotEmpty)
                                    TextSpan(
                                      text: ' / $sucursal',
                                      style: const TextStyle(fontWeight: FontWeight.w500, color: AppColors.muted),
                                    ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, height: 1.25),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _EstadoChip(estilo: estilo, destacado: !resuelto),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Fila 2: Tipo de subpedido / ETA
                      Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 14, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              tipo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text('/', style: TextStyle(fontSize: 13, color: AppColors.faint)),
                          ),
                          Icon(Icons.schedule, size: 14, color: vencido ? _rojo : AppColors.muted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              s.eta != null ? formatFechaHora(s.eta!) : 'Sin ETA',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: vencido ? FontWeight.w700 : FontWeight.w500,
                                color: vencido ? _rojo : AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (accion == _Accion.completar) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${s.rowsConPicker} de ${s.rowsTotal} ítems con picker',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _ambar),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Estado como llamada a la acción: relleno sólido cuando hay que hacer
/// algo, tono suave cuando ya está resuelto.
class _EstadoChip extends StatelessWidget {
  const _EstadoChip({required this.estilo, required this.destacado});

  final _Estilo estilo;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final fg = destacado ? Colors.white : estilo.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: destacado ? estilo.color : estilo.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(estilo.icono, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(estilo.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
        ],
      ),
    );
  }
}
