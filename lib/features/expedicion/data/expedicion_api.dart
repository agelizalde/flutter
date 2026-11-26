import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../domain/expedicion_models.dart';

/// Llamadas a `/pedidos/subpedidos/{en-carga,{id}/carga}*` (ver
/// `subpedido_expedicion_rout.py`). Cubre el checklist de carga del camión
/// que sigue a la asignación de vehículo/chofer (esa asignación se hace en
/// la web, `PreparaEntregaPanel.jsx` — acá solo se escanea/cuenta).
class ExpedicionApi {
  ExpedicionApi(this._dio);

  final Dio _dio;

  Future<List<SubpedidoEnCarga>> subpedidosEnCarga() async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/en-carga');
    return (res.data!['subpedidos'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(SubpedidoEnCarga.fromJson)
        .toList();
  }

  // ---- Configuración de carga (asignar móvil/lugar/choferes/modo) ----

  Future<CargaConfig> cargaConfig(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/$idPedidoSubpedido/carga/config');
    return CargaConfig.fromJson(res.data!);
  }

  Future<ExpedicionEntregaActual> entregaActual(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/$idPedidoSubpedido/expedicion');
    return ExpedicionEntregaActual.fromJson(res.data!);
  }

  Future<List<ChoferAsignable>> choferes() async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/panel/choferes');
    return (res.data!['choferes'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(ChoferAsignable.fromJson)
        .toList();
  }

  /// Usuarios con permiso `pedidos_subpedidos.cargar` — "Quiénes van a cargar".
  Future<List<ChoferAsignable>> cargadores() async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/panel/cargadores');
    return (res.data!['cargadores'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(ChoferAsignable.fromJson)
        .toList();
  }

  /// Cambia quiénes cargan (en cualquier momento mientras esté EN_CARGA).
  Future<DetalleCarga> actualizarCargadores(int idPedidoSubpedido, List<int> idsUsuarios) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/carga/cargadores',
      data: {'id_usuarios_cargadores': idsUsuarios},
    );
    return DetalleCarga.fromJson(res.data!);
  }

  // ---- Remisión (PDF armado en el servidor con el modelo del cliente) ----

  Future<({List<ImpresoraRemision> impresoras, int? idDefault})> impresorasRemision() async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/panel/impresoras-remision');
    return (
      impresoras: (res.data!['impresoras'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(ImpresoraRemision.fromJson)
          .toList(),
      idDefault: res.data!['id_impresora_default'] as int?,
    );
  }

  Future<Uint8List> remisionPdf(int idPedidoSubpedido) async {
    final res = await _dio.get<List<int>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/expedicion/remision/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(res.data!);
  }

  /// Devuelve el nombre de la impresora a la que se mandó.
  Future<String> imprimirRemision(int idPedidoSubpedido, {int? idImpresora}) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/expedicion/remision/imprimir',
      data: {'id_impresora': idImpresora},
    );
    return res.data!['impresora'] as String? ?? '';
  }

  /// `POST /expedicion/confirmar` — mismo payload que arma la web en
  /// `PreparaEntregaPanel.jsx::handleEntregar`. Con carga habilitada deja el
  /// subpedido EN_CARGA con el checklist armado.
  Future<void> confirmarExpedicion(int idPedidoSubpedido, Map<String, dynamic> payload) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/expedicion/confirmar',
      data: payload,
    );
  }

  Future<DetalleCarga> detalle(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/$idPedidoSubpedido/carga');
    return DetalleCarga.fromJson(res.data!);
  }

  Future<DetalleCarga> escanearLinea(int idPedidoSubpedido, int idLinea) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/carga/lineas/$idLinea/escanear',
    );
    return DetalleCarga.fromJson(res.data!);
  }

  /// Modo ESCANEO: carga a mano un producto sin cajón. `cantidad` null =
  /// todo lo que falta de la línea.
  Future<DetalleCarga> cargarLineaSuelta(int idPedidoSubpedido, int idLinea, {double? cantidad}) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/carga/lineas/$idLinea/cargar-suelta',
      data: {'cantidad': cantidad},
    );
    return DetalleCarga.fromJson(res.data!);
  }

  Future<DetalleCarga> contarLinea(int idPedidoSubpedido, int idLinea, int delta) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/carga/lineas/$idLinea/contar',
      data: {'delta': delta},
    );
    return DetalleCarga.fromJson(res.data!);
  }

  Future<void> completarCarga(int idPedidoSubpedido) async {
    await _dio.post<Map<String, dynamic>>('/pedidos/subpedidos/$idPedidoSubpedido/carga/completar');
  }

  /// Devoluciones PENDIENTE de esta carga — ver BD_CARGA_DEVOLUCION.txt.
  Future<List<DevolucionCarga>> devoluciones(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/carga/devoluciones',
    );
    return (res.data!['devoluciones'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(DevolucionCarga.fromJson)
        .toList();
  }

  Future<void> confirmarDevolucion(int idPedidoSubpedido, int idDevolucion) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/carga/devoluciones/$idDevolucion/confirmar',
      data: {},
    );
  }
}
