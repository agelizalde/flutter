import 'package:dio/dio.dart';

import '../domain/stock_models.dart';

/// Llamadas a `/stock/*` (ver CONTEXTO.md raíz §3.8 y `stock_rout.py`).
class StockApi {
  StockApi(this._dio);

  final Dio _dio;

  Future<List<ProductoConStock>> porProducto({
    String? q,
    int limit = 30,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/stock/por-producto',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'solo_con_stock': true,
        'limit': limit,
      },
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(ProductoConStock.fromJson).toList();
  }

  Future<StockResumen> resumenProducto(int idProducto) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/stock/por-producto/$idProducto/resumen',
    );
    final data = res.data!['data'] as Map<String, dynamic>;
    return StockResumen.fromJson(data);
  }

  Future<List<ExistenciaStock>> existencias({
    int? idProducto,
    int? idUbicacion,
    int? idAlmacen,
    String? q,
    int limit = 100,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/stock/existencias',
      queryParameters: {
        'id_producto': ?idProducto,
        'id_ubicacion': ?idUbicacion,
        'id_almacen': ?idAlmacen,
        if (q != null && q.isNotEmpty) 'q': q,
        'limit': limit,
      },
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(ExistenciaStock.fromJson).toList();
  }

  Future<List<UbicacionStock>> porUbicacion({String? q, int limit = 30}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/stock/por-ubicacion',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q, 'limit': limit},
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(UbicacionStock.fromJson).toList();
  }

  /// Ubicación de armado: qué subpedidos la ocupan. `esArmado = false` si la
  /// ubicación no es de tipo ARMADO.
  Future<ArmadoOcupacion> armadoOcupacion(int idUbicacion) async {
    final res = await _dio.get<Map<String, dynamic>>('/stock/ubicaciones/$idUbicacion/armado');
    return ArmadoOcupacion.fromJson(res.data!);
  }

  /// Contenedores y productos sueltos de un subpedido en el armado.
  Future<ArmadoContenido> armadoContenido(int idUbicacion, int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/stock/ubicaciones/$idUbicacion/armado/subpedidos/$idPedidoSubpedido',
    );
    return ArmadoContenido.fromJson(res.data!);
  }
}
