import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_models.dart';
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/pedido_comun.dart';

/// Gerencia · Historial de producto (`/gerencia/producto/:id?tab=`), estilo
/// beige (mismo esquema que Gerencia · Presupuesto):
///   1. Cabecera: producto (código · marca arriba).
///   2. Datos: Stock · Disponible · Reservado · Última compra.
///   3. Selector Compras / Stock / Movimientos; cada línea abre su modal.
/// Menú ⋮: Datos técnicos.
class GerenciaProductoScreen extends ConsumerStatefulWidget {
  const GerenciaProductoScreen({super.key, required this.idProducto, this.tabInicial = 0});

  final int idProducto;

  /// 0 Compras, 1 Stock, 2 Movimientos.
  final int tabInicial;

  @override
  ConsumerState<GerenciaProductoScreen> createState() => _GerenciaProductoScreenState();
}

enum _Seccion { compras, stock, movimientos }

class _GerenciaProductoScreenState extends ConsumerState<GerenciaProductoScreen> {
  late _Seccion _seccion = _Seccion.values[widget.tabInicial.clamp(0, 2)];

  // Compras
  int _meses = 12;

  // Movimientos (paginado)
  static const _pagina = 50;
  static const _tipos = [
    (null, 'Todos'),
    ('RECEPCION', 'Recepción'),
    ('EXPEDICION', 'Expedición'),
    ('PRODUCCION', 'Producción'),
    ('TRASLADO', 'Traslado'),
    ('REACOMODO', 'Reacomodo'),
    ('AJUSTE_ENTRADA', 'Ajuste +'),
    ('AJUSTE_SALIDA', 'Ajuste −'),
    ('MERMA', 'Merma'),
  ];
  String? _tipo;
  final List<MovimientoGerencia> _movs = [];
  double _entradas = 0;
  double _salidas = 0;
  bool _cargandoMovs = false;
  bool _hayMasMovs = true;
  String? _errorMovs;
  int _tokenMovs = 0;

  @override
  void initState() {
    super.initState();
    _cargarMovs(reiniciar: true);
  }

  Future<void> _cargarMovs({bool reiniciar = false}) async {
    final token = reiniciar ? ++_tokenMovs : _tokenMovs;
    setState(() {
      _cargandoMovs = true;
      _errorMovs = null;
      if (reiniciar) {
        _movs.clear();
        _hayMasMovs = true;
      }
    });
    try {
      final pag = await ref
          .read(gerenciaApiProvider)
          .movimientos(widget.idProducto, tipo: _tipo, limit: _pagina, offset: _movs.length);
      if (!mounted || token != _tokenMovs) return;
      setState(() {
        _movs.addAll(pag.items);
        _entradas = pag.totalEntradas;
        _salidas = pag.totalSalidas;
        _hayMasMovs = pag.items.length == _pagina;
      });
    } catch (e) {
      if (!mounted || token != _tokenMovs) return;
      setState(() => _errorMovs = describeError(e));
    } finally {
      if (mounted && token == _tokenMovs) setState(() => _cargandoMovs = false);
    }
  }

  Future<void> _refrescar() async {
    ref.invalidate(gerenciaProductoProvider(widget.idProducto));
    ref.invalidate(gerenciaProductoStockProvider(widget.idProducto));
    ref.invalidate(gerenciaProductoComprasProvider((widget.idProducto, _meses)));
    await Future.wait([
      ref.read(gerenciaProductoProvider(widget.idProducto).future).then((_) {}, onError: (_) {}),
      _cargarMovs(reiniciar: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cab = ref.watch(gerenciaProductoProvider(widget.idProducto));
    final pad = MediaQuery.paddingOf(context);
    final p = cab.value?.producto;

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: p == null ? 'Gerencia · Producto' : [p.codigo, ?_marca(p)].join(' · '),
                titulo: p?.nombre ?? 'Producto',
                tituloLineas: 2,
                acciones: [
                  if (cab.value != null)
                    MenuPuntos(
                      opciones: const [('tecnico', Icons.manage_search_rounded, 'Datos técnicos')],
                      onSeleccion: (_) => _datosTecnicos(context, cab.value!),
                    ),
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (_seccion == _Seccion.movimientos &&
                      n.metrics.extentAfter < 300 &&
                      _hayMasMovs &&
                      !_cargandoMovs &&
                      _errorMovs == null) {
                    _cargarMovs();
                  }
                  return false;
                },
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  slivers: [
                    refrescoInstagram(onRefresh: _refrescar),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                      sliver: SliverList.list(
                        children: [
                          ...cab.when(
                            loading: () => const [
                              Padding(
                                padding: EdgeInsets.all(40),
                                child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                              ),
                            ],
                            error: (e, _) => [
                              VidrioClaro(
                                child: Column(
                                  children: [
                                    Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                    TextButton(
                                      onPressed: () => ref.invalidate(gerenciaProductoProvider(widget.idProducto)),
                                      style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                      child: const Text('Reintentar'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            data: (c) => [_datos(c)],
                          ),
                          const SizedBox(height: 18),
                          _SelectorSeccion(
                            actual: _seccion,
                            onCambio: (s) => setState(() => _seccion = s),
                          ),
                          const SizedBox(height: 6),
                          ...switch (_seccion) {
                            _Seccion.compras => _compras(p),
                            _Seccion.stock => _stock(p),
                            _Seccion.movimientos => _movimientos(p),
                          },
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

  String _cant(ProductoGerencia? p, double v) => p?.cant(v) ?? formatNumeroPy(v);

  Widget _datos(ProductoCabecera c) {
    final p = c.producto;
    final s = c.stock;
    return GrillaDatos(
      datos: [
        DatoPrincipal(icono: Icons.inventory_2_outlined, etiqueta: 'Stock total', valor: p.cant(s.total)),
        DatoPrincipal(
          icono: Icons.check_circle_outline_rounded,
          etiqueta: 'Disponible',
          valor: p.cant(s.disponible),
          color: s.disponible > 0 ? verdeOk : Tinta.suave,
        ),
        DatoPrincipal(
          icono: Icons.lock_clock_outlined,
          etiqueta: 'Reservado',
          valor: p.cant(s.reservado),
          detalle: 'para picking',
          color: s.reservado > 0 ? const Color(0xFFB45309) : null,
        ),
        DatoPrincipal(
          icono: Icons.shopping_cart_outlined,
          etiqueta: 'Última compra',
          valor: p.fechaUltimaCompra == null ? 'Sin compras' : fFecha(p.fechaUltimaCompra),
          color: p.fechaUltimaCompra == null ? Tinta.suave : null,
        ),
      ],
    );
  }

  // ───────────────────────── Compras ─────────────────────────

  List<Widget> _compras(ProductoGerencia? p) {
    final prov = gerenciaProductoComprasProvider((widget.idProducto, _meses));
    final async = ref.watch(prov);
    return [
      const SizedBox(height: 10),
      _Chips(
        opciones: const [(3, '3 meses'), (6, '6 meses'), (12, '12 meses'), (0, 'Todo')],
        seleccion: _meses,
        onSelect: (v) => setState(() => _meses = v),
      ),
      ...async.when(
        loading: () => const [
          Padding(padding: EdgeInsets.all(36), child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media))),
        ],
        error: (e, _) => [
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: VidrioClaro(child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
          ),
        ],
        data: (c) {
          if (c.items.isEmpty) {
            return const [VacioBeige(Icons.shopping_cart_outlined, 'Sin compras (OC aprobadas o cerradas) en el período')];
          }
          return [
            const RotuloBeige('Evolución del precio'),
            VidrioClaro(child: _GraficoPrecios(items: c.items)),
            RotuloBeige('Por proveedor', trailing: '${c.porProveedor.length}'),
            for (final r in c.porProveedor) ...[
              _ProveedorCard(r: r),
              const SizedBox(height: 10),
            ],
            RotuloBeige('Órdenes de compra', trailing: '${c.items.length}'),
            VidrioClaro(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(
                children: [
                  for (var i = 0; i < c.items.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: Tinta.borde),
                    _CompraFila(
                      l: c.items[i],
                      anterior: i + 1 < c.items.length ? c.items[i + 1] : null,
                      onTap: () => _modalCompra(context, c.items[i], i + 1 < c.items.length ? c.items[i + 1] : null),
                    ),
                  ],
                ],
              ),
            ),
          ];
        },
      ),
    ];
  }

  // ───────────────────────── Stock ─────────────────────────

  List<Widget> _stock(ProductoGerencia? p) {
    final async = ref.watch(gerenciaProductoStockProvider(widget.idProducto));
    return async.when(
      loading: () => const [
        Padding(padding: EdgeInsets.all(36), child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media))),
      ],
      error: (e, _) => [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: VidrioClaro(child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
        ),
      ],
      data: (s) {
        final porUbicacion = <String, List<ExistenciaGerencia>>{};
        for (final e in s.existencias) {
          porUbicacion.putIfAbsent(e.ubicacionCodigo, () => []).add(e);
        }
        final hoy = DateTime.now();
        return [
          const RotuloBeige('Resumen'),
          VidrioClaro(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                FilaTecnica('Valor a costo (c/IVA)', s.valorCosto > 0 ? MonedaFmt.gs.formatear(s.valorCosto) : 'Sin costo'),
                FilaTecnica('Ubicaciones', '${porUbicacion.length}'),
                FilaTecnica('Lotes', '${s.existencias.length}'),
                if (s.totales.ubicacionPreferida != null) FilaTecnica('Ubicación habitual', s.totales.ubicacionPreferida!),
              ],
            ),
          ),
          RotuloBeige('Dónde está', trailing: '${porUbicacion.length}'),
          if (porUbicacion.isEmpty)
            const VacioBeige(Icons.inventory_outlined, 'Sin stock físico')
          else
            for (final entry in porUbicacion.entries) ...[
              VidrioClaro(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(color: Tinta.fondoB, borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.place_outlined, size: 17, color: Tinta.fuerte),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.key, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                              Text(
                                [?entry.value.first.ubicacionNombre, ?entry.value.first.almacen]
                                    .where((x) => x != entry.key)
                                    .join(' · '),
                                style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                              ),
                            ],
                          ),
                        ),
                        Text(_cant(p, entry.value.fold<double>(0, (a, e) => a + e.cantidad)),
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final e in entry.value) ...[
                      const Divider(height: 1, color: Tinta.borde),
                      InkWell(
                        onTap: () => _modalExistencia(context, p, e),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  [
                                    'Lote ${e.lote ?? '—'}',
                                    if (e.vencimiento != null) 'vence ${fechaCorta(e.vencimiento!)}',
                                    if (e.reservada > 0) 'reserv. ${_cant(p, e.reservada)}',
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: e.vencimiento != null && e.vencimiento!.isBefore(hoy) ? rojoAlerta : Tinta.media,
                                  ),
                                ),
                              ),
                              Text(_cant(p, e.cantidad),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                              const Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ];
      },
    );
  }

  // ───────────────────────── Movimientos ─────────────────────────

  List<Widget> _movimientos(ProductoGerencia? p) {
    return [
      const SizedBox(height: 10),
      _Chips<String?>(
        opciones: _tipos,
        seleccion: _tipo,
        onSelect: (v) {
          _tipo = v;
          _cargarMovs(reiniciar: true);
        },
      ),
      const SizedBox(height: 12),
      GrillaDatos(
        datos: [
          DatoPrincipal(icono: Icons.south_west_rounded, etiqueta: 'Entradas', valor: _entradas > 0 ? '+${_cant(p, _entradas)}' : _cant(p, 0), color: verdeOk),
          DatoPrincipal(icono: Icons.north_east_rounded, etiqueta: 'Salidas', valor: _salidas > 0 ? '−${_cant(p, _salidas)}' : _cant(p, 0), color: rojoAlerta),
        ],
      ),
      RotuloBeige('Movimientos', trailing: _hayMasMovs ? '${_movs.length}+' : '${_movs.length}'),
      if (_movs.isNotEmpty)
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (var i = 0; i < _movs.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _MovimientoFila(m: _movs[i], cant: (v) => _cant(p, v), onTap: () => _modalMovimiento(context, p, _movs[i])),
              ],
            ],
          ),
        ),
      if (_cargandoMovs)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media)))
      else if (_errorMovs != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: VidrioClaro(
            child: Column(
              children: [
                Text(_errorMovs!, textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                TextButton(
                  onPressed: () => _cargarMovs(reiniciar: _movs.isEmpty),
                  style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        )
      else if (_movs.isEmpty)
        const VacioBeige(Icons.swap_vert_rounded, 'Sin movimientos'),
    ];
  }

  // ───────────────────────── Modales ─────────────────────────

  void _modalCompra(BuildContext context, CompraLinea l, CompraLinea? anterior) {
    double? variacion;
    if (anterior != null && anterior.moneda.simbolo == l.moneda.simbolo && anterior.precioUnitario > 0) {
      variacion = (l.precioUnitario - anterior.precioUnitario) / anterior.precioUnitario * 100;
    }
    mostrarHojaBeige(
      context,
      titulo: l.proveedor,
      subtitulo: '${l.ocCodigo} · ${fFecha(l.fecha)}',
      hijos: [
        const RotuloBeige('Orden de compra'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('OC', l.ocCodigo),
              FilaTecnica('Fecha de emisión', fFecha(l.fecha)),
              FilaTecnica('Estado', etiquetaEstado(l.estado)),
              FilaTecnica('Proveedor', l.proveedor),
            ],
          ),
        ),
        const RotuloBeige('Precio'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Cantidad', '${formatNumeroPy(l.cantidad)} ${l.unidad ?? ''}'.trim()),
              FilaTecnica('Precio unitario', l.moneda.formatear(l.precioUnitario)),
              FilaTecnica('Total de la línea', l.moneda.formatear(l.total)),
              if (anterior != null) ...[
                const Divider(height: 14, color: Tinta.borde),
                FilaTecnica('Compra anterior', '${l.moneda.formatear(anterior.precioUnitario)} (${fFecha(anterior.fecha)})'),
                FilaTecnica('Proveedor anterior', anterior.proveedor),
                if (variacion != null)
                  FilaTecnica('Variación', '${variacion > 0 ? '+' : ''}${formatNumeroPy(variacion, maxDecimales: 1)}%'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _modalExistencia(BuildContext context, ProductoGerencia? p, ExistenciaGerencia e) {
    final disponible = e.cantidad - e.reservada;
    final hoy = DateTime.now();
    final vencido = e.vencimiento != null && e.vencimiento!.isBefore(hoy);
    mostrarHojaBeige(
      context,
      titulo: 'Lote ${e.lote ?? '—'}',
      subtitulo: [e.ubicacionCodigo, ?e.almacen].join(' · '),
      hijos: [
        GrillaDatos(
          datos: [
            DatoPrincipal(icono: Icons.inventory_2_outlined, etiqueta: 'Cantidad', valor: _cant(p, e.cantidad)),
            DatoPrincipal(
              icono: Icons.check_circle_outline_rounded,
              etiqueta: 'Disponible',
              valor: _cant(p, disponible),
              color: disponible > 0 ? verdeOk : Tinta.suave,
            ),
            DatoPrincipal(icono: Icons.lock_clock_outlined, etiqueta: 'Reservado', valor: _cant(p, e.reservada)),
            DatoPrincipal(
              icono: vencido ? Icons.warning_amber_rounded : Icons.event_outlined,
              etiqueta: 'Vencimiento',
              valor: e.vencimiento == null ? 'Sin vencimiento' : fFecha(e.vencimiento),
              detalle: vencido ? 'Vencido' : null,
              color: vencido ? rojoAlerta : (e.vencimiento == null ? Tinta.suave : null),
            ),
          ],
        ),
        const RotuloBeige('Ubicación y costo'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Ubicación', e.ubicacionCodigo),
              if (e.ubicacionNombre != null && e.ubicacionNombre != e.ubicacionCodigo) FilaTecnica('Nombre', e.ubicacionNombre!),
              if (e.almacen != null) FilaTecnica('Almacén', e.almacen!),
              FilaTecnica('Costo unitario (c/IVA)', e.costoUnitario > 0 ? MonedaFmt.gs.formatear(e.costoUnitario) : 'Sin costo'),
              if (e.costoUnitario > 0) FilaTecnica('Valor del lote', MonedaFmt.gs.formatear(e.costoUnitario * e.cantidad)),
            ],
          ),
        ),
      ],
    );
  }

  void _modalMovimiento(BuildContext context, ProductoGerencia? p, MovimientoGerencia m) {
    final (color, signo) = switch (m.sentido) {
      'ENTRADA' => (verdeOk, '+'),
      'SALIDA' => (rojoAlerta, '−'),
      _ => (const Color(0xFF2563EB), ''),
    };
    mostrarHojaBeige(
      context,
      titulo: etiquetaEstado(m.tipo),
      subtitulo: fFechaHora(m.fecha),
      hijos: [
        GrillaDatos(
          datos: [
            DatoPrincipal(icono: Icons.swap_vert_rounded, etiqueta: 'Cantidad', valor: '$signo${_cant(p, m.cantidad)}', color: color),
            DatoPrincipal(
              icono: Icons.compare_arrows_rounded,
              etiqueta: 'Sentido',
              valor: switch (m.sentido) {
                'ENTRADA' => 'Entrada',
                'SALIDA' => 'Salida',
                _ => 'Interno',
              },
            ),
            DatoPrincipal(icono: Icons.logout_rounded, etiqueta: 'Origen', valor: m.origen ?? '—'),
            DatoPrincipal(icono: Icons.login_rounded, etiqueta: 'Destino', valor: m.destino ?? '—'),
          ],
        ),
        const RotuloBeige('Detalle'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Tipo', etiquetaEstado(m.tipo)),
              FilaTecnica('Fecha', fFechaHora(m.fecha)),
              FilaTecnica('Usuario', m.usuario ?? '—'),
              FilaTecnica('Lote', m.lote ?? '—'),
              FilaTecnica('ID movimiento', '#${m.id}'),
            ],
          ),
        ),
        if (m.observacion != null && m.observacion!.trim().isNotEmpty) ...[
          const RotuloBeige('Observación'),
          VidrioClaro(child: Text(m.observacion!.trim(), style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
        ],
      ],
    );
  }

  void _datosTecnicos(BuildContext context, ProductoCabecera c) {
    final p = c.producto;
    mostrarHojaBeige(
      context,
      titulo: 'Datos técnicos',
      subtitulo: p.nombre,
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('ID interno', '#${p.idProducto}'),
              FilaTecnica('Código', p.codigo),
              if (p.sku != null) FilaTecnica('SKU', p.sku!),
              FilaTecnica('Categoría', p.categoria ?? '—'),
              FilaTecnica('Marca', _marca(p) ?? '—'),
              FilaTecnica('Unidad', p.unidadSimbolo ?? '—'),
              FilaTecnica('Pesable', p.pesable ? 'Sí' : 'No'),
              FilaTecnica('Activo', p.activo ? 'Sí' : 'No'),
              if (c.stock.ubicacionPreferida != null) FilaTecnica('Ubicación habitual', c.stock.ubicacionPreferida!),
              FilaTecnica('Última compra', p.fechaUltimaCompra == null ? 'Sin compras' : fFecha(p.fechaUltimaCompra)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Marca legible: la base a veces guarda "-" o vacío como "sin marca".
String? _marca(ProductoGerencia p) {
  final m = p.marca?.trim();
  return (m == null || m.isEmpty || m == '-') ? null : m;
}

// ───────────────────────── Widgets ─────────────────────────

class _SelectorSeccion extends StatelessWidget {
  const _SelectorSeccion({required this.actual, required this.onCambio});

  final _Seccion actual;
  final ValueChanged<_Seccion> onCambio;

  @override
  Widget build(BuildContext context) {
    const opciones = [
      (_Seccion.compras, 'Compras'),
      (_Seccion.stock, 'Stock'),
      (_Seccion.movimientos, 'Movimientos'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Tinta.borde),
      ),
      child: Row(
        children: [
          for (final (s, texto) in opciones)
            Expanded(
              child: GestureDetector(
                onTap: () => onCambio(s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: s == actual ? Tinta.fuerte : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    texto,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: s == actual ? Colors.white : Tinta.media),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fila horizontal de chips beige (período, tipo de movimiento).
class _Chips<T> extends StatelessWidget {
  const _Chips({required this.opciones, required this.seleccion, required this.onSelect});

  final List<(T, String)> opciones;
  final T seleccion;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: opciones.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (valor, etiqueta) = opciones[i];
          final activo = valor == seleccion;
          return GestureDetector(
            onTap: () => onSelect(valor),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: activo ? Tinta.fuerte : Colors.white.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: activo ? Tinta.fuerte : Tinta.borde),
              ),
              child: Text(etiqueta,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: activo ? Colors.white : Tinta.media)),
            ),
          );
        },
      ),
    );
  }
}

class _ProveedorCard extends StatelessWidget {
  const _ProveedorCard({required this.r});

  final CompraProveedorResumen r;

  @override
  Widget build(BuildContext context) {
    Widget dato(String etiqueta, double v) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(etiqueta.toUpperCase(),
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Tinta.suave)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(r.moneda.formatear(v), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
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
              AvatarCliente(nombre: r.proveedor, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.proveedor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    Text('${r.cantidadCompras} compra${r.cantidadCompras == 1 ? '' : 's'} · última ${fFecha(r.fechaUltima)}',
                        style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('ÚLTIMO', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Tinta.suave)),
                  Text(r.moneda.formatear(r.ultimoPrecio),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                ],
              ),
            ],
          ),
          const Divider(height: 20, color: Tinta.borde),
          Row(children: [dato('Mínimo', r.precioMin), dato('Promedio', r.precioPromedio), dato('Máximo', r.precioMax)]),
        ],
      ),
    );
  }
}

class _CompraFila extends StatelessWidget {
  const _CompraFila({required this.l, this.anterior, required this.onTap});

  final CompraLinea l;
  final CompraLinea? anterior;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double? variacion;
    if (anterior != null && anterior!.moneda.simbolo == l.moneda.simbolo && anterior!.precioUnitario > 0) {
      variacion = (l.precioUnitario - anterior!.precioUnitario) / anterior!.precioUnitario * 100;
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.proveedor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text('${l.ocCodigo} · ${fFecha(l.fecha)} · ${formatNumeroPy(l.cantidad)} ${l.unidad ?? ''}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(l.moneda.formatear(l.precioUnitario),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                if (variacion != null && variacion.abs() >= 0.05)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(variacion > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          size: 12, color: variacion > 0 ? rojoAlerta : verdeOk),
                      Text('${formatNumeroPy(variacion.abs(), maxDecimales: 1)}%',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: variacion > 0 ? rojoAlerta : verdeOk)),
                    ],
                  ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave),
            ),
          ],
        ),
      ),
    );
  }
}

class _MovimientoFila extends StatelessWidget {
  const _MovimientoFila({required this.m, required this.cant, required this.onTap});

  final MovimientoGerencia m;
  final String Function(double) cant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icono, color, signo) = switch (m.sentido) {
      'ENTRADA' => (Icons.south_west_rounded, verdeOk, '+'),
      'SALIDA' => (Icons.north_east_rounded, rojoAlerta, '−'),
      _ => (Icons.swap_horiz_rounded, const Color(0xFF2563EB), ''),
    };
    final ruta = [?m.origen, ?m.destino].join(' → ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
              child: Icon(icono, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(etiquetaEstado(m.tipo), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text(
                    [if (ruta.isNotEmpty) ruta, fFechaHora(m.fecha)].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('$signo${cant(m.cantidad)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color)),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave),
            ),
          ],
        ),
      ),
    );
  }
}

/// Línea de precio unitario en el tiempo, solo para la moneda más usada.
class _GraficoPrecios extends StatelessWidget {
  const _GraficoPrecios({required this.items});

  final List<CompraLinea> items;

  @override
  Widget build(BuildContext context) {
    final porMoneda = <String?, int>{};
    for (final i in items) {
      porMoneda[i.moneda.simbolo] = (porMoneda[i.moneda.simbolo] ?? 0) + 1;
    }
    final moneda = porMoneda.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final puntos = items.where((i) => i.moneda.simbolo == moneda && i.fecha != null).toList()
      ..sort((a, b) => a.fecha!.compareTo(b.fecha!));
    if (puntos.length < 2) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Center(child: Text('Hace falta más de una compra para graficar', style: TextStyle(fontSize: 12.5, color: Tinta.media))),
      );
    }
    final fmt = puntos.first.moneda;
    final precios = puntos.map((p) => p.precioUnitario).toList();
    final min = precios.reduce((a, b) => a < b ? a : b);
    final max = precios.reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Máx ${fmt.formatear(max)}', style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
            const Spacer(),
            Text('Mín ${fmt.formatear(min)}', style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(height: 110, width: double.infinity, child: CustomPaint(painter: _LineaPainter(puntos))),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(fFecha(puntos.first.fecha), style: const TextStyle(fontSize: 11, color: Tinta.suave)),
            const Spacer(),
            Text(fFecha(puntos.last.fecha), style: const TextStyle(fontSize: 11, color: Tinta.suave)),
          ],
        ),
      ],
    );
  }
}

class _LineaPainter extends CustomPainter {
  _LineaPainter(this.puntos);

  final List<CompraLinea> puntos;

  @override
  void paint(Canvas canvas, Size size) {
    final t0 = puntos.first.fecha!.millisecondsSinceEpoch.toDouble();
    final t1 = puntos.last.fecha!.millisecondsSinceEpoch.toDouble();
    final precios = puntos.map((p) => p.precioUnitario).toList();
    var min = precios.reduce((a, b) => a < b ? a : b);
    var max = precios.reduce((a, b) => a > b ? a : b);
    if (max == min) {
      max += 1;
      min -= 1;
    }
    Offset pos(CompraLinea p) {
      final x = t1 == t0 ? size.width / 2 : (p.fecha!.millisecondsSinceEpoch - t0) / (t1 - t0) * size.width;
      final y = size.height - 6 - (p.precioUnitario - min) / (max - min) * (size.height - 12);
      return Offset(x, y);
    }

    final path = Path();
    final area = Path();
    for (var i = 0; i < puntos.length; i++) {
      final o = pos(puntos[i]);
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
        area
          ..moveTo(o.dx, size.height)
          ..lineTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
        area.lineTo(o.dx, o.dy);
      }
    }
    area
      ..lineTo(pos(puntos.last).dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Tinta.fuerte.withValues(alpha: 0.18), Tinta.fuerte.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Tinta.fuerte
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in puntos) {
      canvas.drawCircle(pos(p), 3.2, Paint()..color = const Color(0xFFD97706));
    }
  }

  @override
  bool shouldRepaint(covariant _LineaPainter old) => old.puntos != puntos;
}
