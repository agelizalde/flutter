import 'dart:async';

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

/// Gerencia · Pedidos (`/gerencia/ventas/pedidos`), estilo beige.
/// Historial con búsqueda (código, cliente, sucursal, N° de OC), filtro por
/// estado de subpedido y rango de fechas (pastillas bajo el buscador y menú ⋮).
class PedidosTab extends ConsumerStatefulWidget {
  const PedidosTab({super.key});

  @override
  ConsumerState<PedidosTab> createState() => _PedidosTabState();
}

class _PedidosTabState extends ConsumerState<PedidosTab> {
  static const _pagina = 30;

  String _q = '';
  String? _estado;
  DateTimeRange? _rango;
  ClienteFiltro? _cliente;
  SucursalFiltro? _sucursal;
  final List<PedidoResumen> _items = [];
  bool _cargando = false;
  bool _hayMas = true;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _cargar(reiniciar: true);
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
      final items = await ref.read(gerenciaApiProvider).pedidos(
            q: _q,
            estadoSubpedido: _estado,
            desde: _rango?.start,
            hasta: _rango?.end,
            idCliente: _cliente?.id,
            idSucursal: _sucursal?.id,
            limit: _pagina,
            offset: _items.length,
          );
      if (!mounted || token != _token) return;
      setState(() {
        _items.addAll(items);
        _hayMas = items.length == _pagina;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted && token == _token) setState(() => _cargando = false);
    }
  }

  /// Tirar para actualizar: trae la primera página con los mismos filtros y
  /// reemplaza la lista al llegar (no la vacía antes, como Instagram).
  Future<void> _refrescar() async {
    final token = ++_token;
    try {
      final items = await ref.read(gerenciaApiProvider).pedidos(
            q: _q,
            estadoSubpedido: _estado,
            desde: _rango?.start,
            hasta: _rango?.end,
            idCliente: _cliente?.id,
            idSucursal: _sucursal?.id,
            limit: _pagina,
          );
      if (!mounted || token != _token) return;
      setState(() {
        _items
          ..clear()
          ..addAll(items);
        _hayMas = items.length == _pagina;
        _error = null;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    }
  }

  Future<void> _elegirCliente() async {
    final elegido = await showModalBottomSheet<ClienteFiltro>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SelectorCliente(seleccionado: _cliente),
    );
    if (elegido != null && elegido.id != _cliente?.id) {
      _cliente = elegido;
      _sucursal = null; // la sucursal depende del cliente
      _cargar(reiniciar: true);
    }
  }

  Future<void> _elegirSucursal() async {
    final cliente = _cliente;
    if (cliente == null) return;
    final elegido = await showModalBottomSheet<SucursalFiltro?>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _SelectorSucursal(cliente: cliente, seleccionada: _sucursal),
    );
    // `_SucursalTodas` = eligió "Todas las sucursales".
    if (elegido == null) return;
    final nueva = elegido is _SucursalTodas ? null : elegido;
    if (nueva?.id != _sucursal?.id) {
      _sucursal = nueva;
      _cargar(reiniciar: true);
    }
  }

  static const _estados = [
    ('BORRADOR', 'Borrador'),
    ('CONFIRMADO', 'Confirmado'),
    ('PICKING', 'En picking'),
    ('CONTROLADO', 'Controlado'),
    ('EN_CARGA', 'En carga'),
    ('EN_ENTREGA', 'En entrega'),
    ('ENTREGADO', 'Entregado'),
    ('PEND_FACTURAR', 'Por facturar'),
    ('FACTURADO', 'Facturado'),
  ];

  /// "01/11" si es del año actual, "01/11/25" si no (para que el rango entre
  /// completo en la pastilla).
  static String _fechaCorta(DateTime d) {
    final dm = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    return d.year == DateTime.now().year ? dm : '$dm/${(d.year % 100).toString().padLeft(2, '0')}';
  }

  /// Calendario de rango "desde / hasta" con los colores beige.
  Future<void> _elegirFechas() async {
    final hoy = DateTime.now();
    final elegido = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
      initialDateRange: _rango,
      helpText: 'Pedidos creados entre',
      saveText: 'Aplicar',
      cancelText: 'Cancelar',
      fieldStartLabelText: 'Desde',
      fieldEndLabelText: 'Hasta',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          scaffoldBackgroundColor: Tinta.fondoA,
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: Tinta.fuerte,
                onPrimary: Colors.white,
                surface: Tinta.fondoA,
                onSurface: Tinta.fuerte,
                onSurfaceVariant: Tinta.media,
                secondaryContainer: Tinta.borde,
                outlineVariant: Tinta.borde,
              ),
          datePickerTheme: const DatePickerThemeData(
            backgroundColor: Tinta.fondoA,
            surfaceTintColor: Colors.transparent,
            headerBackgroundColor: Tinta.fondoA,
            headerForegroundColor: Tinta.fuerte,
            rangePickerBackgroundColor: Tinta.fondoA,
            rangePickerHeaderBackgroundColor: Tinta.fondoA,
            rangePickerHeaderForegroundColor: Tinta.fuerte,
            rangePickerSurfaceTintColor: Colors.transparent,
            rangeSelectionBackgroundColor: Tinta.borde,
            dividerColor: Tinta.borde,
            todayForegroundColor: WidgetStatePropertyAll(Tinta.fuerte),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
          ),
        ),
        child: child!,
      ),
    );
    if (elegido != null) {
      _rango = elegido;
      _cargar(reiniciar: true);
    }
  }

  /// Hoja con la lista de estados de subpedido.
  Future<void> _elegirEstado() async {
    final elegido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Tinta.fondoA,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: Tinta.borde, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 14, 8, 4),
                child: Text('Estado del subpedido', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Text('Muestra los pedidos que tengan al menos un subpedido en ese estado.',
                    style: TextStyle(fontSize: 12, color: Tinta.media)),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final (valor, label) in [(null, 'Todos los estados'), ..._estados])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: VidrioClaro(
                            radio: 14,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            onTap: () => Navigator.of(ctx).pop(valor ?? ''),
                            child: Row(
                              children: [
                                if (valor != null) ...[
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: colorEstado(valor).$2),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Text(label,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: valor == _estado ? FontWeight.w800 : FontWeight.w500,
                                        color: Tinta.fuerte,
                                      )),
                                ),
                                if (valor == _estado) const Icon(Icons.check_rounded, size: 20, color: Tinta.fuerte),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (elegido == null) return;
    final nuevo = elegido.isEmpty ? null : elegido;
    if (nuevo != _estado) {
      _estado = nuevo;
      _cargar(reiniciar: true);
    }
  }

  bool get _hayFiltros => _rango != null || _estado != null || _cliente != null;

  void _limpiarFiltros() {
    _rango = null;
    _estado = null;
    _cliente = null;
    _sucursal = null;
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
            // Cabecera fija: la lista se tira por debajo de ella (como el
            // feed de Instagram bajo su barra).
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: 'Gerencia · Ventas',
                titulo: 'Pedidos',
                acciones: [
                  MenuFiltros(
                    hayFiltros: _hayFiltros,
                    onFechas: _elegirFechas,
                    onEstado: _elegirEstado,
                    onLimpiar: _limpiarFiltros,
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
                  // Rebote elástico también en Android, para el "tirar para
                  // actualizar" tipo Instagram.
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    refrescoInstagram(onRefresh: _refrescar),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                      sliver: SliverList.list(
                        children: [
                          BuscadorBeige(
                            hint: 'Cliente, código, sucursal o N° de OC',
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
                                  _sucursal = null;
                                  _cargar(reiniciar: true);
                                },
                              ),
                              // La sucursal solo aparece con un cliente elegido.
                              if (_cliente != null)
                                FiltroPastilla(
                                  icono: Icons.place_rounded,
                                  etiqueta: 'Sucursal',
                                  valor: _sucursal?.nombre,
                                  onTap: _elegirSucursal,
                                  onQuitar: () {
                                    _sucursal = null;
                                    _cargar(reiniciar: true);
                                  },
                                ),
                              FiltroPastilla(
                                icono: Icons.date_range_rounded,
                                etiqueta: 'Fecha',
                                valor: _rango == null ? null : '${_fechaCorta(_rango!.start)} - ${_fechaCorta(_rango!.end)}',
                                onTap: _elegirFechas,
                                onQuitar: () {
                                  _rango = null;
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
                            ],
                          ),
                          const SizedBox(height: 16),
                          for (final p in _items) ...[
                            _PedidoCard(p: p),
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
                                  Icon(Icons.receipt_long_outlined, size: 40, color: Tinta.suave),
                                  SizedBox(height: 10),
                                  Text('No hay pedidos con ese filtro', style: TextStyle(color: Tinta.media)),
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

// ───────────────────────── Avance del pedido ─────────────────────────

/// Etapa de cada estado de subpedido, de 0 (recién creado) a 7 (facturado).
int? _etapa(String estado) => switch (estado) {
      'BORRADOR' => 0,
      'CONFIRMADO' => 1,
      'PICKING' || 'EN_PROCESO' => 2,
      'CONTROLADO' => 3,
      'EXPEDIDO' || 'EN_CARGA' => 4,
      'EN_ENTREGA' => 5,
      'ENTREGADO' || 'PEND_CONTROL_GER' || 'PEND_FACTURAR' => 6,
      'FACTURADO' => 7,
      _ => null, // ANULADO u otros: no cuentan
    };

const _etapaMax = 7;

/// Avance (0..1) promedio de los subpedidos activos y el estado "que frena"
/// (el menos avanzado), que es el que se muestra.
(double, String?) _avance(PedidoResumen p) {
  final validos = [
    for (final e in p.estadosSubpedidos)
      if (_etapa(e) != null) (e, _etapa(e)!),
  ];
  if (validos.isEmpty) return (0, null);
  final prom = validos.fold<int>(0, (a, v) => a + v.$2) / validos.length;
  validos.sort((a, b) => a.$2.compareTo(b.$2));
  return (prom / _etapaMax, validos.first.$1);
}

// ───────────────────────── Tarjeta de pedido ─────────────────────────

/// Tarjeta de pedido: arriba "Cliente - Sucursal", abajo cantidad de
/// subpedidos y ETA (en rojo "Atrasado" si ya pasó y no se entregó).
class _PedidoCard extends StatelessWidget {
  const _PedidoCard({required this.p});

  final PedidoResumen p;

  @override
  Widget build(BuildContext context) {
    final anulado = p.estado == 'ANULADO';
    final (_, estadoActual) = _avance(p);
    final atrasado = !anulado &&
        estadoActual != null &&
        (_etapa(estadoActual) ?? 0) < 6 &&
        p.eta != null &&
        p.eta!.isBefore(DateTime.now());
    final n = p.cantidadSubpedidos;

    Widget dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
          ],
        );

    return Opacity(
      opacity: anulado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => context.push('/gerencia/pedido/${p.idPedido}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cliente - Sucursal
            Row(
              children: [
                AvatarCliente(nombre: p.clienteNombre),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: p.clienteNombre,
                          style: const TextStyle(fontWeight: FontWeight.w800, color: Tinta.fuerte),
                        ),
                        TextSpan(
                          text: ' - ${p.sucursalNombre ?? 'Sin sucursal'}',
                          style: const TextStyle(fontWeight: FontWeight.w500, color: Tinta.media),
                        ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, height: 1.25),
                  ),
                ),
                if (anulado) const EstadoChip('ANULADO', compacto: true),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Tinta.borde),
            const SizedBox(height: 10),
            // Cantidad de subpedidos - ETA
            Row(
              children: [
                dato(Icons.layers_outlined, '$n subpedido${n == 1 ? '' : 's'}'),
                const Spacer(),
                if (atrasado)
                  dato(Icons.schedule_rounded, 'ETA ${fFecha(p.eta)} · Atrasado',
                      color: const Color(0xFFBE123C), peso: FontWeight.w800)
                else
                  dato(Icons.event_outlined, p.eta == null ? 'Sin ETA' : 'ETA ${fFecha(p.eta)}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


/// Marcador para "Todas las sucursales" en el selector de sucursal.
class _SucursalTodas extends SucursalFiltro {
  _SucursalTodas() : super(id: 0, nombre: '', activo: true, pedidos: 0);
}

/// Hoja con las sucursales del cliente elegido.
class _SelectorSucursal extends ConsumerWidget {
  const _SelectorSucursal({required this.cliente, this.seleccionada});

  final ClienteFiltro cliente;
  final SucursalFiltro? seleccionada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HojaBeige(
      titulo: 'Sucursal',
      subtitulo: cliente.nombre,
      cuerpo: FutureBuilder<List<SucursalFiltro>>(
        future: ref.read(gerenciaApiProvider).sucursales(cliente.id),
        builder: (context, snap) {
          if (snap.hasError) return Text(describeError(snap.error!), style: const TextStyle(color: Tinta.media));
          if (!snap.hasData) {
            return const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator(color: Tinta.media));
          }
          return Column(
            children: [
              OpcionHoja(
                titulo: 'Todas las sucursales',
                elegido: seleccionada == null,
                onTap: () => Navigator.of(context).pop(_SucursalTodas()),
              ),
              for (final s in snap.data!)
                OpcionHoja(
                  titulo: s.nombre,
                  detalle: '${s.pedidos} pedido${s.pedidos == 1 ? '' : 's'}${s.activo ? '' : ' · inactiva'}',
                  elegido: s.id == seleccionada?.id,
                  onTap: () => Navigator.of(context).pop(s),
                ),
            ],
          );
        },
      ),
    );
  }
}
