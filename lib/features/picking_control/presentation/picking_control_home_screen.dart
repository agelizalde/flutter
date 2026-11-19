import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/application/auth_controller.dart';
import '../application/picking_control_providers.dart';
import '../domain/picking_control_models.dart';

/// Label corto de un modo de control, para badges/textos.
String modoControlLabel(String? modo) {
  switch (modo) {
    case 'CAJON':
      return 'Por cajón';
    case 'PRODUCTO':
      return 'Por producto';
    case 'LISTA':
      return 'Lista completa';
    default:
      return 'Libre';
  }
}

/// Permiso que distingue al supervisor (puede asignar y tomar cualquier
/// subpedido) del controlador puro (solo ve lo que le asignaron).
const permisoSupervisorControl = 'control_picking.asignar';

/// ¿Puedo abrir/tomar este subpedido?
///  - Controlador puro: solo si me lo asignaron y nadie lo arrancó.
///  - Supervisor: cualquiera sin sesión en curso (libre, asignado a mí o a
///    otro — puede tomarlo él o reasignarlo).
bool subpedidoDisponibleParaMi(SubpedidoControl sp, int? miId, {required bool esSupervisor}) {
  if (sp.controlActivo != null) return false;
  if (esSupervisor) return true;
  return miId != null && sp.asignacion?.idUsuarioAsignado == miId;
}

/// ¿Es un control que YO tomé y todavía no confirmé?
bool subpedidoEnCursoMio(SubpedidoControl sp, int? miId) =>
    miId != null && sp.controlActivo?.idUsuarioControlador == miId;

/// Entrada al módulo de control (`/picking-control`). Flujo:
///  1. Arriba, alerta con los controles que tomé y no terminé (para retomar
///     después de salir del módulo).
///  2. Lista de pedidos con al menos un subpedido apto para controlar.
///  3. Elegir pedido → elegir subpedido → tomar el control eligiendo el modo
///     (ver `PickingControlDetalleScreen`) → controlar.
class PickingControlHomeScreen extends ConsumerWidget {
  const PickingControlHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).value;
    if (usuario != null && !usuario.tienePermiso('control_picking.controlar')) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Volver al menú principal',
            onPressed: () => context.go('/'),
          ),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No tenés permiso para ver el módulo de control de picking.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ),
      );
    }

    final async = ref.watch(subpedidosControlProvider);
    final miId = usuario?.idUsuario;
    final esSupervisor = usuario?.tienePermiso(permisoSupervisorControl) ?? false;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Volver al menú principal',
          onPressed: () => context.go('/'),
        ),
        title: const Text('Control de picking'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(subpedidosControlProvider),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              const SizedBox(height: 60),
              Center(child: Text(describeError(e), style: const TextStyle(color: AppColors.erTx))),
            ],
          ),
          data: (subpedidos) {
            final enCurso = subpedidos.where((sp) => subpedidoEnCursoMio(sp, miId)).toList();

            // Pedidos con al menos un subpedido que puedo tomar, agrupados
            // en el mismo orden que devuelve el backend (cliente/sucursal/eta).
            final orden = <int>[];
            final porPedido = <int, List<SubpedidoControl>>{};
            for (final sp in subpedidos) {
              if (!subpedidoDisponibleParaMi(sp, miId, esSupervisor: esSupervisor)) continue;
              porPedido.putIfAbsent(sp.idPedido, () {
                orden.add(sp.idPedido);
                return [];
              }).add(sp);
            }

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (enCurso.isNotEmpty) ...[
                  _AlertaEnCurso(
                    subpedidos: enCurso,
                    onTap: (sp) => context.push('/picking-control/subpedido/${sp.idPedidoSubpedido}'),
                  ),
                  const SizedBox(height: 22),
                ],
                Text(
                  esSupervisor ? 'PEDIDOS PARA CONTROLAR' : 'PEDIDOS ASIGNADOS A VOS',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
                ),
                const SizedBox(height: 10),
                if (orden.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 60),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.fact_check_outlined, size: 56, color: AppColors.faint),
                          const SizedBox(height: 14),
                          Text(
                            esSupervisor
                                ? 'No hay pedidos listos para controlar'
                                : 'No tenés controles asignados por ahora',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...orden.map((idPedido) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _PedidoTile(
                          subpedidos: porPedido[idPedido]!,
                          miId: miId,
                          onTap: () => context.push('/picking-control/pedido/$idPedido'),
                        ),
                      )),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Alerta naranja con los controles tomados por mí que todavía no confirmé.
class _AlertaEnCurso extends StatelessWidget {
  const _AlertaEnCurso({required this.subpedidos, required this.onTap});

  final List<SubpedidoControl> subpedidos;
  final void Function(SubpedidoControl) onTap;

  @override
  Widget build(BuildContext context) {
    final n = subpedidos.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.alertTx, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  n == 1 ? 'Tenés un control sin terminar' : 'Tenés $n controles sin terminar',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.alertTx),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Continuá donde lo dejaste.',
            style: TextStyle(fontSize: 12, color: AppColors.alertTx),
          ),
          const SizedBox(height: 10),
          ...subpedidos.map((sp) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onTap(sp),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sp.tituloDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.text),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (sp.codigoPedido != null) sp.codigoPedido!,
                                    modoControlLabel(sp.controlActivo?.modoControl),
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          TextButton(onPressed: () => onTap(sp), child: const Text('Continuar')),
                        ],
                      ),
                    ),
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

/// Tarjeta de un pedido con N subpedidos disponibles para controlar.
class _PedidoTile extends StatelessWidget {
  const _PedidoTile({required this.subpedidos, required this.miId, required this.onTap});

  final List<SubpedidoControl> subpedidos;
  final int? miId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sp = subpedidos.first;
    final titulo = [sp.clienteNombre, sp.sucursalNombre]
        .where((p) => p != null && p.trim().isNotEmpty)
        .join(' - ');
    final asignadosAMi = subpedidos.where((s) => s.asignacion?.idUsuarioAsignado == miId).length;
    final sinAsignar = subpedidos.where((s) => s.asignacion == null).length;
    final n = subpedidos.length;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.accentSoft),
                child: const Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.accentDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo.isEmpty ? (sp.codigoPedido ?? 'Pedido #${sp.idPedido}') : titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text),
                    ),
                    if (sp.codigoPedido != null) ...[
                      const SizedBox(height: 2),
                      Text(sp.codigoPedido!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                    if (asignadosAMi > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.person_pin_circle_outlined, size: 14, color: AppColors.okTx),
                          const SizedBox(width: 4),
                          Text(
                            asignadosAMi == 1 ? '1 asignado a vos' : '$asignadosAMi asignados a vos',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.okTx),
                          ),
                        ],
                      ),
                    ],
                    if (sinAsignar > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        sinAsignar == 1 ? '1 sin asignar' : '$sinAsignar sin asignar',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.waTx),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  '$n subpedido${n != 1 ? 's' : ''}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentDark),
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
