import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_compras_models.dart';
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

/// Proveedor elegido como filtro (id + nombre para la pastilla).
typedef ProveedorFiltro = ({int id, String nombre});

const estadosOc = [
  ('BORRADOR', 'Borrador'),
  ('PENDIENTE_FIRMA', 'Pendiente de firma'),
  ('CONFIRMADO', 'Confirmada'),
  ('APROBADO', 'Aprobada (abierta)'),
  ('CERRADO', 'Cerrada'),
  ('ANULADO', 'Anulada'),
];

/// Gerencia · Órdenes de compra (`/gerencia/compras/ordenes`), mismo
/// lenguaje que Gerencia · Pedidos: cabecera con ⋮, buscador, pastillas
/// Proveedor · Estado · Fecha, refresh tipo Instagram y paginado por scroll.
/// Sin filtro de estado no se listan las anuladas.
class OrdenesCompraScreen extends ConsumerStatefulWidget {
  const OrdenesCompraScreen({super.key, this.proveedorInicial});

  final ProveedorFiltro? proveedorInicial;

  @override
  ConsumerState<OrdenesCompraScreen> createState() => _OrdenesCompraScreenState();
}

class _OrdenesCompraScreenState extends ConsumerState<OrdenesCompraScreen> {
  static const _pagina = 30;

  String _q = '';
  String? _estado;
  DateTimeRange? _rango;
  late ProveedorFiltro? _proveedor = widget.proveedorInicial;
  final List<OcResumen> _items = [];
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

  Future<OcPagina> _pedir({int offset = 0}) => ref.read(gerenciaApiProvider).ordenesCompra(
        q: _q,
        estado: _estado,
        idProveedor: _proveedor?.id,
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

  bool get _hayFiltros => _rango != null || _estado != null || _proveedor != null;

  Future<void> _elegirProveedor() async {
    final elegido = await showModalBottomSheet<ProveedorFiltro>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SelectorProveedor(seleccionado: _proveedor?.id),
    );
    if (elegido != null && elegido.id != _proveedor?.id) {
      _proveedor = elegido;
      _cargar(reiniciar: true);
    }
  }

  Future<void> _elegirFechas() async {
    final r = await elegirRangoBeige(context, inicial: _rango, titulo: 'OC creadas entre');
    if (r != null) {
      _rango = r;
      _cargar(reiniciar: true);
    }
  }

  Future<void> _elegirEstado() async {
    final total = _porEstado.entries.where((e) => e.key != 'ANULADO').fold(0, (a, e) => a + e.value);
    final v = await elegirOpcionBeige(
      context,
      titulo: 'Estado de la OC',
      opciones: [for (final (e, l) in estadosOc) (e, '$l  (${_porEstado[e] ?? 0})')],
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
    _proveedor = null;
    _cargar(reiniciar: true);
  }

  String? get _etiquetaEstado {
    for (final (v, l) in estadosOc) {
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
                rotulo: 'Gerencia · Compras',
                titulo: 'Órdenes de compra',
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
                            hint: 'Número de OC, proveedor o RUC',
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
                                icono: Icons.local_shipping_rounded,
                                etiqueta: 'Proveedor',
                                valor: _proveedor?.nombre,
                                onTap: _elegirProveedor,
                                onQuitar: () {
                                  _proveedor = null;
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
                          for (final oc in _items) ...[
                            OcCard(oc: oc),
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
                            const VacioBeige(Icons.receipt_long_outlined, 'No hay órdenes de compra con ese filtro'),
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

/// Tarjeta de OC: proveedor + estado, código y fecha; abajo ítems, entrega
/// estimada y total.
class OcCard extends StatelessWidget {
  const OcCard({super.key, required this.oc, this.conProveedor = true});

  final OcResumen oc;

  /// En la ficha del proveedor no hace falta repetir su nombre.
  final bool conProveedor;

  @override
  Widget build(BuildContext context) {
    final apagado = oc.estado == 'ANULADO';
    final hoy = DateTime.now();
    final abierta = oc.estado == 'APROBADO';
    final entregaVencida = abierta &&
        oc.fechaEntrega != null &&
        oc.fechaEntrega!.isBefore(DateTime(hoy.year, hoy.month, hoy.day)) &&
        oc.estadoOperativo != 'COMPLETA';

    Widget dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
          ],
        );

    final fecha = oc.creadoEn ?? oc.fechaEmision;
    return Opacity(
      opacity: apagado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => context.push('/gerencia/orden-compra/${oc.idOc}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (conProveedor) ...[
                  AvatarCliente(nombre: oc.proveedor),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(conProveedor ? oc.proveedor : oc.codigo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      const SizedBox(height: 1),
                      Text(
                        [if (conProveedor) oc.codigo, if (fecha != null) fechaPastilla(fecha)].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EstadoChip(oc.estado, compacto: true),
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
                      dato(Icons.list_alt_rounded, '${oc.cantidadItems} ítem${oc.cantidadItems == 1 ? '' : 's'}'),
                      if (entregaVencida)
                        dato(Icons.schedule_rounded, 'Entrega vencida', color: rojoAlerta, peso: FontWeight.w800)
                      else if (abierta && oc.fechaEntrega != null)
                        dato(Icons.local_shipping_outlined, 'Entrega ${fechaPastilla(oc.fechaEntrega!)}'),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  oc.moneda.formatear(oc.total),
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

/// Hoja con buscador de proveedores (los que tienen compras más recientes primero).
class SelectorProveedor extends ConsumerStatefulWidget {
  const SelectorProveedor({super.key, this.seleccionado});

  final int? seleccionado;

  @override
  ConsumerState<SelectorProveedor> createState() => _SelectorProveedorState();
}

class _SelectorProveedorState extends ConsumerState<SelectorProveedor> {
  List<ProveedorResumen>? _items;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _buscar('');
  }

  Future<void> _buscar(String q) async {
    final token = ++_token;
    try {
      final items = await ref.read(gerenciaApiProvider).proveedores(q: q, conCompras: q.isEmpty, limit: 40);
      if (!mounted || token != _token) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaBeige(
      titulo: 'Proveedor',
      subtitulo: 'Los que tienen compras más recientes aparecen primero.',
      cabecera: BuscadorBeige(hint: 'Buscar proveedor o RUC', onChanged: _buscar),
      cuerpo: _error != null
          ? Text(_error!, style: const TextStyle(color: Tinta.media))
          : _items == null
              ? const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator(color: Tinta.media))
              : _items!.isEmpty
                  ? const Padding(padding: EdgeInsets.all(24), child: Text('Sin resultados', style: TextStyle(color: Tinta.media)))
                  : Column(
                      children: [
                        for (final p in _items!)
                          OpcionHoja(
                            titulo: p.razonSocial,
                            detalle: '${p.cantidadOc} OC${p.ultimaOc == null ? '' : ' · última ${fechaPastilla(p.ultimaOc!)}'}',
                            elegido: p.id == widget.seleccionado,
                            onTap: () => Navigator.of(context).pop((id: p.id, nombre: p.razonSocial)),
                          ),
                      ],
                    ),
    );
  }
}
