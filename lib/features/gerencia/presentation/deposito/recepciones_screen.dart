import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/parsing.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_deposito_models.dart';
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

const _estados = [
  ('BORRADOR', 'Borrador'),
  ('INGRESADA', 'Ingresada'),
  ('CONFIRMADA', 'Confirmada'),
  ('ANULADA', 'Anulada'),
];

/// Gerencia · Recepciones (`/gerencia/deposito/recepciones`), mismo lenguaje
/// que Gerencia · Pedidos: cabecera con ⋮, buscador (proveedor, OC o N°),
/// pastillas Estado · Fecha, refresh tipo Instagram y paginado por scroll.
/// Tocar una recepción abre su detalle (ítems, rechazos, lotes) en una hoja.
class RecepcionesScreen extends ConsumerStatefulWidget {
  const RecepcionesScreen({super.key});

  @override
  ConsumerState<RecepcionesScreen> createState() => _RecepcionesScreenState();
}

class _RecepcionesScreenState extends ConsumerState<RecepcionesScreen> {
  static const _pagina = 30;

  String _q = '';
  String? _estado;
  DateTimeRange? _rango;
  final List<RecepcionResumen> _items = [];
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

  Future<RecepcionesPagina> _pedir({int offset = 0}) => ref.read(gerenciaApiProvider).recepciones(
        q: _q,
        estado: _estado,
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

  Future<void> _elegirFechas() async {
    final r = await elegirRangoBeige(context, inicial: _rango, titulo: 'Recepciones entre');
    if (r != null) {
      _rango = r;
      _cargar(reiniciar: true);
    }
  }

  Future<void> _elegirEstado() async {
    final total = _porEstado.entries.where((e) => e.key != 'ANULADA').fold(0, (a, e) => a + e.value);
    final v = await elegirOpcionBeige(
      context,
      titulo: 'Estado de la recepción',
      opciones: [for (final (e, l) in _estados) (e, '$l  (${_porEstado[e] ?? 0})')],
      seleccion: _estado,
      todas: 'Todas menos anuladas  ($total)',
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
    _cargar(reiniciar: true);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    String? etiquetaEstado;
    for (final (v, l) in _estados) {
      if (v == _estado) etiquetaEstado = l;
    }
    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: 'Gerencia · Depósito',
                titulo: 'Recepciones',
                acciones: [
                  MenuFiltros(
                    hayFiltros: _rango != null || _estado != null,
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
                            hint: 'Proveedor, OC o N° de recepción',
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
                                icono: Icons.flag_rounded,
                                etiqueta: 'Estado',
                                valor: etiquetaEstado,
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
                          for (final r in _items) ...[
                            _RecepcionCard(r: r),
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
                            const VacioBeige(Icons.move_to_inbox_outlined, 'No hay recepciones con ese filtro'),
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

class _RecepcionCard extends StatelessWidget {
  const _RecepcionCard({required this.r});

  final RecepcionResumen r;

  @override
  Widget build(BuildContext context) {
    final apagado = r.estado == 'ANULADA';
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
        onTap: () => mostrarRecepcion(context, r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarCliente(nombre: r.titulo),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      const SizedBox(height: 1),
                      Text(
                        ['Recepción #${r.id}', ?r.ocCodigo, if (r.fecha != null) fechaPastilla(r.fecha!)].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EstadoChip(r.estado, compacto: true),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Tinta.borde),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                dato(Icons.list_alt_rounded, '${r.items} ítem${r.items == 1 ? '' : 's'}'),
                if (r.receptor != null) dato(Icons.person_outline_rounded, r.receptor!),
                if (r.rechazado > 0)
                  dato(Icons.block_rounded, 'Rechazo ${formatNumeroPy(r.rechazado)}', color: rojoAlerta, peso: FontWeight.w800),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Detalle de una recepción en hoja beige: datos, ítems con rechazos y lotes,
/// notas. Desde un ítem se puede ir al historial del producto.
Future<void> mostrarRecepcion(BuildContext context, RecepcionResumen r) {
  return mostrarHojaBeige(
    context,
    titulo: r.titulo,
    subtitulo: ['Recepción #${r.id}', ?r.ocCodigo].join(' · '),
    hijos: [_RecepcionDetalle(r: r)],
  );
}

class _RecepcionDetalle extends ConsumerWidget {
  const _RecepcionDetalle({required this.r});

  final RecepcionResumen r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaRecepcionProvider(r.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrillaDatos(
          datos: [
            DatoPrincipal(
              icono: Icons.flag_outlined,
              etiqueta: 'Estado',
              valor: etiquetaEstado(r.estado),
              punto: colorEstado(r.estado).$2,
            ),
            DatoPrincipal(icono: Icons.event_outlined, etiqueta: 'Fecha', valor: fFechaHora(r.fecha)),
            DatoPrincipal(
              icono: Icons.person_outline_rounded,
              etiqueta: 'Recibió',
              valor: r.receptor ?? '—',
              detalle: r.controlador == null ? null : 'controló ${r.controlador}',
            ),
            DatoPrincipal(
              icono: Icons.place_outlined,
              etiqueta: 'Ubicación',
              valor: r.ubicacion ?? '—',
              detalle: r.almacen,
            ),
          ],
        ),
        ...async.when(
          loading: () => const [
            Padding(padding: EdgeInsets.all(28), child: Center(child: CupertinoActivityIndicator(radius: 11, color: Tinta.media))),
          ],
          error: (e, _) => [
            Padding(padding: const EdgeInsets.only(top: 14), child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
          ],
          data: (d) => [
            RotuloBeige('Ítems', trailing: '${d.items.length}'),
            VidrioClaro(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(
                children: [
                  for (final (i, it) in d.items.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: Tinta.borde),
                    InkWell(
                      onTap: it.idProducto == null
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              context.push('/gerencia/producto/${it.idProducto}?tab=1');
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(it.producto,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                                  Text(
                                    [
                                      ?it.loteInterno,
                                      if (it.loteProveedor != null) 'lote prov. ${it.loteProveedor}',
                                      if (it.vencimiento != null) 'vence ${fechaPastilla(it.vencimiento!)}',
                                    ].join(' · '),
                                    maxLines: 2,
                                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                                  ),
                                  if (it.rechazado > 0)
                                    Text(
                                      'Rechazado ${formatNumeroPy(it.rechazado)} ${it.unidad ?? ''}'
                                      '${it.observacionRechazo == null ? '' : ' — ${it.observacionRechazo}'}',
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: rojoAlerta),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('${formatNumeroPy(it.cantidad)} ${it.unidad ?? ''}',
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                                if (it.cantidadOc != null)
                                  Text('de ${formatNumeroPy(it.cantidadOc!)} en OC',
                                      style: const TextStyle(fontSize: 11, color: Tinta.suave)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (d.notas.isNotEmpty) ...[
              const RotuloBeige('Notas'),
              VidrioClaro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final n in d.notas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          [n['titulo'], n['nota'], n['link']].where((x) => x != null && '$x'.isNotEmpty).join(' — '),
                          style: const TextStyle(fontSize: 13, height: 1.4, color: Tinta.fuerte),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (r.observacion != null) ...[
              const RotuloBeige('Observación'),
              VidrioClaro(child: Text(r.observacion!, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
            ],
            if (r.idOc != null) ...[
              const SizedBox(height: 14),
              VidrioClaro(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/gerencia/orden-compra/${r.idOc}');
                },
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded, color: Tinta.fuerte),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Ver orden de compra ${r.ocCodigo ?? ''}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
