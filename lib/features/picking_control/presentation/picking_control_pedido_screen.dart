import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/application/auth_controller.dart';
import '../application/picking_control_providers.dart';
import '../domain/picking_control_models.dart';
import 'picking_control_home_screen.dart'
    show modoControlLabel, permisoSupervisorControl, subpedidoDisponibleParaMi, subpedidoEnCursoMio;

/// Paso 2 del flujo de control (`/picking-control/pedido/:id`): subpedidos
/// aptos para control de un pedido. Sale de la misma lista que el inicio
/// (`subpedidosControlProvider`), filtrada por `id_pedido` — no hay un
/// endpoint "por pedido" en el backend.
class PickingControlPedidoScreen extends ConsumerWidget {
  const PickingControlPedidoScreen({super.key, required this.idPedido});

  final int idPedido;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(subpedidosControlProvider);
    final usuario = ref.watch(authControllerProvider).value;
    final miId = usuario?.idUsuario;
    final esSupervisor = usuario?.tienePermiso(permisoSupervisorControl) ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Elegí un subpedido')),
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
          data: (todos) {
            // El controlador puro solo ve lo suyo (asignado o en curso); el
            // supervisor ve todo el pedido (lo de otros, atenuado).
            final subpedidos = todos
                .where((sp) => sp.idPedido == idPedido)
                .where((sp) =>
                    esSupervisor ||
                    subpedidoEnCursoMio(sp, miId) ||
                    subpedidoDisponibleParaMi(sp, miId, esSupervisor: false))
                .toList();
            if (subpedidos.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 80),
                  Center(
                    child: Text(
                      'Este pedido ya no tiene subpedidos para controlar',
                      style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              );
            }
            final sp0 = subpedidos.first;
            final titulo = [sp0.clienteNombre, sp0.sucursalNombre]
                .where((p) => p != null && p.trim().isNotEmpty)
                .join(' - ');

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  titulo.isEmpty ? 'Pedido #$idPedido' : titulo,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.text),
                ),
                if (sp0.codigoPedido != null) ...[
                  const SizedBox(height: 4),
                  Text(sp0.codigoPedido!, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ],
                const SizedBox(height: 18),
                const Text(
                  'SUBPEDIDOS',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
                ),
                const SizedBox(height: 10),
                ...subpedidos.map((sp) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SubpedidoTile(subpedido: sp, miId: miId, esSupervisor: esSupervisor),
                    )),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SubpedidoTile extends StatelessWidget {
  const _SubpedidoTile({required this.subpedido, required this.miId, required this.esSupervisor});

  final SubpedidoControl subpedido;
  final int? miId;
  final bool esSupervisor;

  @override
  Widget build(BuildContext context) {
    final sp = subpedido;
    final mio = subpedidoEnCursoMio(sp, miId);
    final disponible = subpedidoDisponibleParaMi(sp, miId, esSupervisor: esSupervisor);
    final habilitado = mio || disponible;

    final String estadoTexto;
    final Color estadoColor;
    final IconData estadoIcono;
    if (mio) {
      estadoTexto = 'En control por vos · ${modoControlLabel(sp.controlActivo?.modoControl)}';
      estadoColor = AppColors.alertTx;
      estadoIcono = Icons.play_circle_outline;
    } else if (sp.controlActivo != null) {
      estadoTexto = 'En control por ${sp.controlActivo!.controladorNombre ?? 'otro usuario'}';
      estadoColor = AppColors.muted;
      estadoIcono = Icons.lock_outline;
    } else if (sp.asignacion != null && sp.asignacion!.idUsuarioAsignado == miId) {
      estadoTexto = 'Asignado a vos · ${modoControlLabel(sp.asignacion!.modoControl)}';
      estadoColor = AppColors.okTx;
      estadoIcono = Icons.person_pin_circle_outlined;
    } else if (sp.asignacion != null) {
      estadoTexto = 'Asignado a ${sp.asignacion!.nombreAsignado ?? 'otro usuario'}';
      estadoColor = esSupervisor ? AppColors.sub : AppColors.muted;
      estadoIcono = esSupervisor ? Icons.person_outline : Icons.lock_outline;
    } else {
      estadoTexto = 'Sin asignar';
      estadoColor = AppColors.waTx;
      estadoIcono = Icons.person_add_alt_outlined;
    }

    return Opacity(
      opacity: habilitado ? 1 : 0.55,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: habilitado ? () => context.push('/picking-control/subpedido/${sp.idPedidoSubpedido}') : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sp.tipoSubpedido?.trim().isNotEmpty == true ? sp.tipoSubpedido! : 'Subpedido #${sp.idPedidoSubpedido}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(estadoIcono, size: 14, color: estadoColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              estadoTexto,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: estadoColor),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '${sp.totalItems} ítem${sp.totalItems != 1 ? 's' : ''}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentDark),
                  ),
                ),
                if (habilitado) const Icon(Icons.chevron_right, color: AppColors.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
