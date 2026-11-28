import '../../../core/utils/parsing.dart';
import 'gerencia_models.dart';

/// Áreas del hub de Gerencia — espejo de `GET /gerencia/app/hub` y
/// `GET /gerencia/app/areas/{area}` (`gerencia_app_areas.py`).
enum GerenciaArea {
  ventas('ventas', 'Ventas'),
  compras('compras', 'Compras'),
  rrhh('rrhh', 'Personal'),
  deposito('deposito', 'Depósito'),
  mantenimiento('mantenimiento', 'Mantenimiento'),
  administracion('administracion', 'Administración');

  const GerenciaArea(this.clave, this.titulo);

  final String clave;
  final String titulo;

  static GerenciaArea? desde(String clave) {
    for (final a in values) {
      if (a.clave == clave) return a;
    }
    return null;
  }
}

class AreaKpi {
  AreaKpi({required this.clave, required this.etiqueta, required this.valor});

  factory AreaKpi.fromJson(Map<String, dynamic> j) => AreaKpi(
    clave: j['clave']?.toString() ?? '',
    etiqueta: j['etiqueta']?.toString() ?? '',
    valor: parseDouble(j['valor']),
  );

  final String clave;
  final String etiqueta;
  final double valor;

  String get texto => formatNumeroPy(valor, maxDecimales: 0);
}

class AreaSerie {
  AreaSerie({
    required this.titulo,
    required this.etiquetas,
    required this.valores,
    this.facturados,
    this.totalMonto,
    this.facturadoMonto,
    this.porcentajeFacturado,
  });

  factory AreaSerie.fromJson(Map<String, dynamic> j) {
    final puntos = (j['puntos'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    return AreaSerie(
      titulo: j['titulo']?.toString() ?? '',
      etiquetas: puntos.map((p) => p['etiqueta']?.toString() ?? '').toList(),
      valores: puntos.map((p) => parseDouble(p['valor'])).toList(),
      // Solo la serie de Ventas trae la porción facturada de cada día.
      facturados: puntos.any((p) => p.containsKey('facturado'))
          ? puntos.map((p) => parseDouble(p['facturado'])).toList()
          : null,
      totalMonto: parseDoubleOrNull(j['total']),
      facturadoMonto: parseDoubleOrNull(j['facturado']),
      porcentajeFacturado: parseDoubleOrNull(j['porcentaje_facturado']),
    );
  }

  /// Parte de cada barra ya facturada (misma longitud que [valores]).
  final List<double>? facturados;
  final double? totalMonto;
  final double? facturadoMonto;
  final double? porcentajeFacturado;

  final String titulo;
  final List<String> etiquetas;
  final List<double> valores;

  double get total => valores.fold(0, (a, b) => a + b);
}

class AreaTarjeta {
  AreaTarjeta({required this.kpis, required this.serie, this.serieDias});

  factory AreaTarjeta.fromJson(Map<String, dynamic> j) => AreaTarjeta(
    kpis: (j['kpis'] as List? ?? const []).whereType<Map<String, dynamic>>().map(AreaKpi.fromJson).toList(),
    serie: AreaSerie.fromJson(j['serie'] as Map<String, dynamic>? ?? const {}),
    serieDias: j['serie_dias'] is Map<String, dynamic> ? AreaSerie.fromJson(j['serie_dias'] as Map<String, dynamic>) : null,
  );

  final List<AreaKpi> kpis;
  final AreaSerie serie;

  /// Serie diaria corta para la tarjeta del hub (Compras: OC por día, 7 días).
  final AreaSerie? serieDias;

  AreaKpi? kpi(String clave) {
    for (final k in kpis) {
      if (k.clave == clave) return k;
    }
    return null;
  }
}

class GerenciaHub {
  GerenciaHub(this.areas);

  factory GerenciaHub.fromJson(Map<String, dynamic> j) {
    final m = j['areas'] as Map<String, dynamic>? ?? const {};
    return GerenciaHub({
      for (final e in m.entries)
        if (GerenciaArea.desde(e.key) != null) GerenciaArea.desde(e.key)!: AreaTarjeta.fromJson(e.value as Map<String, dynamic>),
    });
  }

  final Map<GerenciaArea, AreaTarjeta> areas;
}

/// Portada de un área: kpis + serie + listas propias (crudas, cada pantalla
/// toma lo suyo). Ventas trae además el `resumen` del Inicio anterior.
class AreaDetalle {
  AreaDetalle({required this.tarjeta, required this.raw});

  factory AreaDetalle.fromJson(Map<String, dynamic> j) => AreaDetalle(tarjeta: AreaTarjeta.fromJson(j), raw: j);

  final AreaTarjeta tarjeta;
  final Map<String, dynamic> raw;

  List<Map<String, dynamic>> lista(String clave) =>
      (raw[clave] as List? ?? const []).whereType<Map<String, dynamic>>().toList();

  GerenciaResumen? get resumenVentas {
    final r = raw['resumen'];
    return r is Map<String, dynamic> ? GerenciaResumen.fromJson(r) : null;
  }
}
