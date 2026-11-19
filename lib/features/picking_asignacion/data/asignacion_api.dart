import 'package:dio/dio.dart';

import '../domain/asignacion_models.dart';

/// Llamadas a `/picking-asignacion/*` (ver `asignacion_picking_rout.py`) —
/// los mismos endpoints que usa la pestaña "Asignar picking" del Centro de
/// Operaciones en la web (`AsignarPickingPanel.jsx`). Ver/listar requiere
/// `picking_asignacion.ver`; guardar ubicación o asignar requiere
/// `picking_asignacion.asignar`. El listado de pickers sale de
/// `/picking-operario/panel/pickers` (`picking_operario.ver`).
class AsignacionPickingApi {
  AsignacionPickingApi(this._dio);

  final Dio _dio;

  Future<List<SubpedidoAsignable>> subpedidos() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/picking-asignacion/subpedidos',
      queryParameters: {
        'page': 1,
        'page_size': 100,
        'ocultar_completados': true,
        // Suma los CONFIRMADO (todavía sin pasar a picking) — ver
        // `listar_subpedidos_en_picking(incluir_confirmados=...)`.
        'incluir_confirmados': true,
      },
    );
    return (res.data!['items'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(SubpedidoAsignable.fromJson)
        .toList();
  }

  Future<DetalleAsignacion> detalle(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>('/picking-asignacion/subpedidos/$idPedidoSubpedido');
    return DetalleAsignacion.fromJson(res.data!);
  }

  Future<List<UbicacionArmado>> ubicacionesArmado(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/picking-asignacion/subpedidos/$idPedidoSubpedido/ubicaciones-armado',
    );
    return (res.data!['ubicaciones'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(UbicacionArmado.fromJson)
        .toList();
  }

  Future<void> setUbicacionArmado(
    int idPedidoSubpedido, {
    required int idUbicacion,
    required bool aplicarAPedido,
  }) async {
    await _dio.patch<Map<String, dynamic>>(
      '/picking-asignacion/subpedidos/$idPedidoSubpedido/ubicacion-armado',
      data: {'id_ubicacion': idUbicacion, 'aplicar_a_pedido': aplicarAPedido},
    );
  }

  /// `reasignar` = true cuando el subpedido ya tiene una asignación activa
  /// (el backend rechaza `/asignar` en ese caso).
  Future<void> asignarAutomatico(
    int idPedidoSubpedido, {
    required List<int> idOperarios,
    required bool reasignar,
  }) =>
      _asignar(idPedidoSubpedido, reasignar: reasignar, payload: {
        'modo': 'AUTOMATICO',
        'id_usuarios_operarios': idOperarios,
        'observacion': null,
      });

  Future<void> asignarManual(
    int idPedidoSubpedido, {
    required Map<int, int> pickerPorZona,
    required bool reasignar,
  }) =>
      _asignar(idPedidoSubpedido, reasignar: reasignar, payload: {
        'modo': 'MANUAL',
        'asignaciones_manuales': [
          for (final e in pickerPorZona.entries) {'id_zona': e.key, 'id_usuario': e.value},
        ],
        'observacion': null,
      });

  Future<void> _asignar(
    int idPedidoSubpedido, {
    required bool reasignar,
    required Map<String, dynamic> payload,
  }) async {
    final accion = reasignar ? 'reasignar' : 'asignar';
    await _dio.post<Map<String, dynamic>>(
      '/picking-asignacion/subpedidos/$idPedidoSubpedido/$accion',
      data: payload,
    );
  }

  /// Pasa todo lo pendiente de un picker a otro (se tuvo que ir, etc.) sin
  /// tocar el modo ni a los demás. Lo ya pickeado queda como está.
  Future<void> reemplazarPicker(
    int idPedidoSubpedido, {
    required int idUsuarioActual,
    required int idUsuarioNuevo,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/picking-asignacion/subpedidos/$idPedidoSubpedido/reemplazar-picker',
      data: {'id_usuario_actual': idUsuarioActual, 'id_usuario_nuevo': idUsuarioNuevo},
    );
  }

  // ── Pasar a picking (subpedidos CONFIRMADO) — mismo flujo que
  // `PasarAPickingCard` en la web: disponibilidad → (decisiones) → pasar.

  /// `pedidos.ver`
  Future<List<ItemDisponibilidad>> disponibilidad(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/subpedidos/$idPedidoSubpedido/disponibilidad');
    return (res.data!['items'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(ItemDisponibilidad.fromJson)
        .toList();
  }

  /// `pedidos.editar` — decision: 'confirmar' (pickear lo que haya, el motor
  /// de fulfillment corre en picking) | 'esperar' (queda esperando reposición).
  Future<void> aplicarDecisiones(int idPedidoSubpedido, Map<int, String> decisionPorItem) async {
    if (decisionPorItem.isEmpty) return;
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/aplicar-decisiones',
      data: {
        'items': [
          for (final e in decisionPorItem.entries) {'id_pedido_subpedido_item': e.key, 'decision': e.value},
        ],
      },
    );
  }

  /// `pedidos_subpedidos.picking` — CONFIRMADO → PICKING (genera reservas
  /// físicas y, con ellas, las zonas a asignar).
  Future<void> pasarAPicking(int idPedidoSubpedido) async {
    await _dio.post<Map<String, dynamic>>('/subpedidos/reserva/$idPedidoSubpedido/pasar-a-picking', data: {});
  }

  Future<List<PickerDisponible>> pickers() async {
    final res = await _dio.get<Map<String, dynamic>>('/picking-operario/panel/pickers');
    return (res.data!['pickers'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(PickerDisponible.fromJson)
        .toList();
  }
}
