import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../domain/gerencia_administracion_models.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_compras_models.dart';
import '../domain/gerencia_deposito_models.dart';
import '../domain/gerencia_listas_models.dart';
import '../domain/gerencia_models.dart';
import '../domain/gerencia_personal_models.dart';

/// Llamadas a `/gerencia/app/*` (solo lectura, permiso `gerencia_app.ver`) —
/// ver `endpoints/modules/gerencia/app/gerencia_app_rout.py`.
class GerenciaApi {
  GerenciaApi(this._dio);

  final Dio _dio;

  static String _fecha(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<GerenciaHub> hub() async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/hub');
    return GerenciaHub.fromJson(res.data!);
  }

  Future<AreaDetalle> area(GerenciaArea area) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/areas/${area.clave}');
    return AreaDetalle.fromJson(res.data!);
  }

  Future<GerenciaResumen> resumen() async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/resumen');
    return GerenciaResumen.fromJson(res.data!);
  }

  Future<PresupuestosPagina> presupuestos({
    String? q,
    String? estado,
    int? idCliente,
    DateTime? desde,
    DateTime? hasta,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/presupuestos',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'estado': ?estado,
        'id_cliente': ?idCliente,
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    return PresupuestosPagina.fromJson(res.data!);
  }

  Future<PresupuestoDetalle> presupuesto(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/presupuestos/$id');
    return PresupuestoDetalle.fromJson(res.data!);
  }

  Future<List<PedidoResumen>> pedidos({
    String? q,
    String? estadoSubpedido,
    DateTime? desde,
    DateTime? hasta,
    int? idCliente,
    int? idSucursal,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/pedidos',
      queryParameters: {
        'id_cliente': ?idCliente,
        'id_sucursal': ?idSucursal,
        if (q != null && q.isNotEmpty) 'q': q,
        'estado_subpedido': ?estadoSubpedido,
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(PedidoResumen.fromJson).toList();
  }

  Future<PedidoDetalle> pedido(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/pedidos/$id');
    return PedidoDetalle.fromJson(res.data!);
  }

  Future<List<ProductoGerencia>> productos(String q) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/productos', queryParameters: {'q': q});
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(ProductoGerencia.fromJson).toList();
  }

  Future<ProductoCabecera> producto(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/productos/$id');
    return ProductoCabecera.fromJson(res.data!);
  }

  Future<ProductoCompras> compras(int id, {DateTime? desde}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/productos/$id/compras',
      queryParameters: {if (desde != null) 'fecha_desde': _fecha(desde)},
    );
    return ProductoCompras.fromJson(res.data!);
  }

  Future<ProductoStock> stock(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/productos/$id/stock');
    return ProductoStock.fromJson(res.data!);
  }

  Future<MovimientosPagina> movimientos(int id, {String? tipo, int limit = 50, int offset = 0}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/productos/$id/movimientos',
      queryParameters: {'tipo': ?tipo, 'limit': limit, 'offset': offset},
    );
    return MovimientosPagina.fromJson(res.data!);
  }

  Future<ListasPrecioPagina> listasPrecio({
    String? q,
    String? vigencia,
    int? idCliente,
    DateTime? desde,
    DateTime? hasta,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/listas-precio',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'vigencia': ?vigencia,
        'id_cliente': ?idCliente,
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
      },
    );
    return ListasPrecioPagina.fromJson(res.data!);
  }

  Future<ListaPrecioDetalle> listaPrecio(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/listas-precio/$id');
    return ListaPrecioDetalle.fromJson(res.data!);
  }

  Future<List<ClienteFiltro>> clientes({String? q}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/clientes',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q},
    );
    return (res.data!['items'] as List).cast<Map<String, dynamic>>().map(ClienteFiltro.fromJson).toList();
  }

  Future<List<SucursalFiltro>> sucursales(int idCliente) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/clientes/$idCliente/sucursales');
    return (res.data!['items'] as List).cast<Map<String, dynamic>>().map(SucursalFiltro.fromJson).toList();
  }

  // ───────── Compras ─────────

  Future<OcPagina> ordenesCompra({
    String? q,
    String? estado,
    int? idProveedor,
    DateTime? desde,
    DateTime? hasta,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/ordenes-compra',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'estado': ?estado,
        'id_proveedor': ?idProveedor,
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    return OcPagina.fromJson(res.data!);
  }

  Future<OcDetalle> ordenCompra(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/ordenes-compra/$id');
    return OcDetalle.fromJson(res.data!);
  }

  Future<List<ProveedorResumen>> proveedores({String? q, bool conCompras = false, int limit = 40, int offset = 0}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/proveedores',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        if (conCompras) 'con_compras': true,
        'limit': limit,
        'offset': offset,
      },
    );
    return (res.data!['items'] as List).cast<Map<String, dynamic>>().map(ProveedorResumen.fromJson).toList();
  }

  Future<ProveedorDetalle> proveedor(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/proveedores/$id');
    return ProveedorDetalle.fromJson(res.data!);
  }

  Future<OcProceso> ordenCompraProceso(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/ordenes-compra/$id/proceso');
    return OcProceso.fromJson(res.data!);
  }

  /// Archivo adjunto de una factura de la OC: (bytes, mime).
  Future<(Uint8List, String)> facturaArchivo(int idOc, int idFactura) async {
    final res = await _dio.get<List<int>>(
      '/gerencia/app/ordenes-compra/$idOc/facturas/$idFactura/archivo',
      options: Options(responseType: ResponseType.bytes),
    );
    final mime = res.headers.value('content-type')?.split(';').first.trim() ?? 'application/octet-stream';
    return (Uint8List.fromList(res.data ?? const []), mime);
  }

  Future<List<ProveedorProducto>> proveedorProductos(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/proveedores/$id/productos');
    return (res.data!['items'] as List).cast<Map<String, dynamic>>().map(ProveedorProducto.fromJson).toList();
  }

  // ───────── Personal ─────────

  Future<TrabajadoresPagina> trabajadores({String? q, int? idDepartamento, int? idCargo, String? estado}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/personal/trabajadores',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'id_departamento': ?idDepartamento,
        'id_cargo': ?idCargo,
        'estado': ?estado,
      },
    );
    return TrabajadoresPagina.fromJson(res.data!);
  }

  Future<TrabajadorDetalle> trabajador(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/personal/trabajadores/$id');
    return TrabajadorDetalle.fromJson(res.data!);
  }

  // ───────── Depósito ─────────

  Future<RecepcionesPagina> recepciones({
    String? q,
    String? estado,
    DateTime? desde,
    DateTime? hasta,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/deposito/recepciones',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'estado': ?estado,
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    return RecepcionesPagina.fromJson(res.data!);
  }

  Future<RecepcionDetalle> recepcion(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/deposito/recepciones/$id');
    return RecepcionDetalle.fromJson(res.data!);
  }

  Future<MermasPagina> mermas({DateTime? desde, DateTime? hasta, String? causal, String? q}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/deposito/mermas',
      queryParameters: {
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
        'causal': ?causal,
        if (q != null && q.isNotEmpty) 'q': q,
      },
    );
    return MermasPagina.fromJson(res.data!);
  }

  Future<List<ZonaGerencia>> zonas() async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/deposito/zonas');
    return (res.data!['items'] as List).cast<Map<String, dynamic>>().map(ZonaGerencia.fromJson).toList();
  }

  Future<ZonaDetalle> zona(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/deposito/zonas/$id');
    return ZonaDetalle.fromJson(res.data!);
  }

  Future<UbicacionDetalle> ubicacion(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/deposito/ubicaciones/$id');
    return UbicacionDetalle.fromJson(res.data!);
  }

  // ───────── Administración ─────────

  Map<String, dynamic> _rango(DateTime? desde, DateTime? hasta) => {
        if (desde != null) 'fecha_desde': _fecha(desde),
        if (hasta != null) 'fecha_hasta': _fecha(hasta),
      };

  Future<DocsCompraPagina> admCompras({
    String? q,
    String? tipo,
    String? estado,
    DateTime? desde,
    DateTime? hasta,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/administracion/compras',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'tipo': ?tipo,
        'estado': ?estado,
        ..._rango(desde, hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    return DocsCompraPagina.fromJson(res.data!);
  }

  Future<DocCompraDetalle> admCompra(String tipo, int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/administracion/compras/$tipo/$id');
    return DocCompraDetalle.fromJson(res.data!);
  }

  /// Archivo adjunto de un documento de compra: (bytes, mime).
  Future<(Uint8List, String)> admCompraArchivo(String tipo, int id) async {
    final res = await _dio.get<List<int>>(
      '/gerencia/app/administracion/compras/$tipo/$id/archivo',
      options: Options(responseType: ResponseType.bytes),
    );
    final mime = res.headers.value('content-type')?.split(';').first.trim() ?? 'application/octet-stream';
    return (Uint8List.fromList(res.data ?? const []), mime);
  }

  Future<List<DocVentaGerencia>> admFacturacion({
    String? q,
    String? tipo,
    String? cobro,
    DateTime? desde,
    DateTime? hasta,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/administracion/facturacion',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'tipo': ?tipo,
        'cobro': ?cobro,
        ..._rango(desde, hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    return (res.data!['items'] as List).cast<Map<String, dynamic>>().map(DocVentaGerencia.fromJson).toList();
  }

  Future<DocVentaDetalle> admFactura(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/administracion/facturacion/$id');
    return DocVentaDetalle.fromJson(res.data!);
  }

  Future<PagosPagina> admPagos({String? q, String? estado, DateTime? desde, DateTime? hasta, int limit = 30, int offset = 0}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/administracion/pagos',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'estado': ?estado,
        ..._rango(desde, hasta),
        'limit': limit,
        'offset': offset,
      },
    );
    return PagosPagina.fromJson(res.data!);
  }

  Future<PagoDetalle> admPago(int id) async {
    final res = await _dio.get<Map<String, dynamic>>('/gerencia/app/administracion/pagos/$id');
    return PagoDetalle.fromJson(res.data!);
  }

  Future<CobrosPagina> admCobros({String? q, DateTime? desde, DateTime? hasta}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/gerencia/app/administracion/cobros',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q, ..._rango(desde, hasta)},
    );
    return CobrosPagina.fromJson(res.data!);
  }
}
