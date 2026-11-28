import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_models.dart';
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';

/// Gerencia · Presupuestos (`/gerencia/ventas/presupuestos`), estilo beige
/// (mismo lenguaje que Gerencia · Pedidos): cabecera fija con ⋮, buscador,
/// pastillas Cliente · Estado · Fecha, tirar para actualizar tipo Instagram
/// y tarjetas con las iniciales del cliente.
class PresupuestosTab extends ConsumerStatefulWidget {
  const PresupuestosTab({super.key});

  @override
  ConsumerState<PresupuestosTab> createState() => _PresupuestosTabState();
}

class _PresupuestosTabState extends ConsumerState<PresupuestosTab> {
  static const _pagina = 30;

  static const _estados = [
    ('BORRADOR', 'Borrador'),
    ('ENVIADA', 'Enviada'),
    ('APROBADA', 'Aprobada'),
    ('RECHAZADA', 'Rechazada'),
    ('VENCIDA', 'Vencida'),
    ('ANULADA', 'Anulada'),
  ];

  String _q = '';
  String? _estado;
  DateTimeRange? _rango;
  ClienteFiltro? _cliente;
  final List<PresupuestoResumen> _items = [];
  Map<String, int> _porEstado = const {};
  bool _cargando = false;
  bool _hayMas = true;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _cargar(reiniciar: true);
  }

  Future<PresupuestosPagina> _pedir({int offset = 0}) => ref.read(gerenciaApiProvider).presupuestos(
        q: _q,
        estado: _estado,
        idCliente: _cliente?.id,
        desde: _rango?.start,
        hasta: _rango?.end,
        limit: _pagina,
        offset: offset,
      );

  Future<void> _cargar({bool reiniciar = false}) async {
    final token = reiniciar ? ++_token : _token;
    setState(() {
      _cargando = true;
      _error = null;
      if (reiniciar) {
        _items.clear();
        _hayMas = true;
      }
    });
    try {
      final pag = await _pedir(offset: _items.length);
      if (!mounted || token != _token) return;
      setState(() {
        _items.addAll(pag.items);
        _porEstado = pag.porEstado;
        _hayMas = pag.items.length == _pagina;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted && token == _token) setState(() => _cargando = false);
    }
  }

  /// Tirar para actualizar: reemplaza la lista al llegar (no la vacía antes).
  Future<void> _refrescar() async {
    final token = ++_token;
    try {
      final pag = await _pedir();
      if (!mounted || token != _token) return;
      setState(() {
        _items
          ..clear()
          ..addAll(pag.items);
        _porEstado = pag.porEstado;
        _hayMas = pag.items.length == _pagina;
        _error = null;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    }
  }

  bool get _hayFiltros => _rango != null || _estado != null || _cliente != null;

  Future<void> _elegirCliente() async {
    final elegido = await showModalBottomSheet<ClienteFiltro>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SelectorCliente(seleccionado: _cliente),
    );
    if (elegido != null && elegido.id != _cliente?.id) {
      _cliente = elegido;
      _cargar(reiniciar: true);
    }
  }

  Future<void> _elegirFechas() async {
    final r = await elegirRangoBeige(context, inicial: _rango, titulo: 'Presupuestos emitidos entre');
    if (r != null) {
      _rango = r;
      _cargar(reiniciar: true);
    }
  }

  Future<void> _elegirEstado() async {
    final total = _porEstado.values.fold(0, (a, b) => a + b);
    final v = await elegirOpcionBeige(
      context,
      titulo: 'Estado del presupuesto',
      opciones: [for (final (e, l) in _estados) (e, '$l  (${_porEstado[e] ?? 0})')],
      seleccion: _estado,
      todas: 'Todos los estados  ($total)',
    );
    if (v == null) return;
    final nuevo = v.isEmpty ? null : v;
    if (nuevo != _estado) {
      _estado = nuevo;
      _cargar(reiniciar: true);
    }
  }

  void _limpiar() {
    _rango = null;
    _estado = null;
    _cliente = null;
    _cargar(reiniciar: true);
  }

  String? get _etiquetaEstado {
    for (final (v, l) in _estados) {
      if (v == _estado) return l;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: 'Gerencia · Ventas',
                titulo: 'Presupuestos',
                acciones: [
                  MenuFiltros(
                    hayFiltros: _hayFiltros,
                    onFechas: _elegirFechas,
                    onEstado: _elegirEstado,
                    onLimpiar: _limpiar,
                  ),
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 300 && _hayMas && !_cargando && _error == null) _cargar();
                  return false;
                },
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    refrescoInstagram(onRefresh: _refrescar),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                      sliver: SliverList.list(
                        children: [
                          BuscadorBeige(
                            hint: 'Número, referencia o cliente',
                            onChanged: (v) {
                              _q = v;
                              _cargar(reiniciar: true);
                            },
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FiltroPastilla(
                                icono: Icons.storefront_rounded,
                                etiqueta: 'Cliente',
                                valor: _cliente?.nombre,
                                onTap: _elegirCliente,
                                onQuitar: () {
                                  _cliente = null;
                                  _cargar(reiniciar: true);
                                },
                              ),
                              FiltroPastilla(
                                icono: Icons.flag_rounded,
                                etiqueta: 'Estado',
                                valor: _estado == null ? null : (_etiquetaEstado ?? _estado!),
                                onTap: _elegirEstado,
                                onQuitar: () {
                                  _estado = null;
                                  _cargar(reiniciar: true);
                                },
                              ),
                              FiltroPastilla(
                                icono: Icons.date_range_rounded,
                                etiqueta: 'Fecha',
                                valor: _rango == null ? null : '${fechaPastilla(_rango!.start)} - ${fechaPastilla(_rango!.end)}',
                                onTap: _elegirFechas,
                                onQuitar: () {
                                  _rango = null;
                                  _cargar(reiniciar: true);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          for (final p in _items) ...[
                            _PresupuestoCard(p: p),
                            const SizedBox(height: 10),
                          ],
                          if (_cargando)
                            const Padding(
                              padding: EdgeInsets.all(28),
                              child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media)),
                            )
                          else if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: VidrioClaro(
                                child: Column(
                                  children: [
                                    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                    TextButton(
                                      onPressed: () => _cargar(reiniciar: _items.isEmpty),
                                      style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                      child: const Text('Reintentar'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (_items.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Column(
                                children: [
                                  Icon(Icons.request_quote_outlined, size: 40, color: Tinta.suave),
                                  SizedBox(height: 10),
                                  Text('No hay presupuestos con ese filtro', style: TextStyle(color: Tinta.media)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de presupuesto: arriba cliente + estado y número/referencia;
/// abajo ítems y validez a la izquierda, monto a la derecha.
class _PresupuestoCard extends StatelessWidget {
  const _PresupuestoCard({required this.p});

  final PresupuestoResumen p;

  @override
  Widget build(BuildContext context) {
    final apagado = p.estado == 'ANULADA' || p.estado == 'RECHAZADA';
    final hoy = DateTime.now();
    final abierto = p.estado == 'ENVIADA' || p.estado == 'BORRADOR';
    final vencido = abierto && p.fechaValidezFin != null && p.fechaValidezFin!.isBefore(hoy);
    final porVencer = abierto &&
        !vencido &&
        p.fechaValidezFin != null &&
        p.fechaValidezFin!.difference(hoy).inDays <= 7;

    Widget dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
          ],
        );

    return Opacity(
      opacity: apagado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => context.push('/gerencia/presupuesto/${p.idPresupuesto}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarCliente(nombre: p.clienteNombre),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.clienteNombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      const SizedBox(height: 1),
                      Text(
                        [p.numero, if (p.codigo != null && p.codigo!.isNotEmpty) 'Ref. ${p.codigo}'].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EstadoChip(p.estado, compacto: true),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Tinta.borde),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      dato(Icons.list_alt_rounded, '${p.cantidadItems} ítem${p.cantidadItems == 1 ? '' : 's'}'),
                      if (vencido)
                        dato(Icons.schedule_rounded, 'Validez vencida', color: _rojo, peso: FontWeight.w800)
                      else if (p.fechaValidezFin != null && p.estado != 'ANULADA')
                        dato(
                          Icons.event_outlined,
                          'Válido hasta ${fechaPastilla(p.fechaValidezFin!)}',
                          color: porVencer ? const Color(0xFFB45309) : Tinta.media,
                          peso: porVencer ? FontWeight.w800 : FontWeight.w600,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  p.moneda.formatear(p.totalMonto),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: apagado ? Tinta.suave : Tinta.fuerte,
                    decoration: apagado ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const _rojo = Color(0xFFBE123C);
