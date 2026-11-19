import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/utils/refresco_por_accion.dart';
import '../data/asignacion_api.dart';
import '../domain/asignacion_models.dart';

final asignacionPickingApiProvider = Provider<AsignacionPickingApi>((ref) {
  return AsignacionPickingApi(ref.watch(dioClientProvider).dio);
});

/// Subpedidos en PICKING / EN_CARGA con picking pendiente.
final subpedidosAsignablesProvider = FutureProvider.autoDispose<List<SubpedidoAsignable>>((ref) {
  refrescarEnAcciones(ref);
  return ref.watch(asignacionPickingApiProvider).subpedidos();
});

/// Estado actual de asignación de un subpedido (ubicación de armado + zonas).
final detalleAsignacionProvider =
    FutureProvider.autoDispose.family<DetalleAsignacion, int>((ref, idPedidoSubpedido) {
  return ref.watch(asignacionPickingApiProvider).detalle(idPedidoSubpedido);
});

/// Pickers aptos con flag de conectado — conectados primero.
final pickersDisponiblesProvider = FutureProvider.autoDispose<List<PickerDisponible>>((ref) {
  return ref.watch(asignacionPickingApiProvider).pickers();
});
