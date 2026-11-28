import '../../../core/utils/parsing.dart';

/// Modelos de Gerencia · Depósito — espejo de `GET /gerencia/app/deposito/*`
/// (`gerencia_app_deposito.py`).

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int _int(dynamic v) {
  if (v is num) return v.toInt();
  return double.tryParse(v?.toString() ?? '')?.toInt() ?? 0;
}

bool _bool(dynamic v) => v == true || v == 1 || v == '1';

List<Map<String, dynamic>> _lista(dynamic v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

// ───────────────────────── Recepciones ─────────────────────────

class RecepcionResumen {
  RecepcionResumen({
    required this.id,
    required this.estado,
    this.fecha,
    this.origen,
    this.observacion,
    required this.requiereControl,
    this.idOc,
    this.ocCodigo,
    this.idProveedor,
    this.proveedor,
    this.almacen,
    this.ubicacion,
    this.receptor,
    this.controlador,
    required this.items,
    required this.cantidad,
    required this.rechazado,
  });

  factory RecepcionResumen.fromJson(Map<String, dynamic> j) => RecepcionResumen(
        id: _int(j['id_recepcion']),
        estado: _str(j['estado']) ?? '',
        fecha: parseDateOrNull(j['fecha_recepcion']) ?? parseDateOrNull(j['creado_en']),
        origen: _str(j['origen_recepcion']),
        observacion: _str(j['observacion']),
        requiereControl: _bool(j['requiere_control']),
        idOc: (j['id_orden_compra'] as num?)?.toInt(),
        ocCodigo: _str(j['oc_codigo']),
        idProveedor: (j['id_proveedor'] as num?)?.toInt(),
        proveedor: _str(j['proveedor_nombre']),
        almacen: _str(j['almacen_nombre']),
        ubicacion: _str(j['ubicacion_codigo']),
        receptor: _str(j['receptor']),
        controlador: _str(j['controlador']),
        items: _int(j['items']),
        cantidad: parseDouble(j['cantidad']),
        rechazado: parseDouble(j['rechazado']),
      );

  final int id;
  final String estado;
  final DateTime? fecha;
  final String? origen;
  final String? observacion;
  final bool requiereControl;
  final int? idOc;
  final String? ocCodigo;
  final int? idProveedor;
  final String? proveedor;
  final String? almacen;
  final String? ubicacion;
  final String? receptor;
  final String? controlador;
  final int items;
  final double cantidad;
  final double rechazado;

  String get titulo => proveedor ?? 'Recepción sin proveedor';
}

class RecepcionesPagina {
  RecepcionesPagina({required this.items, required this.porEstado});

  factory RecepcionesPagina.fromJson(Map<String, dynamic> j) => RecepcionesPagina(
        items: _lista(j['items']).map(RecepcionResumen.fromJson).toList(),
        porEstado: {
          for (final e in ((j['por_estado'] as Map<String, dynamic>?) ?? const {}).entries) e.key: _int(e.value),
        },
      );

  final List<RecepcionResumen> items;
  final Map<String, int> porEstado;
}

class RecepcionItem {
  RecepcionItem({
    this.idProducto,
    required this.producto,
    this.codigo,
    this.unidad,
    required this.cantidad,
    required this.rechazado,
    this.cantidadOc,
    this.loteProveedor,
    this.loteInterno,
    this.vencimiento,
    this.observacion,
    this.observacionRechazo,
  });

  factory RecepcionItem.fromJson(Map<String, dynamic> j) => RecepcionItem(
        idProducto: (j['id_producto'] as num?)?.toInt(),
        producto: _str(j['producto_nombre']) ?? 'Producto',
        codigo: _str(j['codigo_interno']),
        unidad: _str(j['unidad_simbolo']),
        cantidad: parseDouble(j['cantidad']),
        rechazado: parseDouble(j['cantidad_rechazada']),
        cantidadOc: parseDoubleOrNull(j['cantidad_oc']),
        loteProveedor: _str(j['lote_proveedor']),
        loteInterno: _str(j['lote_interno']),
        vencimiento: parseDateOrNull(j['fecha_vencimiento']),
        observacion: _str(j['observacion']),
        observacionRechazo: _str(j['observacion_rechazo']),
      );

  final int? idProducto;
  final String producto;
  final String? codigo;
  final String? unidad;
  final double cantidad;
  final double rechazado;
  final double? cantidadOc;
  final String? loteProveedor;
  final String? loteInterno;
  final DateTime? vencimiento;
  final String? observacion;
  final String? observacionRechazo;
}

class RecepcionDetalle {
  RecepcionDetalle({required this.recepcion, required this.items, required this.notas});

  factory RecepcionDetalle.fromJson(Map<String, dynamic> j) => RecepcionDetalle(
        recepcion: RecepcionResumen.fromJson((j['recepcion'] as Map<String, dynamic>?) ?? const {}),
        items: _lista(j['items']).map(RecepcionItem.fromJson).toList(),
        notas: _lista(j['notas']),
      );

  final RecepcionResumen recepcion;
  final List<RecepcionItem> items;

  /// titulo, nota, link.
  final List<Map<String, dynamic>> notas;
}

// ───────────────────────── Mermas ─────────────────────────

class MermaLinea {
  MermaLinea({
    required this.id,
    required this.causal,
    required this.causalLabel,
    this.motivoDetalle,
    this.fecha,
    required this.idProducto,
    required this.producto,
    this.codigo,
    this.unidad,
    required this.cantidad,
    required this.costoUnitario,
    required this.valor,
    this.lote,
    this.vencimiento,
    this.ubicacion,
    this.zona,
    this.usuario,
    this.documento,
    this.observacion,
  });

  factory MermaLinea.fromJson(Map<String, dynamic> j) => MermaLinea(
        id: _int(j['id_movimiento']),
        causal: _str(j['causal']) ?? '',
        causalLabel: _str(j['causal_label']) ?? '',
        motivoDetalle: _str(j['motivo_detalle']),
        fecha: parseDateOrNull(j['fecha']),
        idProducto: _int(j['id_producto']),
        producto: _str(j['producto_nombre']) ?? 'Producto',
        codigo: _str(j['codigo_interno']),
        unidad: _str(j['unidad_simbolo']),
        cantidad: parseDouble(j['cantidad']),
        costoUnitario: parseDouble(j['costo_unitario']),
        valor: parseDouble(j['valor']),
        lote: _str(j['lote_interno']),
        vencimiento: parseDateOrNull(j['fecha_vencimiento']),
        ubicacion: _str(j['ubicacion_codigo']),
        zona: _str(j['zona_nombre']),
        usuario: _str(j['usuario']),
        documento: _str(j['documento']),
        observacion: _str(j['observacion']),
      );

  final int id;
  final String causal;
  final String causalLabel;
  final String? motivoDetalle;
  final DateTime? fecha;
  final int idProducto;
  final String producto;
  final String? codigo;
  final String? unidad;
  final double cantidad;
  final double costoUnitario;
  final double valor;
  final String? lote;
  final DateTime? vencimiento;
  final String? ubicacion;
  final String? zona;
  final String? usuario;
  final String? documento;
  final String? observacion;
}

typedef CausalResumen = ({String causal, String label, int cantidad, double valor});

class MermasPagina {
  MermasPagina({required this.items, required this.valorTotal, required this.porCausal, required this.causales});

  factory MermasPagina.fromJson(Map<String, dynamic> j) => MermasPagina(
        items: _lista(j['items']).map(MermaLinea.fromJson).toList(),
        valorTotal: parseDouble(j['valor_total']),
        porCausal: [
          for (final c in _lista(j['por_causal']))
            (
              causal: _str(c['causal']) ?? '',
              label: _str(c['label']) ?? '',
              cantidad: _int(c['cantidad']),
              valor: parseDouble(c['valor']),
            ),
        ],
        causales: [for (final c in _lista(j['causales'])) (_str(c['causal']) ?? '', _str(c['label']) ?? '')],
      );

  final List<MermaLinea> items;
  final double valorTotal;
  final List<CausalResumen> porCausal;
  final List<(String, String)> causales;
}

// ───────────────────────── Zonas y ubicaciones ─────────────────────────

class ZonaGerencia {
  ZonaGerencia({
    required this.id,
    required this.nombre,
    this.codigo,
    this.tipo,
    required this.camaraFria,
    this.descripcion,
    this.almacen,
    this.responsable,
    required this.ubicaciones,
    required this.ocupadas,
    required this.bloqueadas,
    required this.productos,
  });

  factory ZonaGerencia.fromJson(Map<String, dynamic> j) => ZonaGerencia(
        id: _int(j['id_zona']),
        nombre: _str(j['nombre']) ?? 'Zona',
        codigo: _str(j['codigo']),
        tipo: _str(j['tipo']),
        camaraFria: _bool(j['requiere_camara_fria']),
        descripcion: _str(j['descripcion']),
        almacen: _str(j['almacen_nombre']),
        responsable: _str(j['responsable']),
        ubicaciones: _int(j['ubicaciones']),
        ocupadas: _int(j['ocupadas']),
        bloqueadas: _int(j['bloqueadas']),
        productos: _int(j['productos']),
      );

  final int id;
  final String nombre;
  final String? codigo;
  final String? tipo;
  final bool camaraFria;
  final String? descripcion;
  final String? almacen;
  final String? responsable;
  final int ubicaciones;
  final int ocupadas;
  final int bloqueadas;
  final int productos;

  double get ocupacion => ubicaciones == 0 ? 0 : ocupadas / ubicaciones;
}

class UbicacionGerencia {
  UbicacionGerencia({
    required this.id,
    required this.codigo,
    this.nombre,
    this.tipo,
    this.nivel,
    required this.bloqueada,
    this.bloqueadaMotivo,
    required this.productos,
    required this.lotes,
    this.vencePrimero,
  });

  factory UbicacionGerencia.fromJson(Map<String, dynamic> j) => UbicacionGerencia(
        id: _int(j['id_ubicacion']),
        codigo: _str(j['codigo']) ?? '#${j['id_ubicacion']}',
        nombre: _str(j['nombre']),
        tipo: _str(j['tipo_ubicacion']),
        nivel: _str(j['nivel']),
        bloqueada: _bool(j['bloqueada']),
        bloqueadaMotivo: _str(j['bloqueada_motivo']),
        productos: _int(j['productos']),
        lotes: _int(j['lotes']),
        vencePrimero: parseDateOrNull(j['vence_primero']),
      );

  final int id;
  final String codigo;
  final String? nombre;
  final String? tipo;
  final String? nivel;
  final bool bloqueada;
  final String? bloqueadaMotivo;
  final int productos;
  final int lotes;
  final DateTime? vencePrimero;
}

class ZonaDetalle {
  ZonaDetalle({required this.zona, required this.ubicaciones});

  factory ZonaDetalle.fromJson(Map<String, dynamic> j) => ZonaDetalle(
        zona: ZonaGerencia.fromJson((j['zona'] as Map<String, dynamic>?) ?? const {}),
        ubicaciones: _lista(j['ubicaciones']).map(UbicacionGerencia.fromJson).toList(),
      );

  final ZonaGerencia zona;
  final List<UbicacionGerencia> ubicaciones;
}

class ExistenciaUbicacion {
  ExistenciaUbicacion({
    required this.idProducto,
    required this.producto,
    this.codigo,
    this.unidad,
    this.lote,
    this.vencimiento,
    required this.cantidad,
    required this.reservada,
  });

  factory ExistenciaUbicacion.fromJson(Map<String, dynamic> j) => ExistenciaUbicacion(
        idProducto: _int(j['id_producto']),
        producto: _str(j['producto_nombre']) ?? 'Producto',
        codigo: _str(j['codigo_interno']),
        unidad: _str(j['unidad_simbolo']),
        lote: _str(j['lote_interno']),
        vencimiento: parseDateOrNull(j['fecha_vencimiento']),
        cantidad: parseDouble(j['cantidad']),
        reservada: parseDouble(j['cantidad_reservada_picking']),
      );

  final int idProducto;
  final String producto;
  final String? codigo;
  final String? unidad;
  final String? lote;
  final DateTime? vencimiento;
  final double cantidad;
  final double reservada;
}

class UbicacionDetalle {
  UbicacionDetalle({required this.raw, required this.items});

  factory UbicacionDetalle.fromJson(Map<String, dynamic> j) => UbicacionDetalle(
        raw: (j['ubicacion'] as Map<String, dynamic>?) ?? const {},
        items: _lista(j['items']).map(ExistenciaUbicacion.fromJson).toList(),
      );

  final Map<String, dynamic> raw;
  final List<ExistenciaUbicacion> items;
}
