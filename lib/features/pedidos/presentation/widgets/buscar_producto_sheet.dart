import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../stock/application/stock_providers.dart';
import '../../../stock/domain/stock_models.dart';

/// Buscador de productos (todos, incluidos servicios) para elegir el
/// reemplazo. Devuelve el `ProductoSimple` elegido.
class BuscarProductoSheet extends ConsumerStatefulWidget {
  const BuscarProductoSheet({super.key});

  @override
  ConsumerState<BuscarProductoSheet> createState() =>
      _BuscarProductoSheetState();
}

class _BuscarProductoSheetState extends ConsumerState<BuscarProductoSheet> {
  Timer? _debounce;
  bool _cargando = false;
  String? _error;
  List<ProductoSimple> _resultados = [];

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _buscar(q.trim()),
    );
  }

  Future<void> _buscar(String q) async {
    if (q.length < 2) {
      setState(() => _resultados = []);
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(productosApiProvider)
          .buscar(q: q, manejaStock: null);
      if (!mounted) return;
      setState(() => _resultados = r);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.faint,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Buscar producto',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _onChanged,
              ),
            ),
            if (_cargando) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.erTx),
                ),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: _resultados.length,
                itemBuilder: (context, i) {
                  final p = _resultados[i];
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.accentSoft,
                      child: Icon(
                        Icons.inventory_2_outlined,
                        color: AppColors.accentDark,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      p.nombre,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [
                        p.codigoInterno,
                        p.unidadSimbolo,
                      ].where((s) => s.isNotEmpty).join(' · '),
                    ),
                    onTap: () => Navigator.of(context).pop(p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
