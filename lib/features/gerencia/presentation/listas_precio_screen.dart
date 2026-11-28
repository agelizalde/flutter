import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_listas_models.dart';
import '../domain/gerencia_models.dart' show ClienteFiltro;
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/filtros_beige.dart';
import 'widgets/pedido_comun.dart';

// ───────────────────────── Vigencia ─────────────────────────

const _vigencias = [
  ('VIGENTE', 'Vigentes'),
  ('POR_VENCER', 'Por vencer'),
  ('VENCIDA', 'Vencidas'),
  ('INACTIVA', 'Inactivas'),
];

String _etiquetaVigencia(String v) => switch (v) {
      'VIGENTE' => 'Vigente',
      'POR_VENCER' => 'Por vencer',
      'VENCIDA' => 'Vencida',
      'INACTIVA' => 'Inactiva',
      _ => v,
    };

Color _colorVigencia(String v) => switch (v) {
      'VIGENTE' => verdeOk,
      'POR_VENCER' => const Color(0xFFB45309),
      'VENCIDA' => rojoAlerta,
      _ => Tinta.suave,
    };

class _ChipVigencia extends StatelessWidget {
  const _ChipVigencia(this.vigencia);

  final String vigencia;

  @override
  Widget build(BuildContext context) {
    final c = _colorVigencia(vigencia);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
      child: Text(_etiquetaVigencia(vigencia), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c)),
    );
  }
}

// ───────────────────────── Listado ─────────────────────────

/// Gerencia · Listas de precios (`/gerencia/ventas/listas-precio`), estilo
/// beige (mismo lenguaje que Gerencia · Pedidos): cabecera fija con ⋮,
/// buscador, pastillas Cliente · Vigencia · Fecha y tirar para actualizar.
class GerenciaListasPrecioScreen extends ConsumerStatefulWidget {
  const GerenciaListasPrecioScreen({super.key});

  @override
  ConsumerState<GerenciaListasPrecioScreen> createState() => _GerenciaListasPrecioScreenState();
}

class _GerenciaListasPrecioScreenState extends ConsumerState<GerenciaListasPrecioScreen> {
  String _q = '';
  String? _vigencia = 'VIGENTE';
  DateTimeRange? _rango;
  ClienteFiltro? _cliente;
  ListasPrecioPagina? _pagina;
  bool _cargando = false;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  /// [limpiar] = vaciar la lista mientras carga (cambio de filtro); en el
  /// "tirar para actualizar" se reemplaza al llegar.
  Future<void> _cargar({bool limpiar = true}) async {
    final token = ++_token;
    setState(() {
      _cargando = limpiar;
      _error = null;
      if (limpiar) _pagina = null;
    });
    try {
      final p = await ref.read(gerenciaApiProvider).listasPrecio(
            q: _q,
            vigencia: _vigencia,
            idCliente: _cliente?.id,
            desde: _rango?.start,
            hasta: _rango?.end,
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

  bool get _hayFiltros => _rango != null || _vigencia != null || _cliente != null;

  Future<void> _elegirCliente() async {
    final elegido = await showModalBottomSheet<ClienteFiltro>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SelectorCliente(seleccionado: _cliente),
    );
    if (elegido != null && elegido.id != _cliente?.id) {
      _cliente = elegido;
      _cargar();
    }
  }

  Future<void> _elegirFechas() async {
    final r = await elegirRangoBeige(context, inicial: _rango, titulo: 'Listas vigentes entre');
    if (r != null) {
      _rango = r;
      _cargar();
    }
  }

  Future<void> _elegirVigencia() async {
    final c = _pagina?.porVigencia ?? const {};
    final total = c.values.fold(0, (a, b) => a + b);
    final v = await elegirOpcionBeige(
      context,
      titulo: 'Vigencia',
      subtitulo: 'Por vencer = vence en 7 días o menos.',
      opciones: [
        for (final (e, l) in _vigencias)
          (e, '$l  (${e == 'VIGENTE' ? (c['VIGENTE'] ?? 0) + (c['POR_VENCER'] ?? 0) : (c[e] ?? 0)})'),
      ],
      seleccion: _vigencia,
      todas: 'Todas  ($total)',
    );
    if (v == null) return;
    final nuevo = v.isEmpty ? null : v;
    if (nuevo != _vigencia) {
      _vigencia = nuevo;
      _cargar();
    }
  }

  void _limpiar() {
    _rango = null;
    _vigencia = null;
    _cliente = null;
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final items = _pagina?.items ?? const <ListaPrecioResumen>[];
    String? etiquetaVig;
    for (final (v, l) in _vigencias) {
      if (v == _vigencia) etiquetaVig = l;
    }

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: 'Gerencia · Ventas',
                titulo: 'Listas de precios',
                acciones: [
                  MenuFiltros(
                    hayFiltros: _hayFiltros,
                    onFechas: _elegirFechas,
                    onEstado: _elegirVigencia,
                    onLimpiar: _limpiar,
                  ),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  refrescoInstagram(onRefresh: () => _cargar(limpiar: false)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: [
                        BuscadorBeige(
                          hint: 'Nombre, cliente o presupuesto',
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
                              icono: Icons.storefront_rounded,
                              etiqueta: 'Cliente',
                              valor: _cliente?.nombre,
                              onTap: _elegirCliente,
                              onQuitar: () {
                                _cliente = null;
                                _cargar();
                              },
                            ),
                            FiltroPastilla(
                              icono: Icons.flag_rounded,
                              etiqueta: 'Vigencia',
                              valor: etiquetaVig,
                              onTap: _elegirVigencia,
                              onQuitar: () {
                                _vigencia = null;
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
                        const SizedBox(height: 16),
                        for (final l in items) ...[
                          _ListaCard(l: l),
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
                                    onPressed: _cargar,
                                    style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                    child: const Text('Reintentar'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Column(
                              children: [
                                Icon(Icons.sell_outlined, size: 40, color: Tinta.suave),
                                SizedBox(height: 10),
                                Text('No hay listas con ese filtro', style: TextStyle(color: Tinta.media)),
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

/// Tarjeta de lista: arriba cliente (o "Sin cliente") + vigencia y el nombre
/// de la lista; abajo productos y período a la izquierda, aviso a la derecha.
class _ListaCard extends StatelessWidget {
  const _ListaCard({required this.l});

  final ListaPrecioResumen l;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final diasFin = l.fechaFin == null
        ? null
        : DateTime(l.fechaFin!.year, l.fechaFin!.month, l.fechaFin!.day).difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;
    String? aviso;
    if (diasFin != null && l.vigencia == 'POR_VENCER') aviso = diasFin == 0 ? 'Vence hoy' : 'Vence en $diasFin días';
    if (diasFin != null && l.vigencia == 'VENCIDA') aviso = 'Venció hace ${-diasFin} días';
    final apagado = l.vigencia == 'INACTIVA' || l.vigencia == 'VENCIDA';
    final cliente = l.clienteNombre;

    Widget dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
          ],
        );

    return Opacity(
      opacity: apagado ? 0.7 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => context.push('/gerencia/lista-precio/${l.idLista}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (cliente != null)
                  AvatarCliente(nombre: cliente)
                else
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Tinta.fondoB),
                    child: const Icon(Icons.sell_outlined, size: 19, color: Tinta.media),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.nombre,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte, height: 1.2)),
                      const SizedBox(height: 1),
                      Text(
                        [cliente ?? 'Sin cliente', ?l.numeroPresupuesto].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _ChipVigencia(l.vigencia),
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
                      dato(Icons.inventory_2_outlined, '${l.cantidadItems} producto${l.cantidadItems == 1 ? '' : 's'}'),
                      dato(Icons.event_outlined,
                          '${l.fechaInicio == null ? '—' : fechaPastilla(l.fechaInicio!)} al ${l.fechaFin == null ? '—' : fechaPastilla(l.fechaFin!)}'),
                    ],
                  ),
                ),
                if (aviso != null)
                  Text(aviso, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _colorVigencia(l.vigencia))),
              ],
            ),
            if (l.esBase || l.clientesAsignados > 0 || l.actualizacionAutomatica) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (l.esBase) const _Etiqueta('Lista base'),
                  if (l.clientesAsignados > 0)
                    _Etiqueta('${l.clientesAsignados} cliente${l.clientesAsignados == 1 ? '' : 's'} asignado${l.clientesAsignados == 1 ? '' : 's'}'),
                  if (l.actualizacionAutomatica) const _Etiqueta('Actualización automática'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Tinta.fondoB.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Tinta.borde),
      ),
      child: Text(texto, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Tinta.media)),
    );
  }
}

// ───────────────────────── Detalle ─────────────────────────

/// Detalle de una lista (`/gerencia/lista-precio/:id`), estilo beige:
/// cabecera con el nombre, grilla de datos, buscador + orden y los productos
/// con precio, último costo de compra y margen (ambos sin IVA).
class GerenciaListaPrecioScreen extends ConsumerStatefulWidget {
  const GerenciaListaPrecioScreen({super.key, required this.idLista});

  final int idLista;

  @override
  ConsumerState<GerenciaListaPrecioScreen> createState() => _GerenciaListaPrecioScreenState();
}

class _GerenciaListaPrecioScreenState extends ConsumerState<GerenciaListaPrecioScreen> {
  String _q = '';
  String _orden = 'nombre';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(gerenciaListaPrecioProvider(widget.idLista));
    final pad = MediaQuery.paddingOf(context);
    final d = async.value;

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: d?.lista.clienteNombre ?? 'Lista de precios',
                titulo: d?.lista.nombre ?? 'Lista de precios',
                tituloLineas: 2,
                acciones: [
                  if (d != null)
                    MenuPuntos(
                      opciones: const [('tecnico', Icons.manage_search_rounded, 'Datos técnicos')],
                      onSeleccion: (_) => _datosTecnicos(context, d),
                    ),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaListaPrecioProvider(widget.idLista).future)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: async.when(
                        loading: () => const [
                          Padding(
                            padding: EdgeInsets.all(60),
                            child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                          ),
                        ],
                        error: (e, _) => [
                          VidrioClaro(
                            child: Column(
                              children: [
                                Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                TextButton(
                                  onPressed: () => ref.invalidate(gerenciaListaPrecioProvider(widget.idLista)),
                                  style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                  child: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        data: _contenido,
                      ),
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

  List<Widget> _contenido(ListaPrecioDetalle d) {
    final l = d.lista;
    final q = _q.toLowerCase();
    final items = d.items
        .where((i) => q.isEmpty || i.producto.toLowerCase().contains(q) || (i.codigo ?? '').toLowerCase().contains(q))
        .toList();
    if (_orden != 'nombre') {
      final asc = _orden == 'asc';
      items.sort((a, b) {
        final ma = a.margen ?? (asc ? double.infinity : double.negativeInfinity);
        final mb = b.margen ?? (asc ? double.infinity : double.negativeInfinity);
        return asc ? ma.compareTo(mb) : mb.compareTo(ma);
      });
    }
    final m = d.margenPromedio;

    return [
      GrillaDatos(
        datos: [
          DatoPrincipal(
            icono: Icons.flag_rounded,
            etiqueta: 'Vigencia',
            valor: _etiquetaVigencia(l.vigencia),
            punto: _colorVigencia(l.vigencia),
          ),
          DatoPrincipal(
            icono: Icons.event_outlined,
            etiqueta: 'Período',
            valor: '${fFecha(l.fechaInicio)}\nal ${fFecha(l.fechaFin)}',
          ),
          DatoPrincipal(
            icono: Icons.inventory_2_outlined,
            etiqueta: 'Productos',
            valor: '${d.items.length}',
            detalle: l.precioIncluyeIva ? 'precios con IVA' : 'precios sin IVA',
          ),
          DatoPrincipal(
            icono: Icons.trending_up_rounded,
            etiqueta: 'Margen medio',
            valor: m == null ? 'Sin costo' : '${formatNumeroPy(m, maxDecimales: 1)}%',
            detalle: d.itemsBajoCosto > 0
                ? '${d.itemsBajoCosto} bajo costo'
                : (m == null ? 'sin compras registradas' : 'sobre último costo'),
            color: m == null ? Tinta.suave : (m < 0 ? rojoAlerta : verdeOk),
          ),
        ],
      ),
      const SizedBox(height: 16),
      BuscadorBeige(hint: 'Buscar producto', onChanged: (v) => setState(() => _q = v)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          for (final (v, t) in const [('nombre', 'A-Z'), ('asc', 'Menor margen'), ('desc', 'Mayor margen')])
            ChoiceChip(
              label: Text(t),
              selected: _orden == v,
              showCheckmark: false,
              selectedColor: Tinta.fuerte,
              backgroundColor: Colors.white.withValues(alpha: 0.6),
              side: BorderSide(color: _orden == v ? Tinta.fuerte : Tinta.borde),
              shape: const StadiumBorder(),
              labelStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _orden == v ? Colors.white : Tinta.media),
              onSelected: (_) => setState(() => _orden = v),
            ),
        ],
      ),
      RotuloBeige('Productos', trailing: '${items.length}'),
      if (items.isEmpty)
        const VacioBeige(Icons.inventory_2_outlined, 'Sin productos')
      else
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (final (i, it) in items.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _ItemFila(it: it, l: l),
              ],
            ],
          ),
        ),
      const Padding(
        padding: EdgeInsets.fromLTRB(6, 12, 6, 0),
        child: Text(
          'Último costo = precio de la última OC aprobada o cerrada del producto. '
          'El margen compara precio y costo sin IVA, solo si la unidad coincide.',
          style: TextStyle(fontSize: 11, color: Tinta.suave),
        ),
      ),
    ];
  }

  void _datosTecnicos(BuildContext context, ListaPrecioDetalle d) {
    final l = d.lista;
    mostrarHojaBeige(
      context,
      titulo: 'Datos técnicos',
      subtitulo: l.nombre,
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('ID interno', '#${l.idLista}'),
              FilaTecnica('Cliente', l.clienteNombre ?? 'Sin cliente'),
              if (l.numeroPresupuesto != null) FilaTecnica('Presupuesto de origen', l.numeroPresupuesto!),
              FilaTecnica('Vigencia', _etiquetaVigencia(l.vigencia)),
              FilaTecnica('Período', '${fFecha(l.fechaInicio)} al ${fFecha(l.fechaFin)}'),
              FilaTecnica('Precios', l.precioIncluyeIva ? 'Con IVA incluido' : 'Sin IVA'),
              FilaTecnica('Lista base', l.esBase ? 'Sí' : 'No'),
              FilaTecnica('Clientes asignados', '${l.clientesAsignados}'),
              FilaTecnica('Actualización automática', l.actualizacionAutomatica ? 'Sí' : 'No'),
              FilaTecnica('Productos bajo costo', '${d.itemsBajoCosto}'),
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemFila extends StatelessWidget {
  const _ItemFila({required this.it, required this.l});

  final ListaPrecioItem it;
  final ListaPrecioResumen l;

  @override
  Widget build(BuildContext context) {
    final m = it.margen;
    final colorMargen = m == null ? Tinta.suave : (m < 0 ? rojoAlerta : (m < 10 ? const Color(0xFFB45309) : verdeOk));
    return InkWell(
      onTap: () => context.push('/gerencia/producto/${it.idProducto}?tab=0'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(it.producto,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  const SizedBox(height: 2),
                  Text(
                    it.ultimoCosto == null
                        ? '${it.codigo ?? ''} · sin compras registradas'
                        : '${it.codigo ?? ''} · costo ${l.moneda.formatear(it.ultimoCosto!)} (${fFecha(it.ultimoCostoFecha)})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${l.moneda.formatear(it.precio)}${it.unidad != null ? ' /${it.unidad}' : ''}',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte),
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: colorMargen.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    m == null ? 'sin margen' : '${m > 0 ? '+' : ''}${formatNumeroPy(m, maxDecimales: 1)}%',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: colorMargen),
                  ),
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
