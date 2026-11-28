import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/parsing.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_deposito_models.dart';
import '../../domain/gerencia_models.dart' show MonedaFmt;
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

/// Color por causal de merma.
Color colorCausal(String causal) => switch (causal) {
      'RECHAZO_CONTROL' => const Color(0xFFBE123C),
      'ROTURA' => const Color(0xFFC2410C),
      'VENCIMIENTO' => const Color(0xFFB45309),
      'CONSUMO_INTERNO' => const Color(0xFF0369A1),
      _ => const Color(0xFF6D28D9),
    };

/// Gerencia · Mermas (`/gerencia/deposito/mermas`): salidas de stock que no
/// son venta (rechazo en control, rotura, vencimiento, consumo interno y
/// faltantes de conteo), por defecto los últimos 30 días. Resumen por causal
/// (tocar una causal filtra), buscador y lista; cada merma abre su detalle.
class MermasScreen extends ConsumerStatefulWidget {
  const MermasScreen({super.key});

  @override
  ConsumerState<MermasScreen> createState() => _MermasScreenState();
}

class _MermasScreenState extends ConsumerState<MermasScreen> {
  String _q = '';
  String? _causal;
  DateTimeRange? _rango;
  MermasPagina? _pagina;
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
      final p = await ref.read(gerenciaApiProvider).mermas(desde: _rango?.start, hasta: _rango?.end, causal: _causal, q: _q);
      if (!mounted || token != _token) return;
      setState(() => _pagina = p);
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted && token == _token) setState(() => _cargando = false);
    }
  }

  Future<void> _elegirFechas() async {
    final r = await elegirRangoBeige(context, inicial: _rango, titulo: 'Mermas entre');
    if (r != null) {
      _rango = r;
      _cargar();
    }
  }

  Future<void> _elegirCausal() async {
    final opciones = _pagina?.causales ?? const [];
    final v = await elegirOpcionBeige(context, titulo: 'Causal', opciones: opciones, seleccion: _causal, todas: 'Todas las causales');
    if (v == null) return;
    final nuevo = v.isEmpty ? null : v;
    if (nuevo != _causal) {
      _causal = nuevo;
      _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final p = _pagina;
    String? etiquetaCausal;
    for (final (v, l) in p?.causales ?? const <(String, String)>[]) {
      if (v == _causal) etiquetaCausal = l;
    }
    final totalCausales = p?.porCausal.fold<double>(0, (a, c) => a + c.valor) ?? 0;

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: const CabeceraBeige(rotulo: 'Gerencia · Depósito', titulo: 'Mermas'),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  refrescoInstagram(onRefresh: _cargar),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: [
                        if (p != null) ...[
                          GrillaDatos(
                            datos: [
                              DatoPrincipal(
                                icono: Icons.payments_outlined,
                                etiqueta: 'Valor a costo',
                                valor: p.valorTotal > 0 ? MonedaFmt.gs.formatear(p.valorTotal) : 'Sin costo',
                                detalle: 'c/IVA, costo del lote',
                                color: p.valorTotal > 0 ? rojoAlerta : Tinta.suave,
                              ),
                              DatoPrincipal(
                                icono: Icons.list_alt_rounded,
                                etiqueta: 'Registros',
                                valor: '${p.items.length}',
                                detalle: _rango == null
                                    ? 'últimos 30 días'
                                    : '${fechaPastilla(_rango!.start)} - ${fechaPastilla(_rango!.end)}',
                              ),
                            ],
                          ),
                          if (p.porCausal.isNotEmpty) ...[
                            const RotuloBeige('POR CAUSAL'),
                            VidrioClaro(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              child: Column(
                                children: [
                                  for (final (i, c) in p.porCausal.indexed) ...[
                                    if (i > 0) const Divider(height: 1, color: Tinta.borde),
                                    _CausalFila(
                                      c: c,
                                      elegida: _causal == c.causal,
                                      proporcion: totalCausales > 0
                                          ? c.valor / totalCausales
                                          : c.cantidad / p.porCausal.fold<int>(0, (a, x) => a + x.cantidad),
                                      onTap: () {
                                        _causal = _causal == c.causal ? null : c.causal;
                                        _cargar();
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                        const RotuloBeige('DETALLE'),
                        BuscadorBeige(
                          hint: 'Producto o código',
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
                              icono: Icons.category_outlined,
                              etiqueta: 'Causal',
                              valor: etiquetaCausal,
                              onTap: _elegirCausal,
                              onQuitar: () {
                                _causal = null;
                                _cargar();
                              },
                            ),
                            FiltroPastilla(
                              icono: Icons.date_range_rounded,
                              etiqueta: 'Fecha',
                              valor: _rango == null ? null : '${fechaPastilla(_rango!.start)} - ${fechaPastilla(_rango!.end)}',
                              onTap: _elegirFechas,
                              onQuitar: () {
                                _rango = null;
                                _cargar();
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (_cargando && p == null)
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
                        else if (p != null && p.items.isEmpty)
                          const VacioBeige(Icons.check_circle_outline_rounded, 'Sin mermas en el período')
                        else if (p != null)
                          VidrioClaro(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                            child: Column(
                              children: [
                                for (final (i, m) in p.items.indexed) ...[
                                  if (i > 0) const Divider(height: 1, color: Tinta.borde),
                                  _MermaFila(m: m),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CausalFila extends StatelessWidget {
  const _CausalFila({required this.c, required this.elegida, required this.proporcion, required this.onTap});

  final CausalResumen c;
  final bool elegida;
  final double proporcion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorCausal(c.causal);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(c.label,
                      style: TextStyle(fontSize: 13.5, fontWeight: elegida ? FontWeight.w800 : FontWeight.w700, color: Tinta.fuerte)),
                ),
                Text('${c.cantidad}', style: const TextStyle(fontSize: 12, color: Tinta.media)),
                const SizedBox(width: 10),
                Text(c.valor > 0 ? MonedaFmt.gs.formatear(c.valor) : '—',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                if (elegida) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.filter_alt_rounded, size: 15, color: Tinta.fuerte)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: proporcion.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: Tinta.borde,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MermaFila extends StatelessWidget {
  const _MermaFila({required this.m});

  final MermaLinea m;

  @override
  Widget build(BuildContext context) {
    final color = colorCausal(m.causal);
    return InkWell(
      onTap: () => _detalle(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.heart_broken_outlined, size: 17, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.producto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text(
                    [m.causalLabel, if (m.fecha != null) fechaPastilla(m.fecha!), ?m.ubicacion].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: color),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('−${formatNumeroPy(m.cantidad)} ${m.unidad ?? ''}'.trim(),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                if (m.valor > 0)
                  Text(MonedaFmt.gs.formatear(m.valor), style: const TextStyle(fontSize: 11, color: Tinta.media)),
              ],
            ),
            const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave)),
          ],
        ),
      ),
    );
  }

  void _detalle(BuildContext context) {
    final color = colorCausal(m.causal);
    mostrarHojaBeige(
      context,
      titulo: m.producto,
      subtitulo: [?m.codigo, m.causalLabel].join(' · '),
      hijos: [
        GrillaDatos(
          datos: [
            DatoPrincipal(icono: Icons.category_outlined, etiqueta: 'Causal', valor: m.causalLabel, color: color, detalle: m.motivoDetalle),
            DatoPrincipal(
              icono: Icons.remove_circle_outline_rounded,
              etiqueta: 'Cantidad',
              valor: '${formatNumeroPy(m.cantidad)} ${m.unidad ?? ''}'.trim(),
            ),
            DatoPrincipal(
              icono: Icons.payments_outlined,
              etiqueta: 'Valor',
              valor: m.valor > 0 ? MonedaFmt.gs.formatear(m.valor) : 'Sin costo',
              detalle: m.costoUnitario > 0 ? '${MonedaFmt.gs.formatear(m.costoUnitario)} c/u' : null,
              color: m.valor > 0 ? null : Tinta.suave,
            ),
            DatoPrincipal(icono: Icons.event_outlined, etiqueta: 'Fecha', valor: fFechaHora(m.fecha), detalle: m.usuario),
          ],
        ),
        const RotuloBeige('Detalle'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Lote', m.lote ?? '—'),
              if (m.vencimiento != null) FilaTecnica('Vencimiento', fFecha(m.vencimiento)),
              FilaTecnica('Ubicación', [?m.ubicacion, ?m.zona].join(' · ').isEmpty ? '—' : [?m.ubicacion, ?m.zona].join(' · ')),
              FilaTecnica('Documento', m.documento ?? '—'),
              FilaTecnica('ID movimiento', '#${m.id}'),
            ],
          ),
        ),
        if (m.observacion != null) ...[
          const RotuloBeige('Observación'),
          VidrioClaro(child: Text(m.observacion!, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
        ],
        const SizedBox(height: 14),
        VidrioClaro(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          onTap: () {
            Navigator.of(context).pop();
            context.push('/gerencia/producto/${m.idProducto}?tab=2');
          },
          child: const Row(
            children: [
              Icon(Icons.timeline_rounded, color: Tinta.fuerte),
              SizedBox(width: 10),
              Expanded(
                child: Text('Movimientos del producto', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
              ),
              Icon(Icons.chevron_right_rounded, color: Tinta.suave),
            ],
          ),
        ),
      ],
    );
  }
}
