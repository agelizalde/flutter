import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';

import '../../../../core/errors/app_exception.dart';
import 'beige.dart';
import 'filtros_beige.dart';
import 'pedido_comun.dart';

/// Esqueleto de las listas beige de Gerencia (mismo lenguaje que Pedidos):
/// cabecera fija, buscador, [filtros] (pastillas), [encabezado] opcional
/// (ej. un resumen), lista paginada por scroll y refresh tipo Instagram.
///
/// Los filtros viven en la pantalla que lo usa: cuando cambian, la pantalla
/// pasa otro [claveFiltros] y la lista se recarga desde cero.
class ListaPaginadaBeige<T> extends StatefulWidget {
  const ListaPaginadaBeige({
    super.key,
    required this.rotulo,
    required this.titulo,
    required this.hint,
    required this.cargar,
    required this.item,
    required this.vacio,
    this.claveFiltros,
    this.filtros,
    this.encabezado,
    this.acciones = const [],
    this.pagina = 30,
    this.agrupado = false,
  });

  final String rotulo;
  final String titulo;
  final String hint;

  /// Pide una página: texto buscado + offset.
  final Future<List<T>> Function(String q, int offset) cargar;
  final Widget Function(BuildContext context, T item) item;
  final (IconData, String) vacio;
  final Object? claveFiltros;
  final Widget? filtros;
  final Widget? encabezado;
  final List<Widget> acciones;
  final int pagina;

  /// true = los ítems van todos dentro de una sola tarjeta de vidrio con
  /// divisores (filas); false = una tarjeta por ítem.
  final bool agrupado;

  @override
  State<ListaPaginadaBeige<T>> createState() => _ListaPaginadaBeigeState<T>();
}

class _ListaPaginadaBeigeState<T> extends State<ListaPaginadaBeige<T>> {
  String _q = '';
  final List<T> _items = [];
  bool _cargando = false;
  bool _hayMas = true;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _cargar(reiniciar: true);
  }

  @override
  void didUpdateWidget(covariant ListaPaginadaBeige<T> old) {
    super.didUpdateWidget(old);
    if (old.claveFiltros != widget.claveFiltros) _cargar(reiniciar: true);
  }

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
      final pag = await widget.cargar(_q, _items.length);
      if (!mounted || token != _token) return;
      setState(() {
        _items.addAll(pag);
        _hayMas = pag.length == widget.pagina;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted && token == _token) setState(() => _cargando = false);
    }
  }

  Future<void> _refrescar() async {
    final token = ++_token;
    try {
      final pag = await widget.cargar(_q, 0);
      if (!mounted || token != _token) return;
      setState(() {
        _items
          ..clear()
          ..addAll(pag);
        _hayMas = pag.length == widget.pagina;
        _error = null;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    }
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
              child: CabeceraBeige(rotulo: widget.rotulo, titulo: widget.titulo, acciones: widget.acciones),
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
                          if (widget.encabezado != null) ...[widget.encabezado!, const SizedBox(height: 14)],
                          BuscadorBeige(
                            hint: widget.hint,
                            onChanged: (v) {
                              _q = v;
                              _cargar(reiniciar: true);
                            },
                          ),
                          if (widget.filtros != null) ...[const SizedBox(height: 12), widget.filtros!],
                          const SizedBox(height: 16),
                          if (_items.isNotEmpty)
                            if (widget.agrupado)
                              VidrioClaro(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                                child: Column(
                                  children: [
                                    for (final (i, it) in _items.indexed) ...[
                                      if (i > 0) const Divider(height: 1, color: Tinta.borde),
                                      widget.item(context, it),
                                    ],
                                  ],
                                ),
                              )
                            else
                              for (final it in _items) ...[widget.item(context, it), const SizedBox(height: 10)],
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
                            VacioBeige(widget.vacio.$1, widget.vacio.$2),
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

/// Pastilla de rango de fechas lista para usar en los filtros.
class PastillaFechas extends StatelessWidget {
  const PastillaFechas({super.key, required this.rango, required this.titulo, required this.onCambio});

  final DateTimeRange? rango;
  final String titulo;
  final ValueChanged<DateTimeRange?> onCambio;

  @override
  Widget build(BuildContext context) {
    return FiltroPastilla(
      icono: Icons.date_range_rounded,
      etiqueta: 'Fecha',
      valor: rango == null ? null : '${fechaPastilla(rango!.start)} - ${fechaPastilla(rango!.end)}',
      onTap: () async {
        final r = await elegirRangoBeige(context, inicial: rango, titulo: titulo);
        if (r != null) onCambio(r);
      },
      onQuitar: () => onCambio(null),
    );
  }
}

/// Pastilla de opción (estado, tipo…) lista para usar en los filtros.
class PastillaOpcion extends StatelessWidget {
  const PastillaOpcion({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.opciones,
    required this.valor,
    required this.onCambio,
    this.todas = 'Todos',
  });

  final IconData icono;
  final String etiqueta;
  final List<(String, String)> opciones;
  final String? valor;
  final ValueChanged<String?> onCambio;
  final String todas;

  @override
  Widget build(BuildContext context) {
    String? label;
    for (final (v, l) in opciones) {
      if (v == valor) label = l;
    }
    return FiltroPastilla(
      icono: icono,
      etiqueta: etiqueta,
      valor: label,
      onTap: () async {
        final v = await elegirOpcionBeige(context, titulo: etiqueta, opciones: opciones, seleccion: valor, todas: todas);
        if (v != null) onCambio(v.isEmpty ? null : v);
      },
      onQuitar: () => onCambio(null),
    );
  }
}
