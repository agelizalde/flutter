import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_compras_models.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

/// Gerencia · Proveedores (`/gerencia/compras/proveedores`): buscador,
/// pastilla "Con compras" (por defecto activa), refresh tipo Instagram y
/// tarjetas con avatar. Orden: compra más reciente primero.
class ProveedoresScreen extends ConsumerStatefulWidget {
  const ProveedoresScreen({super.key});

  @override
  ConsumerState<ProveedoresScreen> createState() => _ProveedoresScreenState();
}

class _ProveedoresScreenState extends ConsumerState<ProveedoresScreen> {
  static const _pagina = 40;

  String _q = '';
  bool _conCompras = true;
  final List<ProveedorResumen> _items = [];
  bool _cargando = false;
  bool _hayMas = true;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _cargar(reiniciar: true);
  }

  Future<List<ProveedorResumen>> _pedir({int offset = 0}) =>
      ref.read(gerenciaApiProvider).proveedores(q: _q, conCompras: _conCompras, limit: _pagina, offset: offset);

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
      final items = await _pedir(offset: _items.length);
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

  Future<void> _refrescar() async {
    final token = ++_token;
    try {
      final items = await _pedir();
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
              child: const CabeceraBeige(rotulo: 'Gerencia · Compras', titulo: 'Proveedores'),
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
                            hint: 'Razón social, nombre o RUC',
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
                                icono: Icons.receipt_long_rounded,
                                etiqueta: 'Con compras',
                                valor: _conCompras ? 'Con compras' : null,
                                onTap: () {
                                  _conCompras = !_conCompras;
                                  _cargar(reiniciar: true);
                                },
                                onQuitar: () {
                                  _conCompras = false;
                                  _cargar(reiniciar: true);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          for (final p in _items) ...[
                            _ProveedorCard(p: p),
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
                            const VacioBeige(Icons.local_shipping_outlined, 'No hay proveedores con ese filtro'),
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

/// Tarjeta de proveedor: avatar + razón social + RUC/ciudad; abajo OC,
/// última compra y avisos (abiertas, por firmar).
class _ProveedorCard extends StatelessWidget {
  const _ProveedorCard({required this.p});

  final ProveedorResumen p;

  @override
  Widget build(BuildContext context) {
    Widget dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
          ],
        );

    return VidrioClaro(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
      onTap: () => context.push('/gerencia/proveedor/${p.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarCliente(nombre: p.razonSocial),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.razonSocial,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    const SizedBox(height: 1),
                    Text(
                      [?p.comercialDistinto, if (p.ruc != null) 'RUC ${p.ruc}', ?p.ciudad].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Tinta.media),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Tinta.borde),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              dato(Icons.receipt_long_outlined, '${p.cantidadOc} OC'),
              if (p.ultimaOc != null) dato(Icons.event_outlined, 'Última ${fechaPastilla(p.ultimaOc!)}'),
              if (p.abiertas > 0) dato(Icons.lock_open_rounded, '${p.abiertas} abierta${p.abiertas == 1 ? '' : 's'}', color: azulAvance),
              if (p.pendientesFirma > 0)
                dato(Icons.draw_outlined, '${p.pendientesFirma} por firmar',
                    color: const Color(0xFFB45309), peso: FontWeight.w800),
            ],
          ),
        ],
      ),
    );
  }
}
