import '../../../core/utils/parsing.dart';

/// Modelos del módulo Gerencia — espejo de `GET /gerencia/app/*`
/// (`new21-3/back-app/endpoints/modules/gerencia/app/gerencia_app_ver.py`).
/// Los montos llegan como `Decimal` serializado como string: siempre pasar
/// por `parseDouble`.

String? _str(dynamic v) => v?.toString();

Map<String, dynamic> _map(dynamic v) => v is Map<String, dynamic> ? v : const {};

List<Map<String, dynamic>> _lista(dynamic v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// Moneda mínima para formatear un monto. Si el backend no la resuelve
/// (subpedido sin lista de precio), se asume guaraníes.
class MonedaFmt {
  const MonedaFmt({this.simbolo, this.decimales = 0});

  factory MonedaFmt.desde(dynamic simbolo, dynamic decimales) =>
      MonedaFmt(simbolo: _str(simbolo), decimales: (decimales as num?)?.toInt() ?? 0);

  final String? simbolo;
  final int decimales;

  static const gs = MonedaFmt(simbolo: '₲');

  String formatear(double valor) {
    final s = (simbolo == null || simbolo!.isEmpty) ? '₲' : simbolo!;
    return '$s ${formatNumeroPy(valor, maxDecimales: decimales)}';
  }
}

// ───────────────────────── Resumen ─────────────────────────

class GerenciaResumen {
  GerenciaResumen({
    required this.presupuestosPorEstado,
    required this.pedidosMes,
    required this.subpedidosEnCurso,
    required this.subpedidosPendFacturar,
    required this.subpedidosPorEstado,
    required this.ultimosPresupuestos,
    required this.seriePedidos,
    required this.pedidos30d,
    required this.pedidos30dAnteriores,
    required this.atrasadosTotal,
    required this.atrasados,
  });

  factory GerenciaResumen.fromJson(Map<String, dynamic> j) => GerenciaResumen(
    presupuestosPorEstado: _map(j['presupuestos_por_estado']).map((k, v) => MapEntry(k, (v as num).toInt())),
    pedidosMes: (j['pedidos_mes'] as num?)?.toInt() ?? 0,
    subpedidosEnCurso: (j['subpedidos_en_curso'] as num?)?.toInt() ?? 0,
    subpedidosPendFacturar: (j['subpedidos_pend_facturar'] as num?)?.toInt() ?? 0,
    subpedidosPorEstado: _map(j['subpedidos_por_estado']).map((k, v) => MapEntry(k, (v as num).toInt())),
    ultimosPresupuestos: _lista(j['ultimos_presupuestos']).map(PresupuestoResumen.fromJson).toList(),
    seriePedidos: _lista(j['serie_pedidos_30d'])
        .map((s) => (fecha: parseDateOrNull(s['fecha']) ?? DateTime(0), pedidos: (s['pedidos'] as num?)?.toInt() ?? 0))
        .toList(),
    pedidos30d: (j['pedidos_30d'] as num?)?.toInt() ?? 0,
    pedidos30dAnteriores: (j['pedidos_30d_anteriores'] as num?)?.toInt() ?? 0,
    atrasadosTotal: (j['atrasados_total'] as num?)?.toInt() ?? 0,
    atrasados: _lista(j['atrasados'])
        .map(
          (a) => SubpedidoAtrasado(
            idPedido: (a['id_pedido'] as num).toInt(),
            idSubpedido: (a['id_pedido_subpedido'] as num).toInt(),
            codigoPedido: _str(a['codigo_pedido']) ?? '',
            cliente: _str(a['cliente_nombre']) ?? '',
            estado: _str(a['estado']) ?? '',
            eta: parseDateOrNull(a['eta']),
          ),
        )
        .toList(),
  );

  final List<({DateTime fecha, int pedidos})> seriePedidos;
  final int pedidos30d;
  final int pedidos30dAnteriores;
  final int atrasadosTotal;
  final List<SubpedidoAtrasado> atrasados;

  /// Subpedidos en curso agrupados en las 5 etapas del recorrido.
  List<(String, int)> get etapas {
    int n(List<String> estados) => estados.fold(0, (a, e) => a + (subpedidosPorEstado[e] ?? 0));
    return [
      ('Por iniciar', n(['BORRADOR', 'CONFIRMADO'])),
      ('Picking', n(['PICKING', 'EN_PROCESO'])),
      ('Control', n(['CONTROLADO'])),
      ('Carga', n(['EXPEDIDO', 'EN_CARGA'])),
      ('Entrega', n(['EN_ENTREGA'])),
    ];
  }

  /// Variación % de pedidos de los últimos 30 días contra los 30 anteriores.
  double? get variacion30d =>
      pedidos30dAnteriores == 0 ? null : (pedidos30d - pedidos30dAnteriores) / pedidos30dAnteriores * 100;

  final Map<String, int> presupuestosPorEstado;
  final int pedidosMes;
  final int subpedidosEnCurso;
  final int subpedidosPendFacturar;
  final Map<String, int> subpedidosPorEstado;
  final List<PresupuestoResumen> ultimosPresupuestos;
}

class SubpedidoAtrasado {
  SubpedidoAtrasado({
    required this.idPedido,
    required this.idSubpedido,
    required this.codigoPedido,
    required this.cliente,
    required this.estado,
    this.eta,
  });

  final int idPedido;
  final int idSubpedido;
  final String codigoPedido;
  final String cliente;
  final String estado;
  final DateTime? eta;
}

// ───────────────────────── Presupuestos ─────────────────────────

class PresupuestoResumen {
  PresupuestoResumen({
    required this.idPresupuesto,
    required this.numero,
    this.codigo,
    required this.estado,
    this.fechaEmision,
    this.fechaValidezFin,
    required this.totalMonto,
    required this.clienteNombre,
    this.vendedorNombre,
    required this.moneda,
    required this.cantidadItems,
  });

  factory PresupuestoResumen.fromJson(Map<String, dynamic> j) => PresupuestoResumen(
    idPresupuesto: (j['id_presupuesto'] as num).toInt(),
    numero: _str(j['numero_presupuesto']) ?? '#${j['id_presupuesto']}',
    codigo: _str(j['codigo']),
    estado: _str(j['estado']) ?? '',
    fechaEmision: parseDateOrNull(j['fecha_emision']),
    fechaValidezFin: parseDateOrNull(j['fecha_validez_fin']),
    totalMonto: parseDouble(j['total_monto']),
    clienteNombre: _str(j['cliente_nombre']) ?? '',
    vendedorNombre: _str(j['vendedor_nombre']),
    moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
    cantidadItems: (j['cantidad_items'] as num?)?.toInt() ?? 0,
  );

  final int idPresupuesto;
  final String numero;
  final String? codigo;
  final String estado;
  final DateTime? fechaEmision;
  final DateTime? fechaValidezFin;
  final double totalMonto;
  final String clienteNombre;
  final String? vendedorNombre;
  final MonedaFmt moneda;
  final int cantidadItems;
}

class PresupuestosPagina {
  PresupuestosPagina({required this.items, required this.porEstado});

  factory PresupuestosPagina.fromJson(Map<String, dynamic> j) => PresupuestosPagina(
    items: _lista(j['items']).map(PresupuestoResumen.fromJson).toList(),
    porEstado: _map(j['por_estado']).map((k, v) => MapEntry(k, (v as num).toInt())),
  );

  final List<PresupuestoResumen> items;
  final Map<String, int> porEstado;
}

class PresupuestoItem {
  PresupuestoItem({
    required this.descripcion,
    this.productoCliente,
    this.codigo,
    required this.cantidad,
    this.unidad,
    required this.precioUnitario,
    required this.totalMonto,
    this.precioCompra,
    this.seccion,
    this.observacion,
    this.raw = const {},
  });

  /// Ítem completo del backend (marca/unidad del cliente, IVA, descuentos,
  /// observación interna y de compra…), lo usa la hoja de detalle del ítem.
  final Map<String, dynamic> raw;

  factory PresupuestoItem.fromJson(Map<String, dynamic> j) => PresupuestoItem(
    descripcion: _str(j['producto_nombre']) ?? _str(j['producto_cliente']) ?? 'Sin producto',
    productoCliente: _str(j['producto_cliente']),
    codigo: _str(j['producto_codigo_interno']),
    cantidad: parseDouble(j['cantidad']),
    unidad: _str(j['unidad_simbolo']) ?? _str(j['unidad_cliente']),
    precioUnitario: parseDouble(j['precio_unitario']),
    totalMonto: parseDouble(j['total_monto']),
    precioCompra: parseDoubleOrNull(j['precio_compra']),
    seccion: _str(j['seccion']),
    observacion: _str(j['observacion']),
    raw: j,
  );

  final String descripcion;
  final String? productoCliente;
  final String? codigo;
  final double cantidad;
  final String? unidad;
  final double precioUnitario;
  final double totalMonto;
  final double? precioCompra;
  final String? seccion;
  final String? observacion;
}

class EventoHistoria {
  EventoHistoria({
    required this.titulo,
    this.detalle,
    this.usuario,
    this.fecha,
    this.categoria,
    this.tecnico = false,
    this.idSubpedido,
  });

  /// Subpedido al que pertenece el evento (null = del pedido en general).
  final int? idSubpedido;

  final String titulo;
  final String? detalle;
  final String? usuario;
  final DateTime? fecha;
  final String? categoria;
  final bool tecnico;
}

class PresupuestoDetalle {
  PresupuestoDetalle({
    required this.resumen,
    this.observacion,
    this.formaPago,
    this.diasCredito,
    required this.totalImpuestos,
    required this.totalDescuento,
    required this.precioIncluyeIva,
    this.idPedidoCreado,
    required this.items,
    required this.historia,
    this.raw = const {},
  });

  /// Cabecera completa del presupuesto tal como la manda el backend.
  final Map<String, dynamic> raw;

  factory PresupuestoDetalle.fromJson(Map<String, dynamic> j) {
    final p = _map(j['presupuesto']);
    return PresupuestoDetalle(
      resumen: PresupuestoResumen.fromJson({
        ...p,
        'cantidad_items': _lista(j['items']).length,
      }),
      observacion: _str(p['observacion']),
      formaPago: _str(p['forma_pago']),
      diasCredito: (p['dias_credito'] as num?)?.toInt(),
      totalImpuestos: parseDouble(p['total_impuestos']),
      totalDescuento: parseDouble(p['total_descuento']),
      precioIncluyeIva: p['precio_incluye_iva'] == 1 || p['precio_incluye_iva'] == true,
      idPedidoCreado: (p['id_pedido_creado'] as num?)?.toInt(),
      items: _lista(j['items']).map(PresupuestoItem.fromJson).toList(),
      raw: p,
      historia: _lista(j['historia'])
          .map(
            (h) => EventoHistoria(
              titulo: _tituloHistoriaPresupuesto(h),
              detalle: _str(h['descripcion']),
              usuario: _str(h['creado_por_username']),
              fecha: parseDateOrNull(h['creado_en']),
            ),
          )
          .toList(),
    );
  }

  final PresupuestoResumen resumen;
  final String? observacion;
  final String? formaPago;
  final int? diasCredito;
  final double totalImpuestos;
  final double totalDescuento;
  final bool precioIncluyeIva;
  final int? idPedidoCreado;
  final List<PresupuestoItem> items;
  final List<EventoHistoria> historia;

  /// Margen estimado sobre el precio de compra cargado en cada ítem (solo
  /// ítems con `precio_compra`). null si ningún ítem tiene costo.
  double? get totalCompra {
    final conCosto = items.where((i) => (i.precioCompra ?? 0) > 0).toList();
    if (conCosto.isEmpty) return null;
    return conCosto.fold<double>(0, (a, i) => a + i.cantidad * i.precioCompra!);
  }
}

String _tituloHistoriaPresupuesto(Map<String, dynamic> h) {
  final tipo = _str(h['tipo_evento']) ?? '';
  final nuevo = _str(h['estado_nuevo']);
  final anterior = _str(h['estado_anterior']);
  if (nuevo != null && nuevo.isNotEmpty && nuevo != anterior) return 'Estado → $nuevo';
  const titulos = {
    'CREACION': 'Presupuesto creado',
    'EDICION': 'Edición',
    'ITEM_AGREGADO': 'Ítem agregado',
    'ITEM_MODIFICADO': 'Ítem modificado',
    'ITEM_DESACTIVADO': 'Ítem quitado',
    'PEDIDO_CREADO': 'Pedido creado',
    'LISTA_CREADA': 'Lista de precio creada',
    'LISTA_PRECIO_CREADA': 'Lista de precio creada',
    'ENVIADO': 'Enviado al cliente',
    'APROBADO': 'Aprobado',
  };
  return titulos[tipo] ?? tipo.replaceAll('_', ' ').toLowerCase().replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase());
}

// ───────────────────────── Pedidos ─────────────────────────

class PedidoResumen {
  PedidoResumen({
    required this.idPedido,
    required this.codigo,
    required this.estado,
    this.creadoEn,
    this.eta,
    required this.clienteNombre,
    this.sucursalNombre,
    required this.cantidadSubpedidos,
    required this.estadosSubpedidos,
    required this.montoTotal,
    required this.moneda,
    required this.esSimplificado,
  });

  factory PedidoResumen.fromJson(Map<String, dynamic> j) => PedidoResumen(
    idPedido: (j['id_pedido'] as num).toInt(),
    codigo: _str(j['codigo_pedido']) ?? '#${j['id_pedido']}',
    estado: _str(j['estado']) ?? '',
    creadoEn: parseDateOrNull(j['creado_en']),
    eta: parseDateOrNull(j['eta']),
    clienteNombre: _str(j['cliente_nombre']) ?? '',
    sucursalNombre: _str(j['sucursal_nombre']),
    cantidadSubpedidos: (j['cantidad_subpedidos'] as num?)?.toInt() ?? 0,
    estadosSubpedidos: (j['estados_subpedidos'] as List? ?? const []).map((e) => e.toString()).toList(),
    montoTotal: parseDouble(j['monto_total']),
    moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
    esSimplificado: j['es_simplificado'] == true,
  );

  final int idPedido;
  final String codigo;
  final String estado;
  final DateTime? creadoEn;
  final DateTime? eta;
  final String clienteNombre;
  final String? sucursalNombre;
  final int cantidadSubpedidos;
  final List<String> estadosSubpedidos;
  final double montoTotal;
  final MonedaFmt moneda;
  final bool esSimplificado;
}

class HitoSubpedido {
  HitoSubpedido({required this.clave, required this.etiqueta, this.fecha, this.usuario, this.detalle});

  final String clave;
  final String etiqueta;
  final DateTime? fecha;
  final String? usuario;
  final String? detalle;

  bool get cumplido => fecha != null;
}

class PedidoItemLinea {
  PedidoItemLinea({
    required this.producto,
    this.codigo,
    this.productoCliente,
    required this.cantidad,
    this.unidad,
    required this.precioUnitario,
    required this.montoLinea,
    this.estado,
    required this.activo,
    required this.pickeado,
    required this.facturado,
    this.montoFacturado = 0,
    this.raw = const {},
  });

  /// Item completo tal como viene del backend (asignado, picks, control,
  /// carga, novedades, facturado, ediciones) — lo usa el modal de historial
  /// del ítem.
  final Map<String, dynamic> raw;

  /// Monto ya facturado de la línea (facturas no anuladas).
  final double montoFacturado;

  factory PedidoItemLinea.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumen']);
    return PedidoItemLinea(
      producto: _str(j['producto_nombre']) ?? _str(j['nombre_producto_cliente']) ?? 'Sin producto',
      codigo: _str(j['codigo_interno']),
      productoCliente: _str(j['nombre_producto_cliente']),
      cantidad: parseDouble(j['cantidad']),
      unidad: _str(j['unidad']),
      precioUnitario: parseDouble(j['precio_unitario']),
      montoLinea: parseDouble(j['monto_linea']),
      estado: _str(j['estado']),
      activo: j['activo'] != false,
      pickeado: parseDouble(r['pickeado']),
      facturado: parseDouble(r['facturado']),
      montoFacturado: parseDouble(r['monto_facturado']),
      raw: j,
    );
  }

  final String producto;
  final String? codigo;
  final String? productoCliente;
  final double cantidad;
  final String? unidad;
  final double precioUnitario;
  final double montoLinea;
  final String? estado;
  final bool activo;
  final double pickeado;
  final double facturado;
}

class SubpedidoDetalle {
  SubpedidoDetalle({
    required this.id,
    this.tipoNombre,
    required this.estado,
    required this.activo,
    required this.montoTotal,
    required this.moneda,
    this.eta,
    this.lugarEntrega,
    this.vehiculo,
    required this.hitos,
    required this.items,
  });

  static const _etiquetasHitos = [
    ('creado', 'Creado'),
    ('confirmado', 'Confirmado'),
    ('picking', 'Picking'),
    ('control', 'Control'),
    ('carga', 'Carga'),
    ('entrega', 'Entrega'),
    ('facturado', 'Facturado'),
  ];

  factory SubpedidoDetalle.fromJson(Map<String, dynamic> j) {
    final h = _map(j['hitos']);
    final m = _map(j['moneda']);
    return SubpedidoDetalle(
      id: (j['id_pedido_subpedido'] as num).toInt(),
      tipoNombre: _str(j['tipo_nombre']),
      estado: _str(j['estado']) ?? '',
      activo: j['activo'] != false,
      montoTotal: parseDouble(j['monto_total']),
      moneda: m.isEmpty ? MonedaFmt.gs : MonedaFmt.desde(m['simbolo'], m['decimales']),
      eta: parseDateOrNull(j['eta']),
      lugarEntrega: _str(j['lugar_entrega_nombre']),
      vehiculo: _str(j['vehiculo_nombre']),
      hitos: [
        for (final (clave, etiqueta) in _etiquetasHitos)
          () {
            final x = _map(h[clave]);
            return HitoSubpedido(
              clave: clave,
              etiqueta: etiqueta,
              fecha: parseDateOrNull(x['fecha']),
              usuario: _str(_map(x['usuario'])['nombre']),
              detalle: _str(x['detalle']),
            );
          }(),
      ],
      items: _lista(j['items']).map(PedidoItemLinea.fromJson).toList(),
    );
  }

  final int id;
  final String? tipoNombre;
  final String estado;
  final bool activo;
  final double montoTotal;
  final MonedaFmt moneda;
  final DateTime? eta;
  final String? lugarEntrega;
  final String? vehiculo;
  final List<HitoSubpedido> hitos;
  final List<PedidoItemLinea> items;
}

class DocumentoVenta {
  DocumentoVenta({
    required this.tipo,
    this.numero,
    required this.estado,
    this.fecha,
    required this.total,
    this.moneda,
    this.idsSubpedidos = const [],
  });

  final List<int> idsSubpedidos;

  factory DocumentoVenta.fromJson(Map<String, dynamic> j) => DocumentoVenta(
    tipo: _str(j['tipo_documento']) ?? '',
    numero: _str(j['numero_completo']),
    estado: _str(j['estado']) ?? '',
    fecha: parseDateOrNull(j['fecha_emision']) ?? parseDateOrNull(j['creado_en']),
    total: parseDouble(j['total_general']),
    moneda: _str(j['moneda_codigo']),
    idsSubpedidos: (j['ids_subpedidos'] as List? ?? const []).whereType<num>().map((n) => n.toInt()).toList(),
  );

  final String tipo;
  final String? numero;
  final String estado;
  final DateTime? fecha;
  final double total;
  final String? moneda;
}

class PedidoDetalle {
  PedidoDetalle({
    required this.idPedido,
    required this.codigo,
    required this.estado,
    required this.clienteNombre,
    this.sucursalNombre,
    this.lugarEntrega,
    this.eta,
    this.observaciones,
    this.creadoPor,
    this.creadoEn,
    this.vehiculoNombre,
    this.almacenNombre,
    this.ubicacionArmado,
    this.lugarEntregaDireccion,
    this.esSimplificado = false,
    this.notas = const [],
    required this.ocs,
    required this.subpedidos,
    required this.documentos,
    required this.timeline,
  });

  factory PedidoDetalle.fromJson(Map<String, dynamic> j) {
    final p = _map(j['pedido']);
    return PedidoDetalle(
      idPedido: (p['id_pedido'] as num).toInt(),
      codigo: _str(p['codigo_pedido']) ?? '',
      estado: _str(p['estado']) ?? '',
      clienteNombre: _str(p['cliente_nombre']) ?? '',
      sucursalNombre: _str(p['sucursal_nombre']),
      lugarEntrega: _str(p['lugar_entrega_nombre']),
      eta: parseDateOrNull(p['eta']),
      observaciones: _str(p['observaciones']),
      creadoPor: _str(_map(p['creado_por'])['nombre']),
      creadoEn: parseDateOrNull(p['creado_en']),
      vehiculoNombre: _str(p['vehiculo_nombre']),
      almacenNombre: _str(p['almacen_nombre']),
      ubicacionArmado: _str(p['ubicacion_armado_codigo']),
      lugarEntregaDireccion: _str(p['lugar_entrega_direccion']),
      esSimplificado: p['es_simplificado'] == true,
      notas: _lista(j['notas_adm'])
          .where((n) => n['activo'] != false)
          .map(
            (n) => EventoHistoria(
              titulo: _str(n['texto']) ?? '',
              usuario: _str(_map(n['usuario'])['nombre']),
              fecha: parseDateOrNull(n['fecha']),
            ),
          )
          .toList(),
      ocs: _lista(j['ocs']).where((o) => o['activo'] != false).map((o) => _str(o['numero_oc']) ?? '').where((s) => s.isNotEmpty).toList(),
      subpedidos: _lista(j['subpedidos']).map(SubpedidoDetalle.fromJson).toList(),
      documentos: _lista(j['documentos']).map(DocumentoVenta.fromJson).toList(),
      timeline: _lista(j['timeline'])
          .map(
            (e) => EventoHistoria(
              titulo: _str(e['titulo']) ?? '',
              detalle: _str(e['detalle']),
              usuario: _str(_map(e['usuario'])['nombre']),
              fecha: parseDateOrNull(e['fecha']),
              categoria: _str(e['categoria']),
              tecnico: e['tecnico'] == true,
              idSubpedido: (e['id_pedido_subpedido'] as num?)?.toInt(),
            ),
          )
          .toList()
        ..sort((a, b) => (b.fecha ?? DateTime(0)).compareTo(a.fecha ?? DateTime(0))),
    );
  }

  final int idPedido;
  final String codigo;
  final String estado;
  final String clienteNombre;
  final String? sucursalNombre;
  final String? lugarEntrega;
  final DateTime? eta;
  final String? observaciones;
  final String? creadoPor;
  final DateTime? creadoEn;
  final String? vehiculoNombre;
  final String? almacenNombre;
  final String? ubicacionArmado;
  final String? lugarEntregaDireccion;
  final bool esSimplificado;

  /// Notas administrativas del pedido (texto en `titulo`).
  final List<EventoHistoria> notas;
  final List<String> ocs;
  final List<SubpedidoDetalle> subpedidos;
  final List<DocumentoVenta> documentos;
  final List<EventoHistoria> timeline;
}

// ───────────────────────── Productos ─────────────────────────

class ProductoGerencia {
  ProductoGerencia({
    required this.idProducto,
    required this.codigo,
    this.sku,
    required this.nombre,
    required this.activo,
    this.categoria,
    this.marca,
    this.unidadSimbolo,
    required this.pesable,
    required this.stockTotal,
    this.fechaUltimaCompra,
  });

  factory ProductoGerencia.fromJson(Map<String, dynamic> j) => ProductoGerencia(
    idProducto: (j['id_producto'] as num).toInt(),
    codigo: _str(j['codigo_interno']) ?? '',
    sku: _str(j['sku']),
    nombre: _str(j['nombre']) ?? '',
    activo: j['activo'] != false,
    categoria: _str(j['categoria_nombre']),
    marca: _str(j['marca_nombre']),
    unidadSimbolo: _str(j['unidad_simbolo']),
    pesable: j['unidad_pesable'] == true,
    stockTotal: parseDouble(j['stock_total']),
    fechaUltimaCompra: parseDateOrNull(j['fecha_ultima_compra']),
  );

  final int idProducto;
  final String codigo;
  final String? sku;
  final String nombre;
  final bool activo;
  final String? categoria;
  final String? marca;
  final String? unidadSimbolo;
  final bool pesable;
  final double stockTotal;
  final DateTime? fechaUltimaCompra;

  String cant(double v) => '${formatCantidad(v, pesable: pesable)} ${unidadSimbolo ?? ''}'.trim();
}

class StockTotales {
  StockTotales({required this.total, required this.reservado, required this.disponible, this.ubicacionPreferida});

  factory StockTotales.fromJson(Map<String, dynamic> j) => StockTotales(
    total: parseDouble(j['stock_total']),
    reservado: parseDouble(j['stock_reservado']),
    disponible: parseDouble(j['stock_disponible']),
    ubicacionPreferida: _str(j['ubicacion_preferida_codigo']) ?? _str(j['ubicacion_automatica_codigo']),
  );

  final double total;
  final double reservado;
  final double disponible;
  final String? ubicacionPreferida;
}

class ProductoCabecera {
  ProductoCabecera({required this.producto, required this.stock});

  factory ProductoCabecera.fromJson(Map<String, dynamic> j) => ProductoCabecera(
    producto: ProductoGerencia.fromJson(_map(j['producto'])),
    stock: StockTotales.fromJson(_map(j['stock'])),
  );

  final ProductoGerencia producto;
  final StockTotales stock;
}

class CompraLinea {
  CompraLinea({
    required this.idOc,
    required this.ocCodigo,
    this.fecha,
    required this.estado,
    required this.proveedor,
    required this.moneda,
    this.unidad,
    required this.cantidad,
    required this.precioUnitario,
    required this.total,
  });

  factory CompraLinea.fromJson(Map<String, dynamic> j) => CompraLinea(
    idOc: (j['id_oc'] as num).toInt(),
    ocCodigo: _str(j['oc_codigo']) ?? '#${j['id_oc']}',
    fecha: parseDateOrNull(j['fecha_emision']),
    estado: _str(j['estado']) ?? '',
    proveedor: _str(j['proveedor_nombre']) ?? '',
    moneda: MonedaFmt(simbolo: _str(j['moneda_simbolo']), decimales: _str(j['moneda_codigo']) == 'PYG' ? 0 : 2),
    unidad: _str(j['unidad_simbolo']),
    cantidad: parseDouble(j['cantidad_solicitada']),
    precioUnitario: parseDouble(j['precio_unitario']),
    total: parseDouble(j['total_linea']),
  );

  final int idOc;
  final String ocCodigo;
  final DateTime? fecha;
  final String estado;
  final String proveedor;
  final MonedaFmt moneda;
  final String? unidad;
  final double cantidad;
  final double precioUnitario;
  final double total;
}

class CompraProveedorResumen {
  CompraProveedorResumen({
    required this.proveedor,
    required this.moneda,
    required this.cantidadCompras,
    required this.precioMin,
    required this.precioMax,
    required this.precioPromedio,
    required this.ultimoPrecio,
    this.fechaUltima,
  });

  factory CompraProveedorResumen.fromJson(Map<String, dynamic> j) => CompraProveedorResumen(
    proveedor: _str(j['proveedor_nombre']) ?? '',
    moneda: MonedaFmt(simbolo: _str(j['moneda_simbolo']), decimales: _str(j['moneda_codigo']) == 'PYG' ? 0 : 2),
    cantidadCompras: (j['cantidad_compras'] as num?)?.toInt() ?? 0,
    precioMin: parseDouble(j['precio_min']),
    precioMax: parseDouble(j['precio_max']),
    precioPromedio: parseDouble(j['precio_promedio']),
    ultimoPrecio: parseDouble(j['ultimo_precio']),
    fechaUltima: parseDateOrNull(j['fecha_ultima_compra']),
  );

  final String proveedor;
  final MonedaFmt moneda;
  final int cantidadCompras;
  final double precioMin;
  final double precioMax;
  final double precioPromedio;
  final double ultimoPrecio;
  final DateTime? fechaUltima;
}

class ProductoCompras {
  ProductoCompras({required this.items, required this.porProveedor});

  factory ProductoCompras.fromJson(Map<String, dynamic> j) => ProductoCompras(
    items: _lista(j['items']).map(CompraLinea.fromJson).toList(),
    porProveedor: _lista(j['resumen_por_proveedor']).map(CompraProveedorResumen.fromJson).toList(),
  );

  final List<CompraLinea> items;
  final List<CompraProveedorResumen> porProveedor;
}

class ExistenciaGerencia {
  ExistenciaGerencia({
    required this.ubicacionCodigo,
    this.ubicacionNombre,
    this.almacen,
    this.lote,
    this.vencimiento,
    required this.cantidad,
    required this.reservada,
    required this.costoUnitario,
  });

  factory ExistenciaGerencia.fromJson(Map<String, dynamic> j) => ExistenciaGerencia(
    ubicacionCodigo: _str(j['ubicacion_codigo']) ?? _str(j['ubicacion_nombre']) ?? '',
    ubicacionNombre: _str(j['ubicacion_nombre']),
    almacen: _str(j['almacen_nombre']),
    lote: _str(j['lote_interno']) ?? _str(j['lote_proveedor']),
    vencimiento: parseDateOrNull(j['fecha_vencimiento']),
    cantidad: parseDouble(j['cantidad']),
    reservada: parseDouble(j['cantidad_reservada_picking']),
    costoUnitario: parseDouble(j['costo_unitario']),
  );

  final String ubicacionCodigo;
  final String? ubicacionNombre;
  final String? almacen;
  final String? lote;
  final DateTime? vencimiento;
  final double cantidad;
  final double reservada;
  final double costoUnitario;
}

class ProductoStock {
  ProductoStock({required this.totales, required this.existencias, required this.valorCosto});

  factory ProductoStock.fromJson(Map<String, dynamic> j) => ProductoStock(
    totales: StockTotales.fromJson(_map(j['resumen'])),
    existencias: _lista(j['existencias']).map(ExistenciaGerencia.fromJson).toList(),
    valorCosto: parseDouble(j['valor_costo']),
  );

  final StockTotales totales;
  final List<ExistenciaGerencia> existencias;
  final double valorCosto;
}

class MovimientoGerencia {
  MovimientoGerencia({
    required this.id,
    required this.tipo,
    required this.sentido,
    required this.cantidad,
    this.observacion,
    this.fecha,
    this.lote,
    this.origen,
    this.destino,
    this.usuario,
  });

  factory MovimientoGerencia.fromJson(Map<String, dynamic> j) => MovimientoGerencia(
    id: (j['id_movimiento'] as num).toInt(),
    tipo: _str(j['tipo_movimiento']) ?? '',
    sentido: _str(j['sentido']) ?? 'INTERNO',
    cantidad: parseDouble(j['cantidad']),
    observacion: _str(j['observacion']),
    fecha: parseDateOrNull(j['creado_en']),
    lote: _str(j['lote_interno']) ?? _str(j['lote_proveedor']),
    origen: _str(j['ubicacion_origen_codigo']),
    destino: _str(j['ubicacion_destino_codigo']),
    usuario: _str(j['usuario_nombre']),
  );

  final int id;
  final String tipo;
  final String sentido;
  final double cantidad;
  final String? observacion;
  final DateTime? fecha;
  final String? lote;
  final String? origen;
  final String? destino;
  final String? usuario;
}

class MovimientosPagina {
  MovimientosPagina({required this.items, required this.totalEntradas, required this.totalSalidas, required this.tipos});

  factory MovimientosPagina.fromJson(Map<String, dynamic> j) => MovimientosPagina(
    items: _lista(j['items']).map(MovimientoGerencia.fromJson).toList(),
    totalEntradas: parseDouble(j['total_entradas']),
    totalSalidas: parseDouble(j['total_salidas']),
    tipos: _lista(j['por_tipo']).map((t) => _str(t['tipo_movimiento']) ?? '').where((t) => t.isNotEmpty).toList(),
  );

  final List<MovimientoGerencia> items;
  final double totalEntradas;
  final double totalSalidas;
  final List<String> tipos;
}

// ───────────────────────── Filtros de pedidos ─────────────────────────

/// Cliente para el filtro de Pedidos (`GET /gerencia/app/clientes`).
class ClienteFiltro {
  ClienteFiltro({required this.id, required this.nombre, this.razonSocial, required this.pedidos, required this.sucursales});

  factory ClienteFiltro.fromJson(Map<String, dynamic> j) => ClienteFiltro(
    id: (j['id_cliente'] as num).toInt(),
    nombre: _str(j['nombre']) ?? '',
    razonSocial: _str(j['razon_social']),
    pedidos: (j['pedidos'] as num?)?.toInt() ?? 0,
    sucursales: (j['sucursales'] as num?)?.toInt() ?? 0,
  );

  final int id;
  final String nombre;
  final String? razonSocial;
  final int pedidos;
  final int sucursales;
}

/// Sucursal de un cliente (`GET /gerencia/app/clientes/{id}/sucursales`).
class SucursalFiltro {
  SucursalFiltro({required this.id, required this.nombre, required this.activo, required this.pedidos});

  factory SucursalFiltro.fromJson(Map<String, dynamic> j) => SucursalFiltro(
    id: (j['id_sucursal'] as num).toInt(),
    nombre: _str(j['nombre']) ?? '',
    activo: j['activo'] != false,
    pedidos: (j['pedidos'] as num?)?.toInt() ?? 0,
  );

  final int id;
  final String nombre;
  final bool activo;
  final int pedidos;
}
