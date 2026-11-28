import '../../../core/utils/parsing.dart';
import 'gerencia_models.dart' show MonedaFmt;

/// Modelos de Gerencia · Administración — espejo de
/// `GET /gerencia/app/administracion/*` (`gerencia_app_administracion.py`).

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

/// Moneda a partir del código ISO (documentos de venta guardan código y decimales).
MonedaFmt monedaDeCodigo(String? codigo, dynamic decimales) => MonedaFmt(
      simbolo: switch (codigo) {
        'USD' => r'$',
        'BRL' => r'R$',
        'EUR' => '€',
        _ => '₲',
      },
      decimales: (decimales as num?)?.toInt() ?? (codigo == null || codigo == 'PYG' ? 0 : 2),
    );

// ───────────────────────── F. Compras ─────────────────────────

/// Documento de compra: FACTURA, NC (nota de crédito) o GASTO.
class DocCompra {
  DocCompra({
    required this.tipo,
    required this.id,
    this.numero,
    this.timbrado,
    this.fecha,
    this.vencimiento,
    this.condicion,
    required this.estado,
    this.estadoPago,
    required this.total,
    this.pagado,
    this.proveedor,
    required this.moneda,
    required this.tieneArchivo,
    this.usuario,
    this.cuenta,
  });

  factory DocCompra.fromJson(Map<String, dynamic> j) => DocCompra(
        tipo: _str(j['tipo']) ?? 'FACTURA',
        id: _int(j['id']),
        numero: _str(j['numero']),
        timbrado: _str(j['timbrado']),
        fecha: parseDateOrNull(j['fecha']),
        vencimiento: parseDateOrNull(j['fecha_vencimiento']),
        condicion: _str(j['condicion_venta']),
        estado: _str(j['estado']) ?? '',
        estadoPago: _str(j['estado_pago']),
        total: parseDouble(j['total']),
        pagado: parseDoubleOrNull(j['pagado']),
        proveedor: _str(j['proveedor']),
        moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
        tieneArchivo: _bool(j['tiene_archivo']),
        usuario: _str(j['usuario']),
        cuenta: _str(j['cuenta']),
      );

  final String tipo;
  final int id;
  final String? numero;
  final String? timbrado;
  final DateTime? fecha;
  final DateTime? vencimiento;
  final String? condicion;
  final String estado;
  final String? estadoPago;
  final double total;
  final double? pagado;
  final String? proveedor;
  final MonedaFmt moneda;
  final bool tieneArchivo;
  final String? usuario;
  final String? cuenta;

  String get tipoLabel => switch (tipo) {
        'NC' => 'Nota de crédito',
        'GASTO' => 'Gasto',
        _ => 'Factura',
      };

  bool get pendientePago => tipo == 'FACTURA' && estado == 'CONFIRMADA' && estadoPago != 'PAGADA';
}

class DocsCompraPagina {
  DocsCompraPagina({required this.items, required this.porEstado, required this.total});

  factory DocsCompraPagina.fromJson(Map<String, dynamic> j) => DocsCompraPagina(
        items: _lista(j['items']).map(DocCompra.fromJson).toList(),
        porEstado: {for (final e in ((j['por_estado'] as Map<String, dynamic>?) ?? const {}).entries) e.key: _int(e.value)},
        total: _int(j['total']),
      );

  final List<DocCompra> items;
  final Map<String, int> porEstado;
  final int total;
}

/// Detalle de un documento de compra: líneas + OP que lo pagan.
class DocCompraDetalle {
  DocCompraDetalle({required this.items, required this.ordenesPago});

  factory DocCompraDetalle.fromJson(Map<String, dynamic> j) =>
      DocCompraDetalle(items: _lista(j['items']), ordenesPago: _lista(j['ordenes_pago']));

  /// descripcion, codigo, cantidad, precio_unitario, tasa, total_linea, id_producto, oc_codigo, id_oc.
  final List<Map<String, dynamic>> items;

  /// id_orden_pago, codigo, estado, monto_aplicado, fecha_pago.
  final List<Map<String, dynamic>> ordenesPago;
}

// ───────────────────────── Facturación ─────────────────────────

class DocVentaGerencia {
  DocVentaGerencia({
    required this.id,
    required this.tipo,
    required this.estado,
    this.numero,
    this.fecha,
    this.vencimiento,
    this.condicion,
    required this.total,
    required this.aplicado,
    required this.moneda,
    this.cliente,
    this.ruc,
    this.cobradoEn,
    this.idRecibo,
    this.observacionCobro,
    this.motivoAnulacion,
    this.usuarioCobro,
    this.usuario,
    this.estadoCobro,
  });

  factory DocVentaGerencia.fromJson(Map<String, dynamic> j) => DocVentaGerencia(
        id: _int(j['id_documento']),
        tipo: _str(j['tipo_documento']) ?? 'FACTURA',
        estado: _str(j['estado']) ?? '',
        numero: _str(j['numero_completo']),
        fecha: parseDateOrNull(j['fecha_emision']),
        vencimiento: parseDateOrNull(j['fecha_vencimiento']),
        condicion: _str(j['condicion_venta']),
        total: parseDouble(j['total_general']),
        aplicado: parseDouble(j['aplicado']),
        moneda: monedaDeCodigo(_str(j['moneda_codigo']), j['moneda_decimales']),
        cliente: _str(j['cliente']),
        ruc: _str(j['receptor_documento']),
        cobradoEn: parseDateOrNull(j['cobrado_en']),
        idRecibo: (j['id_recibo_cobro'] as num?)?.toInt(),
        observacionCobro: _str(j['observacion_cobro']),
        motivoAnulacion: _str(j['motivo_anulacion']),
        usuarioCobro: _str(j['usuario_cobro']),
        usuario: _str(j['usuario']),
        estadoCobro: _str(j['estado_cobro']),
      );

  final int id;
  final String tipo;
  final String estado;
  final String? numero;
  final DateTime? fecha;
  final DateTime? vencimiento;
  final String? condicion;
  final double total;
  final double aplicado;
  final MonedaFmt moneda;
  final String? cliente;
  final String? ruc;
  final DateTime? cobradoEn;
  final int? idRecibo;
  final String? observacionCobro;
  final String? motivoAnulacion;
  final String? usuarioCobro;
  final String? usuario;

  /// COBRADA | PENDIENTE | VENCIDA | ANULADA | null (NC).
  final String? estadoCobro;

  String get tipoLabel => tipo == 'NOTA_CREDITO' ? 'Nota de crédito' : 'Factura';
}

class DocVentaDetalle {
  DocVentaDetalle({required this.items, required this.subpedidos, required this.recibos});

  factory DocVentaDetalle.fromJson(Map<String, dynamic> j) =>
      DocVentaDetalle(items: _lista(j['items']), subpedidos: _lista(j['subpedidos']), recibos: _lista(j['recibos']));

  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> subpedidos;
  final List<Map<String, dynamic>> recibos;
}

// ───────────────────────── Pagos ─────────────────────────

class OrdenPagoGerencia {
  OrdenPagoGerencia({
    required this.id,
    this.codigo,
    this.tipo,
    required this.estado,
    this.fechaEmision,
    this.fechaPago,
    required this.monto,
    this.metodo,
    this.comprobante,
    this.transferencia,
    this.reciboProveedor,
    this.referencia,
    this.observacion,
    this.idOc,
    this.ocCodigo,
    this.proveedor,
    required this.moneda,
    this.usuario,
    this.aprobador,
    required this.facturas,
    required this.gastos,
  });

  factory OrdenPagoGerencia.fromJson(Map<String, dynamic> j) => OrdenPagoGerencia(
        id: _int(j['id_orden_pago']),
        codigo: _str(j['codigo']),
        tipo: _str(j['tipo_op']),
        estado: _str(j['estado']) ?? '',
        fechaEmision: parseDateOrNull(j['fecha_emision']),
        fechaPago: parseDateOrNull(j['fecha_pago']),
        monto: parseDouble(j['monto_total']),
        metodo: _str(j['metodo_pago']),
        comprobante: _str(j['numero_comprobante_pago']),
        transferencia: _str(j['numero_transferencia']),
        reciboProveedor: _str(j['numero_recibo_proveedor']),
        referencia: _str(j['referencia_bancaria']),
        observacion: _str(j['observacion']),
        idOc: (j['id_oc'] as num?)?.toInt(),
        ocCodigo: _str(j['oc_codigo']),
        proveedor: _str(j['proveedor']),
        moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
        usuario: _str(j['usuario']),
        aprobador: _str(j['aprobador']),
        facturas: _int(j['facturas']),
        gastos: _int(j['gastos']),
      );

  final int id;
  final String? codigo;
  final String? tipo;
  final String estado;
  final DateTime? fechaEmision;
  final DateTime? fechaPago;
  final double monto;
  final String? metodo;
  final String? comprobante;
  final String? transferencia;
  final String? reciboProveedor;
  final String? referencia;
  final String? observacion;
  final int? idOc;
  final String? ocCodigo;
  final String? proveedor;
  final MonedaFmt moneda;
  final String? usuario;
  final String? aprobador;
  final int facturas;
  final int gastos;

  bool get pagada => estado == 'PAGADA';
  String get titulo => codigo ?? 'OP #$id';
}

class PagosPagina {
  PagosPagina({required this.items, required this.porEstado});

  factory PagosPagina.fromJson(Map<String, dynamic> j) => PagosPagina(
        items: _lista(j['items']).map(OrdenPagoGerencia.fromJson).toList(),
        porEstado: {for (final e in ((j['por_estado'] as Map<String, dynamic>?) ?? const {}).entries) e.key: _int(e.value)},
      );

  final List<OrdenPagoGerencia> items;
  final Map<String, int> porEstado;
}

class PagoDetalle {
  PagoDetalle({required this.documentos, required this.historial});

  factory PagoDetalle.fromJson(Map<String, dynamic> j) =>
      PagoDetalle(documentos: _lista(j['documentos']), historial: _lista(j['historial']));

  /// id, tipo (FACTURA/GASTO/NC), numero, fecha, monto_aplicado (NC en negativo).
  final List<Map<String, dynamic>> documentos;

  /// evento, detalle, creado_en, usuario.
  final List<Map<String, dynamic>> historial;
}

// ───────────────────────── Cobros ─────────────────────────

/// Cobro recibido: RECIBO (con comprobante) o MANUAL (factura marcada cobrada).
class CobroGerencia {
  CobroGerencia({
    required this.tipo,
    required this.id,
    this.numero,
    this.fecha,
    this.formaPago,
    required this.monto,
    required this.moneda,
    required this.retenido,
    this.referencia,
    this.banco,
    this.cliente,
    this.usuario,
    this.observacion,
    this.documentos,
  });

  factory CobroGerencia.fromJson(Map<String, dynamic> j) => CobroGerencia(
        tipo: _str(j['tipo']) ?? 'RECIBO',
        id: _int(j['id']),
        numero: _str(j['numero']),
        fecha: parseDateOrNull(j['fecha']),
        formaPago: _str(j['forma_pago']),
        monto: parseDouble(j['monto']),
        moneda: monedaDeCodigo(_str(j['moneda_codigo']), j['moneda_decimales']),
        retenido: parseDouble(j['total_retenido']),
        referencia: _str(j['referencia']),
        banco: _str(j['banco']),
        cliente: _str(j['cliente']),
        usuario: _str(j['usuario']),
        observacion: _str(j['observacion']),
        documentos: _str(j['documentos']),
      );

  final String tipo;
  final int id;
  final String? numero;
  final DateTime? fecha;
  final String? formaPago;
  final double monto;
  final MonedaFmt moneda;
  final double retenido;
  final String? referencia;
  final String? banco;
  final String? cliente;
  final String? usuario;
  final String? observacion;
  final String? documentos;
}

class CobrosPagina {
  CobrosPagina({required this.items, required this.totalGs});

  factory CobrosPagina.fromJson(Map<String, dynamic> j) => CobrosPagina(
        items: _lista(j['items']).map(CobroGerencia.fromJson).toList(),
        totalGs: parseDouble(j['total_gs']),
      );

  final List<CobroGerencia> items;
  final double totalGs;
}
