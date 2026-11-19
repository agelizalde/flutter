import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/legacy.dart';

import '../../../core/network/notificaciones_ws_provider.dart';
import '../../../core/providers.dart';
import '../../../core/utils/refresco_por_accion.dart';
import '../../recepcion/application/recepcion_providers.dart' show ubicacionesApiProvider;
import '../../recepcion/domain/recepcion_models.dart' show UbicacionSimple;
import '../data/productos_api.dart';
import '../data/proveedores_api.dart';
import '../data/stock_api.dart';
import '../data/stock_repository.dart';
import '../domain/stock_models.dart';

/// `true` si el evento del WS es un `STOCK_CAMBIO` (broadcast, sin
/// destinatario puntual — ver `stock_broadcast.py`). A diferencia de
/// firmas/recepciones/picking, acá no hay `id_usuario_destino`: cualquiera
/// que esté mirando ese producto/ubicación se tiene que enterar.
bool _esEventoStockCambio(Map<String, dynamic> evento) => evento['tipo_entidad'] == 'STOCK';

final stockApiProvider = Provider<StockApi>((ref) {
  return StockApi(ref.watch(dioClientProvider).dio);
});

final productosApiProvider = Provider<ProductosApi>((ref) {
  return ProductosApi(ref.watch(dioClientProvider).dio);
});

final proveedoresApiProvider = Provider<ProveedoresApi>((ref) {
  return ProveedoresApi(ref.watch(dioClientProvider).dio);
});

final stockRepositoryProvider = Provider<StockRepository>((ref) {
  return StockRepository(
    ref.watch(stockApiProvider),
    ref.watch(productosApiProvider),
    ref.watch(proveedoresApiProvider),
    ref.watch(ubicacionesApiProvider),
  );
});

enum StockSearchMode { nombre, ubicacion, proveedor }

final stockSearchModeProvider = StateProvider<StockSearchMode>(
  (ref) => StockSearchMode.nombre,
);

/// Texto de búsqueda ya debounceado (lo actualiza la UI con un Timer, ver
/// `StockSearchScreen`) — evita pegarle al backend en cada tecla.
final stockSearchQueryProvider = StateProvider<String>((ref) => '');

/// Resultados de búsqueda por nombre. Cualquier `STOCK_CAMBIO` invalida la
/// lista entera en vez de filtrar por producto — a diferencia de las
/// pantallas paramétricas (detalle, existencias de una ubicación), acá no
/// se sabe de antemano qué productos van a aparecer en el resultado, así
/// que no hay forma de filtrar sin sobre-invalidar igual.
final productoResultsProvider =
    FutureProvider.autoDispose<List<ProductoConStock>>((ref) {
      refrescarEnAcciones(ref);

      ref.listen(notificacionesWsProvider, (previous, next) {
        final evento = next.value;
        if (evento != null && _esEventoStockCambio(evento)) ref.invalidateSelf();
      });

      final q = ref.watch(stockSearchQueryProvider).trim();
      if (q.isEmpty) return Future.value(const []);
      return ref.watch(stockRepositoryProvider).buscarPorNombre(q);
    });

final ubicacionResultsProvider =
    FutureProvider.autoDispose<List<UbicacionStock>>((ref) {
      refrescarEnAcciones(ref);

      ref.listen(notificacionesWsProvider, (previous, next) {
        final evento = next.value;
        if (evento != null && _esEventoStockCambio(evento)) ref.invalidateSelf();
      });

      final q = ref.watch(stockSearchQueryProvider).trim();
      if (q.isEmpty) return Future.value(const []);
      return ref.watch(stockRepositoryProvider).buscarUbicaciones(q);
    });

final proveedorResultsProvider =
    FutureProvider.autoDispose<List<ProveedorSimple>>((ref) {
      refrescarEnAcciones(ref);
      final q = ref.watch(stockSearchQueryProvider).trim();
      if (q.isEmpty) return Future.value(const []);
      return ref.watch(stockRepositoryProvider).buscarProveedores(q);
    });

final existenciasPorUbicacionProvider = FutureProvider.family
    .autoDispose<List<ExistenciaStock>, int>((ref, idUbicacion) {
      refrescarEnAcciones(ref);

      ref.listen(notificacionesWsProvider, (previous, next) {
        final evento = next.value;
        if (evento != null && _esEventoStockCambio(evento) && evento['id_ubicacion'] == idUbicacion) {
          ref.invalidateSelf();
        }
      });

      return ref
          .watch(stockRepositoryProvider)
          .existenciasDeUbicacion(idUbicacion);
    });

final productosPorProveedorProvider = FutureProvider.family
    .autoDispose<List<ProductoSimple>, int>((ref, idProveedor) {
      refrescarEnAcciones(ref);
      return ref
          .watch(stockRepositoryProvider)
          .productosDeProveedor(idProveedor);
    });

final productoDetalleProvider = FutureProvider.family
    .autoDispose<ProductoStockDetalle, int>((ref, idProducto) {
      refrescarEnAcciones(ref);

      ref.listen(notificacionesWsProvider, (previous, next) {
        final evento = next.value;
        if (evento != null && _esEventoStockCambio(evento) && evento['id_producto'] == idProducto) {
          ref.invalidateSelf();
        }
      });

      return ref.watch(stockRepositoryProvider).detalleCompleto(idProducto);
    });

/// Últimas 3 compras (OC APROBADA/CERRADA) del producto — sheet "$" del
/// detalle. Solo se pide al abrir el sheet, no al cargar la ficha.
final ultimasComprasProvider = FutureProvider.family
    .autoDispose<List<CompraProducto>, int>((ref, idProducto) {
      return ref.watch(stockRepositoryProvider).ultimasCompras(idProducto);
    });

/// Ubicaciones dentro de una zona — paso "escanear zona" del buscador (ver
/// `ZonaUbicacionesScreen`). Catálogo completo (`UbicacionesApi.deZona`),
/// no la vista atada a stock.
final ubicacionesDeZonaProvider = FutureProvider.family
    .autoDispose<List<UbicacionSimple>, int>((ref, idZona) {
      refrescarEnAcciones(ref);
      return ref.watch(ubicacionesApiProvider).deZona(idZona);
    });

/// Ubicación de armado: subpedidos que la ocupan (Stock · Productos en ubicación).
final armadoOcupacionProvider = FutureProvider.family.autoDispose<ArmadoOcupacion, int>((ref, idUbicacion) {
  refrescarEnAcciones(ref);
  return ref.watch(stockApiProvider).armadoOcupacion(idUbicacion);
});

/// Contenido de un subpedido en el armado. Clave: (ubicación, subpedido).
final armadoContenidoProvider = FutureProvider.family.autoDispose<ArmadoContenido, (int, int)>((ref, ids) {
  refrescarEnAcciones(ref);
  return ref.watch(stockApiProvider).armadoContenido(ids.$1, ids.$2);
});
