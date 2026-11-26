import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/application/auth_controller.dart';
import '../application/expedicion_providers.dart';
import 'widgets/subpedido_expedicion_tile.dart';

/// Entrada al módulo de carga de camión (`/expedicion`) — separado del
/// módulo de Entrega (`/entrega`): cualquier usuario con permiso de expedir
/// puede cargar cualquier camión, sin importar quién esté asignado como
/// responsable/chofer de la entrega (eso solo restringe quién puede
/// confirmar la entrega al cliente después, ver `EntregaHomeScreen`).
class ExpedicionHomeScreen extends ConsumerWidget {
  const ExpedicionHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).value;
    // Cargadores (permiso `cargar`, ven solo lo que les asignaron) o
    // supervisión (`expedir`, ven todo).
    if (usuario != null &&
        !usuario.tienePermiso('pedidos_subpedidos.expedir') &&
        !usuario.tienePermiso('pedidos_subpedidos.cargar')) {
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
              'No tenés permiso para ver el módulo de expedición.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ),
      );
    }

    final async = ref.watch(subpedidosEnCargaProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Volver al menú principal',
          onPressed: () => context.go('/'),
        ),
        title: const Text('Carga de camión'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(subpedidosEnCargaProvider),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              const SizedBox(height: 60),
              Center(child: Text(describeError(e), style: const TextStyle(color: AppColors.erTx))),
            ],
          ),
          data: (subpedidos) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'CAMIONES PENDIENTES DE CARGA',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
                ),
                const SizedBox(height: 10),
                if (subpedidos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.local_shipping_outlined, size: 56, color: AppColors.faint),
                          SizedBox(height: 14),
                          Text(
                            'No hay camiones esperando carga por ahora',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...subpedidos.map((sp) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SubpedidoExpedicionTile(
                          subpedido: sp,
                          onTap: () => context.push('/expedicion/subpedido/${sp.idPedidoSubpedido}'),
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
