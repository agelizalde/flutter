import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/gerencia_api.dart';
import '../domain/gerencia_administracion_models.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_compras_models.dart';
import '../domain/gerencia_deposito_models.dart';
import '../domain/gerencia_listas_models.dart';
import '../domain/gerencia_models.dart';
import '../domain/gerencia_personal_models.dart';

final gerenciaApiProvider = Provider<GerenciaApi>((ref) {
  return GerenciaApi(ref.watch(dioClientProvider).dio);
});

final gerenciaHubProvider = FutureProvider.autoDispose<GerenciaHub>((ref) {
  return ref.watch(gerenciaApiProvider).hub();
});

final gerenciaAreaProvider = FutureProvider.autoDispose.family<AreaDetalle, GerenciaArea>((ref, area) {
  return ref.watch(gerenciaApiProvider).area(area);
});

final gerenciaResumenProvider = FutureProvider.autoDispose<GerenciaResumen>((ref) {
  return ref.watch(gerenciaApiProvider).resumen();
});

final gerenciaPresupuestoProvider = FutureProvider.autoDispose.family<PresupuestoDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).presupuesto(id);
});

final gerenciaPedidoProvider = FutureProvider.autoDispose.family<PedidoDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).pedido(id);
});

final gerenciaProductoProvider = FutureProvider.autoDispose.family<ProductoCabecera, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).producto(id);
});

final gerenciaProductoStockProvider = FutureProvider.autoDispose.family<ProductoStock, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).stock(id);
});

/// Compras de un producto en un período: `(idProducto, meses)`; meses = 0 es
/// "todo el historial".
final gerenciaProductoComprasProvider =
    FutureProvider.autoDispose.family<ProductoCompras, (int, int)>((ref, args) {
  final (id, meses) = args;
  final hoy = DateTime.now();
  final desde = meses == 0 ? null : DateTime(hoy.year, hoy.month - meses, hoy.day);
  return ref.watch(gerenciaApiProvider).compras(id, desde: desde);
});

final gerenciaListaPrecioProvider = FutureProvider.autoDispose.family<ListaPrecioDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).listaPrecio(id);
});

final gerenciaOrdenCompraProvider = FutureProvider.autoDispose.family<OcDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).ordenCompra(id);
});

final gerenciaProveedorProvider = FutureProvider.autoDispose.family<ProveedorDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).proveedor(id);
});

final gerenciaOcProcesoProvider = FutureProvider.autoDispose.family<OcProceso, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).ordenCompraProceso(id);
});

final gerenciaProveedorProductosProvider = FutureProvider.autoDispose.family<List<ProveedorProducto>, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).proveedorProductos(id);
});

final gerenciaTrabajadorProvider = FutureProvider.autoDispose.family<TrabajadorDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).trabajador(id);
});

final gerenciaRecepcionProvider = FutureProvider.autoDispose.family<RecepcionDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).recepcion(id);
});

final gerenciaZonasProvider = FutureProvider.autoDispose<List<ZonaGerencia>>((ref) {
  return ref.watch(gerenciaApiProvider).zonas();
});

final gerenciaZonaProvider = FutureProvider.autoDispose.family<ZonaDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).zona(id);
});

final gerenciaUbicacionProvider = FutureProvider.autoDispose.family<UbicacionDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).ubicacion(id);
});

final gerenciaAdmCompraProvider = FutureProvider.autoDispose.family<DocCompraDetalle, (String, int)>((ref, k) {
  return ref.watch(gerenciaApiProvider).admCompra(k.$1, k.$2);
});

final gerenciaAdmFacturaProvider = FutureProvider.autoDispose.family<DocVentaDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).admFactura(id);
});

final gerenciaAdmPagoProvider = FutureProvider.autoDispose.family<PagoDetalle, int>((ref, id) {
  return ref.watch(gerenciaApiProvider).admPago(id);
});
