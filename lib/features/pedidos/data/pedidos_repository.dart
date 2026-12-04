import '../domain/pedido_models.dart';
import 'pedidos_api.dart';

class PedidosRepository {
  PedidosRepository(this._pedidosApi);

  final PedidosApi _pedidosApi;

  Future<PedidoDetalle> buscarPorCodigo(String codigo) =>
      _pedidosApi.buscarPorCodigo(codigo);

  Future<PedidoDetalle> obtener(int idPedido) => _pedidosApi.obtener(idPedido);

  Future<List<SubpedidoResumen>> subpedidosDe(int idPedido) =>
      _pedidosApi.subpedidosDe(idPedido);

  Future<List<SubpedidoSeguimiento>> seguimiento({String? q, String? estado}) =>
      _pedidosApi.seguimiento(q: q, estado: estado);

  Future<List<PedidoSinSubpedidos>> sinSubpedidos({String? q}) =>
      _pedidosApi.sinSubpedidos(q: q);

  Future<List<UnidadVenta>> unidadesVenta(int idProducto) =>
      _pedidosApi.unidadesVenta(idProducto);

  Future<({int? idItemNuevo, int tareas})> cambiarProductoItem({
    required SubpedidoItemResumen item,
    required int idProductoNuevo,
    required int idUnidadNueva,
  }) => _pedidosApi.cambiarProductoItem(
    item: item,
    idProductoNuevo: idProductoNuevo,
    idUnidadNueva: idUnidadNueva,
  );

  Future<int> cambiarCantidadItem({
    required SubpedidoItemResumen item,
    required double cantidad,
  }) => _pedidosApi.cambiarCantidadItem(item: item, cantidad: cantidad);

  Future<int> eliminarItem(SubpedidoItemResumen item) =>
      _pedidosApi.eliminarItem(item);

  Future<FaltanteItem> faltanteItem(
    int idPedidoSubpedido,
    int idPedidoSubpedidoItem,
  ) => _pedidosApi.faltanteItem(idPedidoSubpedido, idPedidoSubpedidoItem);

  Future<void> resolverFaltante(
    SubpedidoItemResumen item, {
    required String accion,
    int? idProducto,
    int? idUnidad,
    double? cantidad,
  }) => _pedidosApi.resolverFaltante(
    item,
    accion: accion,
    idProducto: idProducto,
    idUnidad: idUnidad,
    cantidad: cantidad,
  );

  Future<bool> compraExternaCantidad(
    SubpedidoItemResumen item,
    double cantidad,
  ) => _pedidosApi.compraExternaCantidad(item, cantidad);

  Future<bool> entregarSoloPickeado(SubpedidoItemResumen item) =>
      _pedidosApi.entregarSoloPickeado(item);

  Future<void> agregarItem({
    required int idPedidoSubpedido,
    required int idProducto,
    required int idUnidad,
    required double cantidad,
    String? observacion,
  }) => _pedidosApi.agregarItem(
    idPedidoSubpedido: idPedidoSubpedido,
    idProducto: idProducto,
    idUnidad: idUnidad,
    cantidad: cantidad,
    observacion: observacion,
  );

  Future<SubpedidoInfo> subpedidoInfo(int idPedidoSubpedido) =>
      _pedidosApi.subpedidoInfo(idPedidoSubpedido);

  Future<SubpedidoObservaciones> subpedidoObservaciones(
    int idPedidoSubpedido,
  ) => _pedidosApi.subpedidoObservaciones(idPedidoSubpedido);

  Future<SubpedidoObservaciones> crearObservacionSubpedido(
    int idPedidoSubpedido,
    String nota,
  ) => _pedidosApi.crearObservacionSubpedido(idPedidoSubpedido, nota);

  Future<List<PedidoNota>> notasPedido(int idPedido) =>
      _pedidosApi.notasPedido(idPedido);

  Future<void> crearNotaPedido(int idPedido, String texto) =>
      _pedidosApi.crearNotaPedido(idPedido, texto);

  Future<ObsGlobalesItem> obsGlobalesItem(int idPedidoSubpedidoItem) =>
      _pedidosApi.obsGlobalesItem(idPedidoSubpedidoItem);

  Future<void> crearObsGlobal({
    required int idPedidoSubpedidoItem,
    required String observacion,
    required bool todasSucursales,
  }) => _pedidosApi.crearObsGlobal(
    idPedidoSubpedidoItem: idPedidoSubpedidoItem,
    observacion: observacion,
    todasSucursales: todasSucursales,
  );

  Future<ItemSeguimiento> seguimientoItem(int idPedidoSubpedidoItem) =>
      _pedidosApi.seguimientoItem(idPedidoSubpedidoItem);

  Future<List<SubpedidoItemResumen>> itemsDe(int idPedidoSubpedido) =>
      _pedidosApi.itemsDe(idPedidoSubpedido);

  Future<PedidoDetalle> crear({
    required String codigoPedido,
    required int idCliente,
    int? idClienteSucursal,
    String? observaciones,
    int? idLugarEntrega,
    DateTime? eta,
    int? idVehiculoEntrega,
    bool requierePgn = false,
    bool requiereAduana = false,
  }) => _pedidosApi.crear(
    codigoPedido: codigoPedido,
    idCliente: idCliente,
    idClienteSucursal: idClienteSucursal,
    observaciones: observaciones,
    idLugarEntrega: idLugarEntrega,
    eta: eta,
    idVehiculoEntrega: idVehiculoEntrega,
    requierePgn: requierePgn,
    requiereAduana: requiereAduana,
  );

  Future<PedidoDetalle> crearSimplificado({
    required String codigoPedido,
    required int idCliente,
    required int idPedidoSubpedidoTipo,
    int? idClienteSucursal,
    String? observaciones,
    int? idLugarEntrega,
    DateTime? eta,
    int? idVehiculoEntrega,
    bool requierePgn = false,
    bool requiereAduana = false,
  }) => _pedidosApi.crearSimplificado(
    codigoPedido: codigoPedido,
    idCliente: idCliente,
    idPedidoSubpedidoTipo: idPedidoSubpedidoTipo,
    idClienteSucursal: idClienteSucursal,
    observaciones: observaciones,
    idLugarEntrega: idLugarEntrega,
    eta: eta,
    idVehiculoEntrega: idVehiculoEntrega,
    requierePgn: requierePgn,
    requiereAduana: requiereAduana,
  );

  Future<PedidoDetalle> entregarSimplificado(int idPedido) =>
      _pedidosApi.entregarSimplificado(idPedido);

  Future<List<SubpedidoTipoSimple>> tiposSubpedidoListar({String? q}) =>
      _pedidosApi.tiposSubpedidoListar(q: q);

  Future<void> crearSubpedidoEnBlanco({
    required int idPedido,
    required int idPedidoSubpedidoTipo,
  }) => _pedidosApi.crearSubpedidoEnBlanco(
    idPedido: idPedido,
    idPedidoSubpedidoTipo: idPedidoSubpedidoTipo,
  );

  Future<List<SubpedidoExcelAdjunto>> excelsPendientesDe(
    int idPedidoSubpedido,
  ) => _pedidosApi.excelsPendientesDe(idPedidoSubpedido);

  Future<List<EstandarSubpedidoOpcion>> subpedidosDeEstandar(
    int idPedidoEstandar,
  ) => _pedidosApi.subpedidosDeEstandar(idPedidoEstandar);

  Future<int> cargarEstandarEnSubpedido({
    required int idPedidoEstandar,
    required int idPedidoEstandarSubpedido,
    required int idPedidoSubpedido,
  }) => _pedidosApi.cargarEstandarEnSubpedido(
    idPedidoEstandar: idPedidoEstandar,
    idPedidoEstandarSubpedido: idPedidoEstandarSubpedido,
    idPedidoSubpedido: idPedidoSubpedido,
  );

  Future<void> eliminarExcelSubpedido(int idSubpedidoExcelApp) =>
      _pedidosApi.eliminarExcelSubpedido(idSubpedidoExcelApp);

  Future<void> subirExcelSubpedido({
    required int idPedidoSubpedido,
    required List<int> bytes,
    required String nombreArchivo,
    String? observacion,
  }) => _pedidosApi.subirExcelSubpedido(
    idPedidoSubpedido: idPedidoSubpedido,
    bytes: bytes,
    nombreArchivo: nombreArchivo,
    observacion: observacion,
  );

  Future<PedidosConfigCreacion> configCreacion() =>
      _pedidosApi.configCreacion();

  Future<List<ClienteSimple>> clientesListar({
    String? q,
    bool excluirOcasionales = false,
  }) =>
      _pedidosApi.clientesListar(q: q, excluirOcasionales: excluirOcasionales);

  Future<List<SucursalSimple>> sucursalesDeCliente(int idCliente) =>
      _pedidosApi.sucursalesDeCliente(idCliente);

  Future<List<LugarEntregaSimple>> lugaresEntregaListar({String? q}) =>
      _pedidosApi.lugaresEntregaListar(q: q);

  Future<List<VehiculoEntregaSimple>> vehiculosListar({String? q}) =>
      _pedidosApi.vehiculosListar(q: q);

  Future<List<PedidoEstandarResumen>> estandaresDeCliente(
    int idCliente, {
    String? q,
    int? idClienteSucursal,
    bool filtrarSucursal = false,
  }) => _pedidosApi.estandaresDeCliente(
    idCliente,
    q: q,
    idClienteSucursal: idClienteSucursal,
    filtrarSucursal: filtrarSucursal,
  );

  Future<EstandarAplicarResultado> aplicarEstandar({
    required int idPedidoEstandar,
    required int idPedido,
  }) => _pedidosApi.aplicarEstandar(
    idPedidoEstandar: idPedidoEstandar,
    idPedido: idPedido,
  );

  Future<PedidoDetalle> patch({
    required int idPedido,
    required int expectedVersion,
    required Map<String, dynamic> patch,
  }) => _pedidosApi.patch(
    idPedido: idPedido,
    expectedVersion: expectedVersion,
    patch: patch,
  );

  Future<PedidoAnularResultado> anular({
    required int idPedido,
    required int expectedVersion,
    String? observacion,
  }) => _pedidosApi.anular(
    idPedido: idPedido,
    expectedVersion: expectedVersion,
    observacion: observacion,
  );

  Future<SubpedidoAnularResultado> anularSubpedido({
    required int idPedidoSubpedido,
    required int expectedVersion,
    String? observacion,
  }) => _pedidosApi.anularSubpedido(
    idPedidoSubpedido: idPedidoSubpedido,
    expectedVersion: expectedVersion,
    observacion: observacion,
  );

  Future<SubpedidoConfirmarResultado> confirmarSubpedido({
    required int idPedidoSubpedido,
    required int expectedVersion,
  }) => _pedidosApi.confirmarSubpedido(
    idPedidoSubpedido: idPedidoSubpedido,
    expectedVersion: expectedVersion,
  );

  Future<void> aplicarDecisionEsperar({
    required int idPedidoSubpedido,
    required List<int> idsItems,
  }) => _pedidosApi.aplicarDecisionEsperar(
    idPedidoSubpedido: idPedidoSubpedido,
    idsItems: idsItems,
  );
}
