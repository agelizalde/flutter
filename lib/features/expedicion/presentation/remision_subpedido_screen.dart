import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/descarga/guardar_archivo.dart';
import '../application/expedicion_providers.dart';
import '../domain/expedicion_models.dart';

/// Remisión de un subpedido ya cargado (EN_ENTREGA en adelante). El PDF lo
/// arma el SERVIDOR con el mismo motor que la web y el modelo de remisión
/// del cliente (Ajustes → Operaciones → Remisiones / ficha del cliente) —
/// acá no se edita nada: se descarga o se manda a una impresora de
/// Ajustes → Sistema → Impresoras. La primera vez asigna el N° de remisión.
class RemisionSubpedidoScreen extends ConsumerStatefulWidget {
  const RemisionSubpedidoScreen({super.key, required this.idPedidoSubpedido, this.recienCargado = false});

  final int idPedidoSubpedido;

  /// Se llegó justo después de "Finalizar carga" (muestra el aviso de éxito).
  final bool recienCargado;

  @override
  ConsumerState<RemisionSubpedidoScreen> createState() => _RemisionSubpedidoScreenState();
}

class _RemisionSubpedidoScreenState extends ConsumerState<RemisionSubpedidoScreen> {
  List<ImpresoraRemision> _impresoras = const [];
  int? _idImpresora;
  bool _cargandoImpresoras = true;

  bool _descargando = false;
  bool _imprimiendo = false;
  String? _error;
  String? _ok;

  @override
  void initState() {
    super.initState();
    _cargarImpresoras();
  }

  Future<void> _cargarImpresoras() async {
    try {
      final r = await ref.read(expedicionRepositoryProvider).impresorasRemision();
      if (!mounted) return;
      setState(() {
        _impresoras = r.impresoras;
        _idImpresora = r.impresoras.any((i) => i.idImpresora == r.idDefault) ? r.idDefault : null;
        _cargandoImpresoras = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargandoImpresoras = false;
        _error = describeError(e);
      });
    }
  }

  Future<void> _descargar() async {
    setState(() {
      _descargando = true;
      _error = null;
      _ok = null;
    });
    try {
      final bytes = await ref.read(expedicionRepositoryProvider).remisionPdf(widget.idPedidoSubpedido);
      // Android: guarda y abre con el visor; navegador (Flutter web): descarga.
      final mensaje = await guardarYAbrirArchivo(
        bytes,
        nombre: 'remision_subpedido_${widget.idPedidoSubpedido}.pdf',
        mime: 'application/pdf',
        subcarpeta: 'remisiones',
      );
      if (!mounted) return;
      setState(() => _ok = mensaje);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _descargando = false);
    }
  }

  Future<void> _imprimir() async {
    if (_idImpresora == null) {
      setState(() => _error = 'Elegí una impresora.');
      return;
    }
    setState(() {
      _imprimiendo = true;
      _error = null;
      _ok = null;
    });
    try {
      final nombre = await ref
          .read(expedicionRepositoryProvider)
          .imprimirRemision(widget.idPedidoSubpedido, idImpresora: _idImpresora);
      if (!mounted) return;
      setState(() => _ok = 'Remisión enviada a "$nombre".');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _imprimiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ocupado = _descargando || _imprimiendo;

    return Scaffold(
      appBar: AppBar(title: const Text('Remisión')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.recienCargado) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(12)),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.okTx),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Carga finalizada — el pedido pasó a reparto.',
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.okTx),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          const Text(
            'La remisión sale con el modelo configurado para este cliente. La primera vez se le asigna número.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 18),
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.erBg, borderRadius: BorderRadius.circular(12)),
              child: Text(_error!, style: const TextStyle(color: AppColors.erTx, fontSize: 13)),
            ),
            const SizedBox(height: 14),
          ],
          if (_ok != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(12)),
              child: Text(_ok!, style: const TextStyle(color: AppColors.okTx, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 14),
          ],
          ElevatedButton.icon(
            onPressed: ocupado ? null : _descargar,
            icon: _descargando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.download_outlined),
            label: Text(_descargando ? 'Generando...' : 'Descargar PDF'),
          ),
          const SizedBox(height: 28),
          const Text(
            'IMPRIMIR',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          if (_cargandoImpresoras)
            const Center(child: CircularProgressIndicator())
          else if (_impresoras.isEmpty)
            const Text(
              'No hay impresoras normales (A4) activas. Se cargan en Ajustes → Sistema → Impresoras con tipo "Normal".',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            )
          else ...[
            DropdownButtonFormField<int>(
              initialValue: _idImpresora,
              decoration: const InputDecoration(labelText: 'Impresora'),
              items: [
                for (final i in _impresoras)
                  DropdownMenuItem(value: i.idImpresora, child: Text(i.ip != null ? '${i.nombre} (${i.ip})' : i.nombre)),
              ],
              onChanged: ocupado ? null : (v) => setState(() => _idImpresora = v),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: ocupado || _idImpresora == null ? null : _imprimir,
              icon: _imprimiendo
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.print_outlined),
              label: Text(_imprimiendo ? 'Enviando...' : 'Enviar a impresora'),
            ),
          ],
        ],
      ),
    );
  }
}
