import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_personal_models.dart';
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/filtros_beige.dart';
import 'widgets/pedido_comun.dart';
import 'widgets/personal_card.dart';

const _ambarTexto = Color(0xFFB45309);
const _rosaTexto = Color(0xFFBE123C);

/// Gerencia · Personal (`/gerencia/rrhh`), mismo esquema que Gerencia ·
/// Compras en violeta:
///   1. Tarjeta con trabajadores activos por día (30 días) y quiénes
///      estuvieron de vacaciones o ausentes; tocar un día muestra los nombres.
///   2. Lista de trabajadores con buscador y filtros Estado · Departamento ·
///      Cargo; cada uno abre su ficha en una hoja.
class GerenciaPersonalScreen extends ConsumerStatefulWidget {
  const GerenciaPersonalScreen({super.key});

  @override
  ConsumerState<GerenciaPersonalScreen> createState() => _GerenciaPersonalScreenState();
}

class _GerenciaPersonalScreenState extends ConsumerState<GerenciaPersonalScreen> {
  int? _dia; // índice en la serie; null = hoy

  // Lista de trabajadores
  static const _estados = [
    ('ACTIVOS', 'Activos'),
    ('VACACIONES', 'De vacaciones hoy'),
    ('AUSENTES', 'Ausentes hoy'),
    ('BAJA', 'Dados de baja'),
  ];
  String _q = '';
  String _estado = 'ACTIVOS';
  OpcionConteo? _departamento;
  OpcionConteo? _cargo;
  TrabajadoresPagina? _pagina;
  bool _cargando = false;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final token = ++_token;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final p = await ref.read(gerenciaApiProvider).trabajadores(
            q: _q,
            estado: _estado,
            idDepartamento: _departamento?.id,
            idCargo: _cargo?.id,
          );
      if (!mounted || token != _token) return;
      setState(() => _pagina = p);
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted && token == _token) setState(() => _cargando = false);
    }
  }

  Future<void> _refrescar() async {
    ref.invalidate(gerenciaAreaProvider(GerenciaArea.rrhh));
    await Future.wait([
      ref.read(gerenciaAreaProvider(GerenciaArea.rrhh).future).then((_) {}, onError: (_) {}),
      _cargar(),
    ]);
  }

  Future<void> _elegirEstado() async {
    final v = await elegirOpcionBeige(
      context,
      titulo: 'Estado',
      opciones: _estados,
      seleccion: _estado == 'TODOS' ? null : _estado,
      todas: 'Todos (incluye bajas)',
    );
    if (v == null) return;
    final nuevo = v.isEmpty ? 'TODOS' : v;
    if (nuevo != _estado) {
      _estado = nuevo;
      _cargar();
    }
  }

  Future<void> _elegirDe(List<OpcionConteo> opciones, String titulo, OpcionConteo? actual, ValueChanged<OpcionConteo?> poner) async {
    if (opciones.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('No hay ${titulo.toLowerCase()}s cargados')));
      return;
    }
    final v = await elegirOpcionBeige(
      context,
      titulo: titulo,
      opciones: [for (final o in opciones) ('${o.id}', '${o.nombre}  (${o.cantidad})')],
      seleccion: actual == null ? null : '${actual.id}',
    );
    if (v == null) return;
    final elegido = v.isEmpty ? null : opciones.firstWhere((o) => '${o.id}' == v);
    if (elegido?.id != actual?.id) {
      poner(elegido);
      _cargar();
    }
  }

  String get _etiquetaEstado {
    if (_estado == 'TODOS') return 'Todos';
    for (final (v, l) in _estados) {
      if (v == _estado) return l;
    }
    return _estado;
  }

  @override
  Widget build(BuildContext context) {
    final area = ref.watch(gerenciaAreaProvider(GerenciaArea.rrhh));
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 0),
              sliver: const SliverToBoxAdapter(child: CabeceraBeige(rotulo: 'Gerencia', titulo: 'Personal')),
            ),
            refrescoInstagram(onRefresh: _refrescar),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 28 + pad.bottom),
              sliver: SliverList.list(
                children: [
                  ...area.when(
                    loading: () => const [
                      Padding(
                        padding: EdgeInsets.all(50),
                        child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                      ),
                    ],
                    error: (e, _) => [
                      VidrioClaro(
                        child: Column(
                          children: [
                            Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                            TextButton(
                              onPressed: () => ref.invalidate(gerenciaAreaProvider(GerenciaArea.rrhh)),
                              style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    data: (d) {
                      final serie = d.raw['serie_personal_30d'] is Map<String, dynamic>
                          ? PersonalSerie.fromJson(d.raw['serie_personal_30d'] as Map<String, dynamic>)
                          : PersonalSerie(const []);
                      final activos = d.tarjeta.kpi('activos')?.texto ?? '0';
                      final idx = serie.dias.isEmpty ? null : (_dia ?? serie.dias.length - 1).clamp(0, serie.dias.length - 1);
                      return [
                        PersonalSerieCard(
                          activos: activos,
                          serie: serie,
                          alto: 250,
                          diaElegido: _dia,
                          onDia: (i) => setState(() => _dia = i == serie.dias.length - 1 ? null : i),
                        ),
                        if (idx != null) ...[
                          const SizedBox(height: 12),
                          _DiaPanel(dia: serie.dias[idx], esHoy: idx == serie.dias.length - 1),
                        ],
                      ];
                    },
                  ),
                  RotuloBeige('TRABAJADORES', trailing: _pagina == null ? null : '${_pagina!.items.length}'),
                  BuscadorBeige(
                    hint: 'Nombre, cédula o cargo',
                    onChanged: (v) {
                      _q = v;
                      _cargar();
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FiltroPastilla(
                        icono: Icons.toggle_on_outlined,
                        etiqueta: 'Estado',
                        valor: _estado == 'ACTIVOS' ? null : _etiquetaEstado,
                        onTap: _elegirEstado,
                        onQuitar: () {
                          _estado = 'ACTIVOS';
                          _cargar();
                        },
                      ),
                      FiltroPastilla(
                        icono: Icons.apartment_rounded,
                        etiqueta: 'Departamento',
                        valor: _departamento?.nombre,
                        onTap: () => _elegirDe(_pagina?.departamentos ?? const [], 'Departamento', _departamento,
                            (v) => _departamento = v),
                        onQuitar: () {
                          _departamento = null;
                          _cargar();
                        },
                      ),
                      FiltroPastilla(
                        icono: Icons.badge_outlined,
                        etiqueta: 'Cargo',
                        valor: _cargo?.nombre,
                        onTap: () => _elegirDe(_pagina?.cargos ?? const [], 'Cargo', _cargo, (v) => _cargo = v),
                        onQuitar: () {
                          _cargo = null;
                          _cargar();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_cargando && _pagina == null)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media)),
                    )
                  else if (_error != null)
                    VidrioClaro(
                      child: Column(
                        children: [
                          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                          TextButton(
                            onPressed: _cargar,
                            style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  else if (_pagina != null && _pagina!.items.isEmpty)
                    const VacioBeige(Icons.person_search_outlined, 'No hay trabajadores con ese filtro')
                  else if (_pagina != null)
                    for (final t in _pagina!.items) ...[
                      _TrabajadorCard(t: t),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Qué pasó el día elegido en el gráfico: activos y quiénes faltaron.
class _DiaPanel extends StatelessWidget {
  const _DiaPanel({required this.dia, required this.esHoy});

  final PersonalDia dia;
  final bool esHoy;

  @override
  Widget build(BuildContext context) {
    const semana = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
    final f = dia.fecha;
    final titulo = '${esHoy ? 'Hoy' : semana[f.weekday - 1][0].toUpperCase() + semana[f.weekday - 1].substring(1)} '
        '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}';

    Widget grupo(String etiqueta, Color punto, Color texto, List<String> nombres) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: punto, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 6),
                  Text('$etiqueta · ${nombres.length}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: texto)),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final n in nombres)
                    Container(
                      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                      decoration: BoxDecoration(
                        color: punto.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AvatarCliente(nombre: n, size: 22),
                          const SizedBox(width: 6),
                          Text(n, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        );

    return VidrioClaro(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
              ),
              Text('${dia.activos} activos', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.media)),
            ],
          ),
          if (dia.fuera == 0)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, size: 16, color: verdeOk),
                  SizedBox(width: 6),
                  Text('Sin vacaciones ni ausencias', style: TextStyle(fontSize: 12.5, color: Tinta.media)),
                ],
              ),
            ),
          if (dia.vacaciones.isNotEmpty) grupo('De vacaciones', colorVacaciones, _ambarTexto, dia.vacaciones),
          if (dia.ausentes.isNotEmpty) grupo('Ausentes', colorAusentes, _rosaTexto, dia.ausentes),
        ],
      ),
    );
  }
}

class _TrabajadorCard extends StatelessWidget {
  const _TrabajadorCard({required this.t});

  final TrabajadorGerencia t;

  @override
  Widget build(BuildContext context) {
    final sub = [?t.cargo, ?t.departamento].join(' · ');
    return Opacity(
      opacity: t.activo ? 1 : 0.6,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        onTap: () => mostrarFichaTrabajador(context, t),
        child: Row(
          children: [
            AvatarCliente(nombre: t.nombre),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                  Text(sub.isEmpty ? 'Sin cargo asignado' : sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sub.isEmpty ? Tinta.suave : Tinta.media)),
                ],
              ),
            ),
            if (t.estadoHoy != null) ...[const SizedBox(width: 6), _EstadoHoyChip(t: t)],
            const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
          ],
        ),
      ),
    );
  }
}

class _EstadoHoyChip extends StatelessWidget {
  const _EstadoHoyChip({required this.t});

  final TrabajadorGerencia t;

  @override
  Widget build(BuildContext context) {
    final (fondo, texto, etiqueta) = switch (t.estadoHoy) {
      'VACACIONES' => (colorVacaciones, _ambarTexto, 'Vacaciones'),
      'AUSENTE' => (colorAusentes, _rosaTexto, 'Ausente'),
      _ => (Tinta.borde, Tinta.media, 'De baja'),
    };
    final hasta = t.estadoHasta == null ? '' : ' al ${fechaPastilla(t.estadoHasta!)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fondo.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(999)),
      child: Text('$etiqueta$hasta', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: texto)),
    );
  }
}

/// Ficha corta del trabajador en una hoja beige: datos + últimas vacaciones
/// y novedades (se cargan al abrir).
Future<void> mostrarFichaTrabajador(BuildContext context, TrabajadorGerencia t) {
  final hoy = DateTime.now();
  String? antiguedad;
  if (t.fechaIngreso != null) {
    final meses = (hoy.year - t.fechaIngreso!.year) * 12 + hoy.month - t.fechaIngreso!.month - (hoy.day < t.fechaIngreso!.day ? 1 : 0);
    antiguedad = meses < 1
        ? 'menos de un mes'
        : meses < 12
            ? '$meses ${meses == 1 ? 'mes' : 'meses'}'
            : '${meses ~/ 12} ${meses ~/ 12 == 1 ? 'año' : 'años'}${meses % 12 > 0 ? ' y ${meses % 12} m' : ''}';
  }
  final sub = [?t.cargo, ?t.departamento].join(' · ');
  return mostrarHojaBeige(
    context,
    titulo: t.nombre,
    subtitulo: sub.isEmpty ? null : sub,
    hijos: [
      GrillaDatos(
        datos: [
          DatoPrincipal(
            icono: Icons.event_available_outlined,
            etiqueta: 'Ingreso',
            valor: t.fechaIngreso == null ? 'Sin cargar' : fFecha(t.fechaIngreso),
            detalle: antiguedad,
            color: t.fechaIngreso == null ? Tinta.suave : null,
          ),
          DatoPrincipal(
            icono: Icons.supervisor_account_outlined,
            etiqueta: 'Jefe directo',
            valor: t.jefe ?? 'Sin asignar',
            color: t.jefe == null ? Tinta.suave : null,
          ),
          DatoPrincipal(
            icono: Icons.today_outlined,
            etiqueta: 'Hoy',
            valor: switch (t.estadoHoy) {
              'VACACIONES' => 'De vacaciones',
              'AUSENTE' => 'Ausente',
              'BAJA' => 'Dado de baja',
              _ => 'Activo',
            },
            detalle: t.estadoHasta == null ? null : 'hasta ${fFecha(t.estadoHasta)}',
            color: switch (t.estadoHoy) {
              'VACACIONES' => _ambarTexto,
              'AUSENTE' => _rosaTexto,
              'BAJA' => Tinta.suave,
              _ => verdeOk,
            },
          ),
          DatoPrincipal(
            icono: Icons.badge_outlined,
            etiqueta: 'Cédula',
            valor: t.cedula ?? 'Sin cargar',
            color: t.cedula == null ? Tinta.suave : null,
          ),
        ],
      ),
      const RotuloBeige('Contacto'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            FilaTecnica('Teléfono', t.telefono ?? '—'),
            FilaTecnica('Email', t.email ?? '—'),
            if (t.fechaNacimiento != null) FilaTecnica('Nacimiento', fFecha(t.fechaNacimiento)),
          ],
        ),
      ),
      _HistorialTrabajador(id: t.id),
    ],
  );
}

class _HistorialTrabajador extends ConsumerWidget {
  const _HistorialTrabajador({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaTrabajadorProvider(id));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CupertinoActivityIndicator(radius: 11, color: Tinta.media)),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(describeError(e), style: const TextStyle(color: Tinta.media)),
      ),
      data: (d) {
        String rango(dynamic a, dynamic b) {
          final da = DateTime.tryParse('$a');
          final db = DateTime.tryParse('$b');
          if (da == null) return '—';
          if (db == null || db == da) return fFecha(da);
          return '${fechaPastilla(da)} al ${fechaPastilla(db)}';
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d.baja != null) ...[
              const RotuloBeige('Baja'),
              VidrioClaro(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    FilaTecnica('Fecha', fFecha(DateTime.tryParse('${d.baja!['fecha_baja']}'))),
                    FilaTecnica('Motivo', d.baja!['motivo']?.toString() ?? '—'),
                  ],
                ),
              ),
            ],
            const RotuloBeige('Vacaciones'),
            if (d.vacaciones.isEmpty)
              const VacioBeige(Icons.beach_access_outlined, 'Sin vacaciones registradas')
            else
              VidrioClaro(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    for (final v in d.vacaciones)
                      FilaTecnica(rango(v['fecha_desde'], v['fecha_hasta']), v['comentario']?.toString() ?? ''),
                  ],
                ),
              ),
            const RotuloBeige('Novedades'),
            if (d.novedades.isEmpty)
              const VacioBeige(Icons.event_note_outlined, 'Sin ausencias ni llegadas tardías')
            else
              VidrioClaro(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: Column(
                  children: [
                    for (final (i, n) in d.novedades.indexed) ...[
                      if (i > 0) const Divider(height: 1, color: Tinta.borde),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(etiquetaEstado('${n['tipo']}'),
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                                  Text(
                                    [
                                      rango(n['fecha_desde'], n['fecha_hasta']),
                                      if (n['hora_desde'] != null) '${n['hora_desde']}${n['hora_hasta'] != null ? '-${n['hora_hasta']}' : ''}',
                                      if (n['motivo'] != null && '${n['motivo']}'.isNotEmpty) '${n['motivo']}',
                                    ].join(' · '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                                  ),
                                ],
                              ),
                            ),
                            EstadoChip('${n['estado']}', compacto: true),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
