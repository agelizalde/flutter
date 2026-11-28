import '../../../core/utils/parsing.dart';
import 'gerencia_models.dart' show MonedaFmt;

/// Modelos de Gerencia · Compras — espejo de `GET /gerencia/app/ordenes-compra*`
/// y `/gerencia/app/proveedores*` (`gerencia_app_compras.py`).

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// Entero tolerante: los SUM/COUNT de MySQL pueden llegar como Decimal
/// serializado ("3" o "3.0000").
int _int(dynamic v) {
  if (v is num) return v.toInt();
  return double.tryParse(v?.toString() ?? '')?.toInt() ?? 0;
}

List<Map<String, dynamic>> _lista(dynamic v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

// ───────────────────────── Órdenes de compra ─────────────────────────

class OcResumen {
  OcResumen({
    required this.idOc,
    required this.codigo,
    required this.estado,
    this.estadoOperativo,
    this.fechaEmision,
    this.fechaEntrega,
    this.creadoEn,
    required this.total,
    required this.idProveedor,
    required this.proveedor,
    this.proveedorComercial,
    required this.moneda,
    this.solicitante,
    required this.cantidadItems,
    this.pedido,
    this.recibido,
    this.itemsPendientes,
  });

  factory OcResumen.fromJson(Map<String, dynamic> j) => OcResumen(
        idOc: _int(j['id_oc']),
        codigo: _str(j['codigo']) ?? 'OC #${j['id_oc']}',
        estado: _str(j['estado']) ?? '',
        estadoOperativo: _str(j['estado_operativo']),
        fechaEmision: parseDateOrNull(j['fecha_emision']),
        fechaEntrega: parseDateOrNull(j['fecha_entrega_estimada']),
        creadoEn: parseDateOrNull(j['creado_en']),
        total: parseDouble(j['total_neto_importe']),
        idProveedor: _int(j['id_proveedor']),
        proveedor: _str(j['proveedor_nombre']) ?? 'Proveedor',
        proveedorComercial: _str(j['proveedor_comercial']),
        moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
        solicitante: _str(j['solicitante_nombre']),
        cantidadItems: _int(j['cantidad_items']),
        pedido: parseDoubleOrNull(j['pedido']),
        recibido: parseDoubleOrNull(j['recibido']),
        itemsPendientes: j['items_pendientes'] == null ? null : _int(j['items_pendientes']),
      );

  final int idOc;
  final String codigo;
  final String estado;
  final String? estadoOperativo;
  final DateTime? fechaEmision;
  final DateTime? fechaEntrega;
  final DateTime? creadoEn;
  final double total;
  final int idProveedor;
  final String proveedor;
  final String? proveedorComercial;
  final MonedaFmt moneda;
  final String? solicitante;
  final int cantidadItems;

  /// Cantidades sumadas de la OC (solo vienen en "pendientes de recepción").
  final double? pedido;
  final double? recibido;
  final int? itemsPendientes;

  double? get avanceRecepcion =>
      pedido == null || pedido! <= 0 ? null : ((recibido ?? 0) / pedido!).clamp(0.0, 1.0);
}

class OcPagina {
  OcPagina({required this.items, required this.porEstado});

  factory OcPagina.fromJson(Map<String, dynamic> j) => OcPagina(
        items: _lista(j['items']).map(OcResumen.fromJson).toList(),
        porEstado: {
          for (final e in ((j['por_estado'] as Map<String, dynamic>?) ?? const {}).entries) e.key: _int(e.value),
        },
      );

  final List<OcResumen> items;
  final Map<String, int> porEstado;
}

class OcItem {
  OcItem({
    this.idProducto,
    required this.producto,
    this.codigo,
    this.unidad,
    required this.cantidad,
    required this.recibida,
    required this.cortesia,
    required this.precio,
    this.precioFacturado,
    required this.descuentoPorcentaje,
    this.tasa,
    required this.total,
    this.estadoOperativo,
  });

  factory OcItem.fromJson(Map<String, dynamic> j) => OcItem(
        idProducto: (j['id_producto'] as num?)?.toInt(),
        producto: _str(j['producto_nombre']) ?? _str(j['descripcion_item']) ?? 'Ítem',
        codigo: _str(j['codigo_interno']),
        unidad: _str(j['unidad_simbolo']),
        cantidad: parseDouble(j['cantidad_solicitada']),
        recibida: parseDouble(j['cantidad_recibida']),
        cortesia: parseDouble(j['cantidad_cortesia']),
        precio: parseDouble(j['precio_unitario']),
        precioFacturado: parseDoubleOrNull(j['precio_unitario_facturado']),
        descuentoPorcentaje: parseDouble(j['descuento_porcentaje']),
        tasa: parseDoubleOrNull(j['tasa_impuesto_snapshot']),
        total: parseDouble(j['total_linea']),
        estadoOperativo: _str(j['estado_operativo']),
      );

  final int? idProducto;
  final String producto;
  final String? codigo;
  final String? unidad;
  final double cantidad;
  final double recibida;
  final double cortesia;
  final double precio;
  final double? precioFacturado;
  final double descuentoPorcentaje;
  final double? tasa;
  final double total;
  final String? estadoOperativo;
}

class OcDetalle {
  OcDetalle({required this.oc, required this.raw, required this.items});

  factory OcDetalle.fromJson(Map<String, dynamic> j) {
    final cab = (j['oc'] as Map<String, dynamic>?) ?? const {};
    return OcDetalle(
      oc: OcResumen.fromJson(cab),
      raw: cab,
      items: _lista(j['items']).map(OcItem.fromJson).toList(),
    );
  }

  final OcResumen oc;
  final Map<String, dynamic> raw;
  final List<OcItem> items;

  String? texto(String clave) => _str(raw[clave]);
  double numero(String clave) => parseDouble(raw[clave]);
}

// ───────────────────────── Proveedores ─────────────────────────

class ProveedorResumen {
  ProveedorResumen({
    required this.id,
    required this.razonSocial,
    this.nombreComercial,
    this.ruc,
    this.ciudad,
    this.telefono,
    this.email,
    required this.cantidadOc,
    this.ultimaOc,
    required this.abiertas,
    required this.pendientesFirma,
  });

  factory ProveedorResumen.fromJson(Map<String, dynamic> j) {
    final ruc = _str(j['ruc']);
    final dv = _str(j['dv']);
    return ProveedorResumen(
      id: _int(j['id_proveedor']),
      razonSocial: _str(j['razon_social']) ?? 'Proveedor',
      nombreComercial: _str(j['nombre_comercial']),
      ruc: ruc == null ? null : (dv == null ? ruc : '$ruc-$dv'),
      ciudad: _str(j['ciudad']),
      telefono: _str(j['telefono_principal']),
      email: _str(j['email_principal']),
      cantidadOc: _int(j['cantidad_oc']),
      ultimaOc: parseDateOrNull(j['ultima_oc']),
      abiertas: _int(j['abiertas']),
      pendientesFirma: _int(j['pendientes_firma']),
    );
  }

  final int id;
  final String razonSocial;
  final String? nombreComercial;
  final String? ruc;
  final String? ciudad;
  final String? telefono;
  final String? email;
  final int cantidadOc;
  final DateTime? ultimaOc;
  final int abiertas;
  final int pendientesFirma;

  /// Nombre comercial solo si aporta algo distinto a la razón social.
  String? get comercialDistinto =>
      nombreComercial != null && nombreComercial!.toLowerCase() != razonSocial.toLowerCase() ? nombreComercial : null;
}

class ProveedorProducto {
  ProveedorProducto({
    required this.idProducto,
    required this.nombre,
    this.codigo,
    required this.veces,
    this.ultimaCompra,
    this.ultimoPrecio,
    required this.moneda,
    this.unidad,
    this.cantidadTotal,
  });

  factory ProveedorProducto.fromJson(Map<String, dynamic> j) => ProveedorProducto(
        idProducto: _int(j['id_producto']),
        nombre: _str(j['producto_nombre']) ?? 'Producto',
        codigo: _str(j['codigo_interno']),
        veces: _int(j['veces']),
        ultimaCompra: parseDateOrNull(j['ultima_compra']),
        ultimoPrecio: parseDoubleOrNull(j['ultimo_precio']),
        moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
        unidad: _str(j['unidad_simbolo']),
        cantidadTotal: parseDoubleOrNull(j['cantidad_total']),
      );

  final int idProducto;
  final String nombre;
  final String? codigo;
  final int veces;
  final DateTime? ultimaCompra;
  final double? ultimoPrecio;
  final MonedaFmt moneda;
  final String? unidad;
  final double? cantidadTotal;
}

class ProveedorDetalle {
  ProveedorDetalle({
    required this.proveedor,
    required this.raw,
    required this.ultimasOc,
    required this.productos,
    required this.productosTotal,
    required this.ocPendientesRecepcion,
    this.contacto,
    required this.condiciones,
  });

  factory ProveedorDetalle.fromJson(Map<String, dynamic> j) {
    final p = (j['proveedor'] as Map<String, dynamic>?) ?? const {};
    final productos = _lista(j['productos']).map(ProveedorProducto.fromJson).toList();
    return ProveedorDetalle(
      proveedor: ProveedorResumen.fromJson(p),
      raw: p,
      ultimasOc: _lista(j['ultimas_oc']).map(OcResumen.fromJson).toList(),
      productos: productos,
      productosTotal: j['productos_total'] == null ? productos.length : _int(j['productos_total']),
      ocPendientesRecepcion: _lista(j['oc_pendientes_recepcion']).map(OcResumen.fromJson).toList(),
      contacto: j['contacto_principal'] is Map<String, dynamic> ? j['contacto_principal'] as Map<String, dynamic> : null,
      condiciones: (j['condiciones'] as Map<String, dynamic>?) ?? const {},
    );
  }

  final ProveedorResumen proveedor;
  final Map<String, dynamic> raw;
  final List<OcResumen> ultimasOc;
  final List<ProveedorProducto> productos;
  final int productosTotal;
  final List<OcResumen> ocPendientesRecepcion;

  /// Contacto principal (nombre, apellido, cargo, telefono, email) o null.
  final Map<String, dynamic>? contacto;

  /// limite_credito, moneda_*, retiene_iva, retiene_renta,
  /// cuentas_bancarias[], timbrado{}.
  final Map<String, dynamic> condiciones;

  String? texto(String clave) => _str(raw[clave]);

  String? get contactoNombre {
    final c = contacto;
    if (c == null) return null;
    final n = [_str(c['nombre']), _str(c['apellido'])].whereType<String>().join(' ');
    return n.isEmpty ? null : n;
  }

  List<Map<String, dynamic>> get cuentasBancarias => _lista(condiciones['cuentas_bancarias']);
}

// ───────────────────────── Proceso de la OC ─────────────────────────

/// Algo que respalda una etapa: DOCUMENTO, FIRMA, ARCHIVO (factura con
/// archivo descargable), NOTA, LINK o COMPROBANTE (datos del pago).
class OcRespaldo {
  OcRespaldo({
    required this.tipo,
    required this.titulo,
    this.detalle,
    this.url,
    this.idFactura,
    this.archivoNombre,
    this.monto,
    required this.moneda,
  });

  factory OcRespaldo.fromJson(Map<String, dynamic> j) => OcRespaldo(
        tipo: _str(j['tipo']) ?? 'DOCUMENTO',
        titulo: _str(j['titulo']) ?? '',
        detalle: _str(j['detalle']),
        url: _str(j['url']),
        idFactura: (j['id_factura_compra'] as num?)?.toInt(),
        archivoNombre: _str(j['archivo_nombre']),
        monto: parseDoubleOrNull(j['monto']),
        moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
      );

  final String tipo;
  final String titulo;
  final String? detalle;
  final String? url;
  final int? idFactura;
  final String? archivoNombre;
  final double? monto;
  final MonedaFmt moneda;

  bool get descargable => tipo == 'ARCHIVO' && idFactura != null;
}

class OcEventoProceso {
  OcEventoProceso({required this.titulo, this.usuario, this.fecha, this.detalle});

  factory OcEventoProceso.fromJson(Map<String, dynamic> j) => OcEventoProceso(
        titulo: _str(j['titulo']) ?? '',
        usuario: _str(j['usuario']),
        fecha: parseDateOrNull(j['fecha']),
        detalle: _str(j['detalle']),
      );

  final String titulo;
  final String? usuario;
  final DateTime? fecha;
  final String? detalle;
}

/// Etapa del circuito: SOLICITADO, FIRMADO, RECIBIDO, FACTURADO, ASIGNADO_OP,
/// PAGADO. [estado] = COMPLETO | PARCIAL | PENDIENTE | NO_APLICA.
class OcEtapa {
  OcEtapa({
    required this.clave,
    required this.titulo,
    required this.estado,
    this.usuario,
    this.fecha,
    this.detalle,
    required this.respaldos,
    required this.eventos,
  });

  factory OcEtapa.fromJson(Map<String, dynamic> j) => OcEtapa(
        clave: _str(j['clave']) ?? '',
        titulo: _str(j['titulo']) ?? '',
        estado: _str(j['estado']) ?? 'PENDIENTE',
        usuario: _str(j['usuario']),
        fecha: parseDateOrNull(j['fecha']),
        detalle: _str(j['detalle']),
        respaldos: _lista(j['respaldos']).map(OcRespaldo.fromJson).toList(),
        eventos: _lista(j['eventos']).map(OcEventoProceso.fromJson).toList(),
      );

  final String clave;
  final String titulo;
  final String estado;
  final String? usuario;
  final DateTime? fecha;
  final String? detalle;
  final List<OcRespaldo> respaldos;
  final List<OcEventoProceso> eventos;
}

class OcProceso {
  OcProceso({required this.idOc, required this.codigo, required this.etapas});

  factory OcProceso.fromJson(Map<String, dynamic> j) => OcProceso(
        idOc: _int(j['id_oc']),
        codigo: _str(j['codigo']) ?? '',
        etapas: _lista(j['etapas']).map(OcEtapa.fromJson).toList(),
      );

  final int idOc;
  final String codigo;
  final List<OcEtapa> etapas;
}
