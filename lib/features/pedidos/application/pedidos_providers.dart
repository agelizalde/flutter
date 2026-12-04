import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/legacy.dart';

import '../../../core/providers.dart';
import '../../../core/utils/refresco_por_accion.dart';
import '../data/pedidos_api.dart';
import '../data/pedidos_repository.dart';
import '../domain/pedido_models.dart';

final pedidosApiProvider = Provider<PedidosApi>((ref) {
  return PedidosApi(ref.watch(dioClientProvider).dio);
});

final pedidosRepositoryProvider = Provider<PedidosRepository>((ref) {
  return PedidosRepository(ref.watch(pedidosApiProvider));
});

/// Detalle de un pedido por `id`, para `PedidoInfoScreen` — llega desde el
/// escaneo contextual (ver `escaner/`), mismo patrón que `ocInfoDetalleProvider`.
final pedidoInfoProvider = FutureProvider.family
    .autoDispose<PedidoDetalle, int>((ref, idPedido) {
      return ref.watch(pedidosRepositoryProvider).obtener(idPedido);
    });

final pedidoSubpedidosProvider = FutureProvider.family
    .autoDispose<List<SubpedidoResumen>, int>((ref, idPedido) {
      return ref.watch(pedidosRepositoryProvider).subpedidosDe(idPedido);
    });

/// Estándares activos del cliente de un pedido — decide si "Nuevo estándar"
/// aparece en el menú de ajustes de `PedidoInfoScreen` (ver
/// `NuevoSubpedidoSheet`, mismo listado que usa su picker).
/// Solo los del cliente + los de la sucursal del pedido.
final pedidoEstandaresActivosProvider = FutureProvider.family
    .autoDispose<
      List<PedidoEstandarResumen>,
      ({int idCliente, int? idSucursal})
    >((ref, k) {
      return ref
          .watch(pedidosRepositoryProvider)
          .estandaresDeCliente(
            k.idCliente,
            idClienteSucursal: k.idSucursal,
            filtrarSucursal: true,
          );
    });

/// Ítems de un subpedido, para `SubpedidoItemsScreen` (llega al tocar un
/// subpedido en `PedidoInfoScreen`).
final subpedidoItemsProvider = FutureProvider.family
    .autoDispose<List<SubpedidoItemResumen>, int>((ref, idPedidoSubpedido) {
      return ref.watch(pedidosRepositoryProvider).itemsDe(idPedidoSubpedido);
    });

/// Faltante de stock de un ítem (Detalle del ítem). Clave: (subpedido, ítem).
final itemFaltanteProvider = FutureProvider.family
    .autoDispose<FaltanteItem, (int, int)>((ref, ids) {
      return ref.watch(pedidosRepositoryProvider).faltanteItem(ids.$1, ids.$2);
    });

/// Quién y cuándo hizo cada paso del subpedido (⋮ → Información).
final subpedidoInfoProvider = FutureProvider.family
    .autoDispose<SubpedidoInfo, int>((ref, idPedidoSubpedido) {
      return ref
          .watch(pedidosRepositoryProvider)
          .subpedidoInfo(idPedidoSubpedido);
    });

/// Historial de notas del pedido (Pedido info → ⚙ → Notas).
final pedidoNotasProvider = FutureProvider.family
    .autoDispose<List<PedidoNota>, int>((ref, idPedido) {
      return ref.watch(pedidosRepositoryProvider).notasPedido(idPedido);
    });

/// Observaciones del subpedido (⋮ → Observaciones, y el puntito rojo).
final subpedidoObservacionesProvider = FutureProvider.family
    .autoDispose<SubpedidoObservaciones, int>((ref, idPedidoSubpedido) {
      return ref
          .watch(pedidosRepositoryProvider)
          .subpedidoObservaciones(idPedidoSubpedido);
    });

/// Observaciones globales del cliente/sucursal para el producto de un ítem
/// (alerta en `SubpedidoItemDetalleScreen`).
final itemObsGlobalesProvider = FutureProvider.family
    .autoDispose<ObsGlobalesItem, int>((ref, idPedidoSubpedidoItem) {
      return ref
          .watch(pedidosRepositoryProvider)
          .obsGlobalesItem(idPedidoSubpedidoItem);
    });

/// Seguimiento físico de un ítem (reservado/pickeado/controlado/cargado/
/// entregado) para `SubpedidoItemDetalleScreen`.
final itemSeguimientoProvider = FutureProvider.family
    .autoDispose<ItemSeguimiento, int>((ref, idPedidoSubpedidoItem) {
      return ref
          .watch(pedidosRepositoryProvider)
          .seguimientoItem(idPedidoSubpedidoItem);
    });

/// Excels adjuntados desde la app a un subpedido, pendientes de cargar en la
/// web — `SubpedidoItemsScreen` los muestra para confirmar que se subieron.
final subpedidoExcelsPendientesProvider = FutureProvider.family
    .autoDispose<List<SubpedidoExcelAdjunto>, int>((ref, idPedidoSubpedido) {
      return ref
          .watch(pedidosRepositoryProvider)
          .excelsPendientesDe(idPedidoSubpedido);
    });

final pedidosBusquedaProvider = StateProvider<String>((ref) => '');

/// Módulo "Pedidos" (`PedidosHomeScreen`): el backend ya devuelve solo los
/// subpedidos visibles para el permiso del usuario (ver
/// `ver_subpedidos_seguimiento_deposito` en `pedidos_rout.py`). Se trae el
/// conjunto completo (sin filtrar por estado) porque la lista agrupa por
/// pedido y necesita ver todos sus subpedidos para calcular el estado
/// agregado (el más atrasado manda, ver `_estadoAgregado` en la pantalla).
final pedidosSeguimientoProvider = FutureProvider.family
    .autoDispose<List<SubpedidoSeguimiento>, String>((ref, query) {
      refrescarEnAcciones(ref);
      return ref
          .watch(pedidosRepositoryProvider)
          .seguimiento(q: query.isEmpty ? null : query);
    });

/// Complemento de `pedidosSeguimientoProvider`: pedidos `ACTIVO` que
/// todavía no tienen ningún subpedido (ver `PedidoSinSubpedidos`) — sin
/// esto quedan invisibles en `PedidosHomeScreen`, porque el listado de
/// arriba parte de la tabla de subpedidos y no tiene fila que traer para
/// ellos.
final pedidosSinSubpedidosProvider = FutureProvider.family
    .autoDispose<List<PedidoSinSubpedidos>, String>((ref, query) {
      refrescarEnAcciones(ref);
      return ref
          .watch(pedidosRepositoryProvider)
          .sinSubpedidos(q: query.isEmpty ? null : query);
    });

/// Config de creación de pedidos del almacén base (ver
/// `PedidosConfigCreacion`). Si falla (sin permiso `pedidos_config.ver`,
/// migración sin correr) cae a los defaults: estándar sí, en blanco no —
/// el comportamiento de siempre.
final pedidosConfigCreacionProvider =
    FutureProvider.autoDispose<PedidosConfigCreacion>((ref) async {
      try {
        return await ref.watch(pedidosRepositoryProvider).configCreacion();
      } catch (_) {
        return const PedidosConfigCreacion();
      }
    });
