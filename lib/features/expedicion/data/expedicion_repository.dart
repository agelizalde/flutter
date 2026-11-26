import 'dart:typed_data';

import '../domain/expedicion_models.dart';
import 'expedicion_api.dart';

/// Repositorio de Expedición/Carga — passthrough fino sobre [ExpedicionApi],
/// mismo patrón que `PickingControlRepository`: sin try/catch ni cache
/// local, los errores se propagan como `DioException` y se capturan en la
/// pantalla con `describeError`.
class ExpedicionRepository {
  ExpedicionRepository(this._api);

  final ExpedicionApi _api;

  Future<List<SubpedidoEnCarga>> subpedidosEnCarga() => _api.subpedidosEnCarga();

  Future<CargaConfig> cargaConfig(int idPedidoSubpedido) => _api.cargaConfig(idPedidoSubpedido);

  Future<ExpedicionEntregaActual> entregaActual(int idPedidoSubpedido) => _api.entregaActual(idPedidoSubpedido);

  Future<List<ChoferAsignable>> choferes() => _api.choferes();

  Future<List<ChoferAsignable>> cargadores() => _api.cargadores();

  Future<DetalleCarga> actualizarCargadores(int idPedidoSubpedido, List<int> idsUsuarios) =>
      _api.actualizarCargadores(idPedidoSubpedido, idsUsuarios);

  Future<({List<ImpresoraRemision> impresoras, int? idDefault})> impresorasRemision() => _api.impresorasRemision();

  Future<Uint8List> remisionPdf(int idPedidoSubpedido) => _api.remisionPdf(idPedidoSubpedido);

  Future<String> imprimirRemision(int idPedidoSubpedido, {int? idImpresora}) =>
      _api.imprimirRemision(idPedidoSubpedido, idImpresora: idImpresora);

  Future<void> confirmarExpedicion(int idPedidoSubpedido, Map<String, dynamic> payload) =>
      _api.confirmarExpedicion(idPedidoSubpedido, payload);

  Future<DetalleCarga> detalle(int idPedidoSubpedido) => _api.detalle(idPedidoSubpedido);

  Future<DetalleCarga> escanearLinea(int idPedidoSubpedido, int idLinea) =>
      _api.escanearLinea(idPedidoSubpedido, idLinea);

  Future<DetalleCarga> cargarLineaSuelta(int idPedidoSubpedido, int idLinea, {double? cantidad}) =>
      _api.cargarLineaSuelta(idPedidoSubpedido, idLinea, cantidad: cantidad);

  Future<DetalleCarga> contarLinea(int idPedidoSubpedido, int idLinea, int delta) =>
      _api.contarLinea(idPedidoSubpedido, idLinea, delta);

  Future<void> completarCarga(int idPedidoSubpedido) => _api.completarCarga(idPedidoSubpedido);

  Future<List<DevolucionCarga>> devoluciones(int idPedidoSubpedido) => _api.devoluciones(idPedidoSubpedido);

  Future<void> confirmarDevolucion(int idPedidoSubpedido, int idDevolucion) =>
      _api.confirmarDevolucion(idPedidoSubpedido, idDevolucion);
}
