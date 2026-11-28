import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/widgets/barcode_scanner_screen.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_models.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

/// Buscar un producto puntual para ver su historial (Compras / Stock /
/// Movimientos), estilo beige. Busca por nombre, código interno, SKU o código
/// de barras exacto (el escáner manda el código como texto de búsqueda).
class ProductosTab extends ConsumerStatefulWidget {
  const ProductosTab({super.key, this.tabInicial = 0});

  /// Sección con la que abre el historial: 0 Compras (desde Compras), 1 Stock
  /// (desde Depósito).
  final int tabInicial;

  @override
  ConsumerState<ProductosTab> createState() => _ProductosTabState();
}

class _ProductosTabState extends ConsumerState<ProductosTab> {
  String _q = '';
  List<ProductoGerencia> _items = const [];
  bool _cargando = false;
  String? _error;
  int _token = 0;

  Future<void> _buscar(String q) async {
    _q = q;
    final token = ++_token;
    if (q.isEmpty) {
      setState(() {
        _items = const [];
        _error = null;
        _cargando = false;
      });
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final items = await ref.read(gerenciaApiProvider).productos(q);
      if (!mounted || token != _token) return;
      setState(() => _items = items);
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted && token == _token) setState(() => _cargando = false);
    }
  }

  Future<void> _escanear() async {
    final codigo = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (codigo == null || !mounted) return;
    await _buscar(codigo.trim());
    // Escaneo con un único resultado → directo al historial.
    if (mounted && _items.length == 1) {
      context.push('/gerencia/producto/${_items.first.idProducto}?tab=${widget.tabInicial}');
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
              child: Column(
                children: [
                  CabeceraBeige(
                    rotulo: widget.tabInicial == 0 ? 'Gerencia · Compras' : 'Gerencia · Depósito',
                    titulo: 'Historial de productos',
                    acciones: [BotonBeige(icono: Icons.qr_code_scanner_rounded, onTap: _escanear)],
                  ),
                  const SizedBox(height: 12),
                  BuscadorBeige(hint: 'Nombre, código o SKU', onChanged: _buscar),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + pad.bottom),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media)),
                    )
                  else if (_error != null)
                    VidrioClaro(
                      child: Column(
                        children: [
                          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                          TextButton(
                            onPressed: () => _buscar(_q),
                            style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  else if (_q.isEmpty)
                    const VacioBeige(
                      Icons.manage_search_rounded,
                      'Buscá un producto o escaneá su código para ver sus compras, su stock y sus movimientos',
                    )
                  else if (_items.isEmpty)
                    const VacioBeige(Icons.search_off_rounded, 'Sin resultados')
                  else ...[
                    RotuloBeige('Resultados', trailing: '${_items.length}'),
                    for (final p in _items) ...[
                      _ProductoCard(p: p, tab: widget.tabInicial),
                      const SizedBox(height: 10),
                    ],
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

class _ProductoCard extends StatelessWidget {
  const _ProductoCard({required this.p, required this.tab});

  final ProductoGerencia p;
  final int tab;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/gerencia/producto/${p.idProducto}?tab=$tab'),
      child: VidrioClaro(
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Tinta.fondoB, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.inventory_2_outlined, color: Tinta.fuerte, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.nombre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [p.codigo, if (p.marca != null && p.marca!.trim().isNotEmpty && p.marca!.trim() != '-') p.marca!.trim(), if (!p.activo) 'Inactivo'].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.activo ? Tinta.media : rojoAlerta),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(p.cant(p.stockTotal),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                const Text('en stock', style: TextStyle(fontSize: 10.5, color: Tinta.suave)),
              ],
            ),
            const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
          ],
        ),
      ),
    );
  }
}
