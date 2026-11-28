import '../../../core/utils/parsing.dart';

/// Modelos de Gerencia · Personal — espejo de `serie_personal_30d` del área
/// rrhh y de `GET /gerencia/app/personal/trabajadores*`
/// (`gerencia_app_personal.py`).

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int _int(dynamic v) {
  if (v is num) return v.toInt();
  return double.tryParse(v?.toString() ?? '')?.toInt() ?? 0;
}

List<Map<String, dynamic>> _lista(dynamic v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

List<String> _nombres(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : const [];

/// Un día de la serie: activos + quiénes estuvieron de vacaciones o ausentes.
class PersonalDia {
  PersonalDia({required this.fecha, required this.activos, required this.vacaciones, required this.ausentes});

  factory PersonalDia.fromJson(Map<String, dynamic> j) => PersonalDia(
        fecha: parseDateOrNull(j['fecha']) ?? DateTime.now(),
        activos: _int(j['valor']),
        vacaciones: _nombres(j['vacaciones']),
        ausentes: _nombres(j['ausentes']),
      );

  final DateTime fecha;
  final int activos;
  final List<String> vacaciones;
  final List<String> ausentes;

  int get fuera => vacaciones.length + ausentes.length;
}

class PersonalSerie {
  PersonalSerie(this.dias);

  factory PersonalSerie.fromJson(Map<String, dynamic> j) =>
      PersonalSerie(_lista(j['puntos']).map(PersonalDia.fromJson).toList());

  final List<PersonalDia> dias;

  int get diasConAusencias => dias.where((d) => d.fuera > 0).length;
}

class TrabajadorGerencia {
  TrabajadorGerencia({
    required this.id,
    required this.nombre,
    required this.activo,
    this.email,
    this.cedula,
    this.telefono,
    this.fechaIngreso,
    this.fechaNacimiento,
    this.cargo,
    this.departamento,
    this.jefe,
    this.estadoHoy,
    this.estadoHasta,
  });

  factory TrabajadorGerencia.fromJson(Map<String, dynamic> j) => TrabajadorGerencia(
        id: _int(j['id_usuario']),
        nombre: _str(j['nombre']) ?? 'Trabajador',
        activo: j['activo'] == true || j['activo'] == 1,
        email: _str(j['email']),
        cedula: _str(j['cedula']),
        telefono: _str(j['telefono']),
        fechaIngreso: parseDateOrNull(j['fecha_ingreso']),
        fechaNacimiento: parseDateOrNull(j['fecha_nacimiento']),
        cargo: _str(j['cargo']),
        departamento: _str(j['departamento']),
        jefe: _str(j['jefe']),
        estadoHoy: _str(j['estado_hoy']),
        estadoHasta: parseDateOrNull(j['estado_hasta']),
      );

  final int id;
  final String nombre;
  final bool activo;
  final String? email;
  final String? cedula;
  final String? telefono;
  final DateTime? fechaIngreso;
  final DateTime? fechaNacimiento;
  final String? cargo;
  final String? departamento;
  final String? jefe;

  /// null (trabajando normal) | VACACIONES | AUSENTE | BAJA.
  final String? estadoHoy;
  final DateTime? estadoHasta;
}

/// Opción de filtro (departamento / cargo) con cantidad de activos.
typedef OpcionConteo = ({int id, String nombre, int cantidad});

class TrabajadoresPagina {
  TrabajadoresPagina({
    required this.items,
    required this.departamentos,
    required this.cargos,
    required this.vacacionesHoy,
    required this.ausentesHoy,
  });

  factory TrabajadoresPagina.fromJson(Map<String, dynamic> j) {
    OpcionConteo op(Map<String, dynamic> m) =>
        (id: _int(m['id']), nombre: _str(m['nombre']) ?? '—', cantidad: _int(m['cantidad']));
    final conteo = (j['conteo'] as Map<String, dynamic>?) ?? const {};
    return TrabajadoresPagina(
      items: _lista(j['items']).map(TrabajadorGerencia.fromJson).toList(),
      departamentos: _lista(j['departamentos']).map(op).toList(),
      cargos: _lista(j['cargos']).map(op).toList(),
      vacacionesHoy: _int(conteo['vacaciones_hoy']),
      ausentesHoy: _int(conteo['ausentes_hoy']),
    );
  }

  final List<TrabajadorGerencia> items;
  final List<OpcionConteo> departamentos;
  final List<OpcionConteo> cargos;
  final int vacacionesHoy;
  final int ausentesHoy;
}

class TrabajadorDetalle {
  TrabajadorDetalle({required this.vacaciones, required this.novedades, this.baja});

  factory TrabajadorDetalle.fromJson(Map<String, dynamic> j) => TrabajadorDetalle(
        vacaciones: _lista(j['vacaciones']),
        novedades: _lista(j['novedades']),
        baja: j['baja'] is Map<String, dynamic> ? j['baja'] as Map<String, dynamic> : null,
      );

  /// fecha_desde, fecha_hasta, comentario.
  final List<Map<String, dynamic>> vacaciones;

  /// tipo, estado, fecha_desde, fecha_hasta, hora_desde, hora_hasta, motivo.
  final List<Map<String, dynamic>> novedades;

  /// fecha_baja, motivo (si está dado de baja).
  final Map<String, dynamic>? baja;
}
