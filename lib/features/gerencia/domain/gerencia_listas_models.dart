import '../../../core/utils/parsing.dart';
import 'gerencia_models.dart' show MonedaFmt;

/// Listas de precio para Gerencia — espejo de `GET /gerencia/app/listas-precio`
/// y `/listas-precio/{id}` (`gerencia_app_listas.py`).

/// VIGENTE | POR_VENCER (vence en ≤ 7 días) | VENCIDA | INACTIVA.
class ListaPrecioResumen {
  ListaPrecioResumen({
    required this.idLista,
    required this.nombre,
    required this.vigencia,
    this.fechaInicio,
    this.fechaFin,
    this.clienteNombre,
    this.numeroPresupuesto,
    required this.moneda,
    required this.cantidadItems,
    required this.clientesAsignados,
    required this.precioIncluyeIva,
    required this.actualizacionAutomatica,
    required this.esBase,
  });

  factory ListaPrecioResumen.fromJson(Map<String, dynamic> j) => ListaPrecioResumen(
    idLista: (j['id_lista'] as num).toInt(),
    nombre: j['nombre']?.toString() ?? '',
    vigencia: j['vigencia']?.toString() ?? '',
    fechaInicio: parseDateOrNull(j['fecha_inicio']),
    fechaFin: parseDateOrNull(j['fecha_fin']),
    clienteNombre: j['cliente_nombre']?.toString(),
    numeroPresupuesto: j['numero_presupuesto']?.toString(),
    moneda: MonedaFmt.desde(j['moneda_simbolo'], j['moneda_decimales']),
    cantidadItems: (j['cantidad_items'] as num?)?.toInt() ?? 0,
    clientesAsignados: (j['clientes_asignados'] as num?)?.toInt() ?? 0,
    precioIncluyeIva: j['precio_incluye_iva'] == true,
    actualizacionAutomatica: j['actualizacion_automatica'] == true,
    esBase: j['es_base'] == true,
  );

  final int idLista;
  final String nombre;
  final String vigencia;
  final DateTime? fechaInicio;
  final DateTime? fechaFin;
  final String? clienteNombre;
  final String? numeroPresupuesto;
  final MonedaFmt moneda;
  final int cantidadItems;
  final int clientesAsignados;
  final bool precioIncluyeIva;
  final bool actualizacionAutomatica;
  final bool esBase;
}

class ListasPrecioPagina {
  ListasPrecioPagina({required this.items, required this.porVigencia});

  factory ListasPrecioPagina.fromJson(Map<String, dynamic> j) => ListasPrecioPagina(
    items: (j['items'] as List? ?? const []).whereType<Map<String, dynamic>>().map(ListaPrecioResumen.fromJson).toList(),
    porVigencia: (j['por_vigencia'] as Map<String, dynamic>? ?? const {}).map((k, v) => MapEntry(k, (v as num).toInt())),
  );

  final List<ListaPrecioResumen> items;
  final Map<String, int> porVigencia;
}

class ListaPrecioItem {
  ListaPrecioItem({
    required this.idProducto,
    required this.producto,
    this.codigo,
    this.unidad,
    required this.precio,
    this.ultimoCosto,
    this.ultimoCostoFecha,
    this.ultimoCostoProveedor,
    this.margen,
  });

  factory ListaPrecioItem.fromJson(Map<String, dynamic> j) => ListaPrecioItem(
    idProducto: (j['id_producto'] as num).toInt(),
    producto: j['producto_nombre']?.toString() ?? '',
    codigo: j['codigo_interno']?.toString(),
    unidad: j['unidad_simbolo']?.toString(),
    precio: parseDouble(j['precio']),
    ultimoCosto: parseDoubleOrNull(j['ultimo_costo']),
    ultimoCostoFecha: parseDateOrNull(j['ultimo_costo_fecha']),
    ultimoCostoProveedor: j['ultimo_costo_proveedor']?.toString(),
    margen: parseDoubleOrNull(j['margen_porcentaje']),
  );

  final int idProducto;
  final String producto;
  final String? codigo;
  final String? unidad;
  final double precio;

  /// Precio unitario de la última OC aprobada/cerrada del producto, tal cual
  /// (puede venir con o sin IVA según la OC).
  final double? ultimoCosto;
  final DateTime? ultimoCostoFecha;
  final String? ultimoCostoProveedor;

  /// Margen % comparando ambos sin IVA; null si no hay costo o la unidad de
  /// la OC no coincide con la de la lista.
  final double? margen;
}

class ListaPrecioDetalle {
  ListaPrecioDetalle({required this.lista, required this.items, this.margenPromedio, required this.itemsBajoCosto});

  factory ListaPrecioDetalle.fromJson(Map<String, dynamic> j) => ListaPrecioDetalle(
    lista: ListaPrecioResumen.fromJson(j['lista'] as Map<String, dynamic>),
    items: (j['items'] as List? ?? const []).whereType<Map<String, dynamic>>().map(ListaPrecioItem.fromJson).toList(),
    margenPromedio: parseDoubleOrNull(j['margen_promedio']),
    itemsBajoCosto: (j['items_bajo_costo'] as num?)?.toInt() ?? 0,
  );

  final ListaPrecioResumen lista;
  final List<ListaPrecioItem> items;
  final double? margenPromedio;
  final int itemsBajoCosto;
}
