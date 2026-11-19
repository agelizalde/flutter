import '../../../core/utils/parsing.dart';

/// Fila de `GET /picking-asignacion/subpedidos` (ver
/// `asignacion_datos_service.py::listar_subpedidos_en_picking`): subpedidos
/// en PICKING / EN_CARGA con su avance de asignación.
class SubpedidoAsignable {
  const SubpedidoAsignable({
    required this.idPedidoSubpedido,
    required this.idPedido,
    required this.codigoPedido,
    required this.clienteNombre,
    required this.sucursalNombre,
    required this.tipoNombre,
    required this.estado,
    required this.eta,
    required this.asignacionModo,
    required this.asignacionUsuario,
    required this.rowsTotal,
    required this.rowsConPicker,
    required this.rowsCompletados,
    required this.asignacionCompleta,
  });

  factory SubpedidoAsignable.fromJson(Map<String, dynamic> j) {
    final asig = j['asignacion'] as Map<String, dynamic>?;
    return SubpedidoAsignable(
      idPedidoSubpedido: j['id_pedido_subpedido'] as int,
      idPedido: j['id_pedido'] as int,
      codigoPedido: j['codigo_pedido'] as String?,
      clienteNombre: j['cliente_nombre'] as String?,
      sucursalNombre: j['sucursal_nombre'] as String?,
      tipoNombre: j['tipo_nombre'] as String?,
      estado: j['estado'] as String? ?? '',
      eta: parseDateOrNull(j['eta']),
      asignacionModo: asig?['modo'] as String?,
      asignacionUsuario: asig?['username'] as String?,
      rowsTotal: (j['picking_rows_total'] as num?)?.toInt() ?? 0,
      rowsConPicker: (j['picking_rows_con_picker'] as num?)?.toInt() ?? 0,
      rowsCompletados: (j['picking_rows_completados'] as num?)?.toInt() ?? 0,
      asignacionCompleta: j['asignacion_completa'] as bool? ?? false,
    );
  }

  final int idPedidoSubpedido;
  final int idPedido;
  final String? codigoPedido;
  final String? clienteNombre;
  final String? sucursalNombre;
  final String? tipoNombre;
  final String estado;
  final DateTime? eta;
  final String? asignacionModo;
  final String? asignacionUsuario;
  final int rowsTotal;
  final int rowsConPicker;
  final int rowsCompletados;
  final bool asignacionCompleta;

  /// Todavía no pasó a picking: no tiene zonas ni filas de picking. La app
  /// lo pasa a PICKING recién al confirmar lugar de armado + equipo.
  bool get esConfirmado => estado == 'CONFIRMADO';
  bool get sinAsignar => rowsConPicker == 0;
  bool get parcial => rowsConPicker > 0 && !asignacionCompleta;
}

/// Ubicación tipo ARMADO — tanto la efectiva del detalle (`ubicacion_armado`,
/// trae `origen`) como cada opción de `GET .../ubicaciones-armado` (trae
/// `zona_nombre`).
class UbicacionArmado {
  const UbicacionArmado({
    required this.idUbicacion,
    required this.codigo,
    required this.nombre,
    this.zonaNombre,
    this.origen,
  });

  factory UbicacionArmado.fromJson(Map<String, dynamic> j) => UbicacionArmado(
        idUbicacion: j['id_ubicacion'] as int,
        codigo: j['codigo'] as String?,
        nombre: j['nombre'] as String? ?? '',
        zonaNombre: j['zona_nombre'] as String?,
        origen: j['origen'] as String?,
      );

  final int idUbicacion;
  final String? codigo;
  final String nombre;
  final String? zonaNombre;

  /// 'PEDIDO' (default de todo el pedido) | 'SUBPEDIDO' (override puntual).
  final String? origen;

  bool get esDeTodoElPedido => origen == 'PEDIDO';
}

/// Una zona del subpedido con sus filas de picking (ver
/// `get_subpedido_picking_detail`).
class ZonaAsignacion {
  const ZonaAsignacion({
    required this.idZona,
    required this.zonaNombre,
    required this.tieneResponsable,
    required this.idResponsable,
    required this.usernameResponsable,
    required this.idPickerAsignado,
    required this.usernamePickerAsignado,
    required this.rowsCount,
    required this.rowsIniciadas,
    required this.rowsCompletadas,
    this.filas = const [],
  });

  factory ZonaAsignacion.fromJson(Map<String, dynamic> j) {
    final rows = (j['picking_rows'] as List? ?? []).cast<Map<String, dynamic>>();
    final iniciadas = rows.where((r) {
      final e = r['estado'] as String?;
      return e == 'EN_PROCESO' || e == 'COMPLETADO';
    }).length;
    final completadas = rows.where((r) => r['estado'] == 'COMPLETADO').length;
    final filas = [
      for (final r in rows)
        FilaPicking(
          idUsuario: (r['id_usuario_picker'] as num?)?.toInt(),
          username: r['username_picker'] as String?,
          completada: r['estado'] == 'COMPLETADO',
        ),
    ];
    return ZonaAsignacion(
      idZona: j['id_zona'] as int,
      zonaNombre: j['zona_nombre'] as String? ?? '',
      tieneResponsable: j['tiene_responsable'] as bool? ?? false,
      idResponsable: j['id_usuario_responsable'] as int?,
      usernameResponsable: j['username_responsable'] as String?,
      idPickerAsignado: j['id_usuario_picker_asignado'] as int?,
      usernamePickerAsignado: j['username_picker_asignado'] as String?,
      rowsCount: (j['picking_rows_count'] as num?)?.toInt() ?? rows.length,
      rowsIniciadas: iniciadas,
      rowsCompletadas: completadas,
      filas: filas,
    );
  }

  /// Picker de cada fila. Una zona puede quedar "mixta" tras un reemplazo:
  /// lo pickeado sigue a nombre de A y lo pendiente pasó a B — en ese caso
  /// el backend devuelve `id_usuario_picker_asignado` = null, así que para
  /// mostrar quién arma qué hay que mirar las filas.
  final List<FilaPicking> filas;

  /// Quién tiene lo PENDIENTE de la zona (si es una sola persona); si la
  /// zona ya terminó, quien la pickeó. Se usa para precargar la edición.
  (int, String)? get pickerVigente {
    final base = filas.where((f) => !f.completada).toList();
    final fuente = base.isEmpty ? filas : base;
    final ids = fuente.map((f) => f.idUsuario).toSet();
    if (ids.length != 1 || ids.first == null) return null;
    final f = fuente.first;
    return (f.idUsuario!, f.username ?? 'Usuario #${f.idUsuario}');
  }

  final int idZona;
  final String zonaNombre;
  final bool tieneResponsable;
  final int? idResponsable;
  final String? usernameResponsable;
  final int? idPickerAsignado;
  final String? usernamePickerAsignado;
  final int rowsCount;

  /// Filas ya EN_PROCESO o COMPLETADO.
  final int rowsIniciadas;

  /// Filas ya pickeadas: al reasignar/reemplazar quedan a nombre de quien
  /// las pickeó (ver `ejecutar_reasignacion_picking`); solo se mueve lo
  /// pendiente.
  final int rowsCompletadas;

  int get rowsPendientes => rowsCount - rowsCompletadas;
  bool get terminada => rowsCount > 0 && rowsPendientes <= 0;

  /// Misma estimación que la web (`AsignarPickingPanel.estimarMinutos`).
  int get minutosEstimados => rowsCount * 2;
}

/// Una fila de picking de una zona, solo con lo necesario para saber quién
/// la tiene y si ya está pickeada.
class FilaPicking {
  const FilaPicking({required this.idUsuario, required this.username, required this.completada});

  final int? idUsuario;
  final String? username;
  final bool completada;
}

/// `GET /picking-asignacion/subpedidos/{id}`.
class DetalleAsignacion {
  const DetalleAsignacion({
    required this.idPedidoSubpedido,
    required this.estado,
    required this.codigoPedido,
    required this.clienteNombre,
    required this.eta,
    required this.ubicacionArmado,
    required this.tieneAsignacion,
    required this.modoAsignacion,
    required this.zonas,
    required this.totalRows,
    required this.rowsConPicker,
  });

  factory DetalleAsignacion.fromJson(Map<String, dynamic> j) {
    final ubic = j['ubicacion_armado'] as Map<String, dynamic>?;
    final asig = j['asignacion_existente'] as Map<String, dynamic>?;
    final resumen = j['resumen'] as Map<String, dynamic>? ?? const {};
    return DetalleAsignacion(
      idPedidoSubpedido: j['id_pedido_subpedido'] as int,
      estado: j['estado_subpedido'] as String? ?? '',
      codigoPedido: j['codigo_pedido'] as String?,
      clienteNombre: j['cliente_nombre'] as String?,
      eta: parseDateOrNull(j['eta']),
      ubicacionArmado: ubic != null ? UbicacionArmado.fromJson(ubic) : null,
      tieneAsignacion: asig != null,
      modoAsignacion: asig?['modo'] as String?,
      zonas: (j['zonas'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(ZonaAsignacion.fromJson)
          .toList(),
      totalRows: (resumen['total_picking_rows'] as num?)?.toInt() ?? 0,
      rowsConPicker: (resumen['rows_con_picker'] as num?)?.toInt() ?? 0,
    );
  }

  final int idPedidoSubpedido;
  final String estado;
  final String? codigoPedido;
  final String? clienteNombre;
  final DateTime? eta;
  final UbicacionArmado? ubicacionArmado;

  /// Si ya hay una asignación activa se usa `/reasignar` en vez de `/asignar`.
  final bool tieneAsignacion;
  final String? modoAsignacion;
  final List<ZonaAsignacion> zonas;
  final int totalRows;
  final int rowsConPicker;

  bool get asignacionCompleta => totalRows > 0 && rowsConPicker == totalRows;
  bool get esConfirmado => estado == 'CONFIRMADO';
  List<ZonaAsignacion> get zonasSinResponsable => zonas.where((z) => !z.tieneResponsable).toList();
}

/// `GET /picking-operario/panel/pickers` — pickers aptos (permiso
/// `picking_operario.operar` + almacén) con flag de conectado.
class PickerDisponible {
  const PickerDisponible({
    required this.idUsuario,
    required this.username,
    required this.nombreMostrar,
    required this.online,
  });

  factory PickerDisponible.fromJson(Map<String, dynamic> j) => PickerDisponible(
        idUsuario: j['id_usuario'] as int,
        username: j['username'] as String?,
        nombreMostrar: j['nombre_mostrar'] as String?,
        online: j['online'] as bool? ?? false,
      );

  final int idUsuario;
  final String? username;
  final String? nombreMostrar;
  final bool online;

  String get display {
    final n = nombreMostrar?.trim();
    if (n != null && n.isNotEmpty) return n;
    return username ?? 'Usuario #$idUsuario';
  }
}

/// Ítem de `GET /pedidos/subpedidos/{id}/disponibilidad` — solo lo que hace
/// falta para avisar, antes de pasar a picking, qué no tiene stock completo.
class ItemDisponibilidad {
  const ItemDisponibilidad({
    required this.idItem,
    required this.productoNombre,
    required this.estado,
    required this.necesaria,
    required this.puedeCubrir,
    required this.unidad,
  });

  factory ItemDisponibilidad.fromJson(Map<String, dynamic> j) => ItemDisponibilidad(
        idItem: (j['id_pedido_subpedido_item'] as num).toInt(),
        productoNombre: j['producto_nombre'] as String? ?? '',
        estado: j['estado_disponibilidad'] as String? ?? '',
        necesaria: parseDouble(j['cantidad_necesaria']),
        puedeCubrir: parseDouble(j['puede_cubrir']),
        unidad: j['unidad_base_nombre'] as String?,
      );

  final int idItem;
  final String productoNombre;

  /// COMPLETO | PARCIAL | SIN_STOCK | SIN_MANEJO_STOCK
  final String estado;
  final double necesaria;
  final double puedeCubrir;
  final String? unidad;

  /// Mismo criterio que la web (`PasarAPickingCard`): lo que no es COMPLETO
  /// ni SIN_MANEJO_STOCK necesita una decisión antes de pasar a picking.
  bool get requiereDecision => estado != 'COMPLETO' && estado != 'SIN_MANEJO_STOCK';
}
