import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/application/auth_controller.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';

/// Pedido info → ⚙ → Notas: historial de notas del pedido, la más nueva
/// primero. Es el MISMO historial que la web (`pedidos_notas_adm`, modal de
/// /ventas/pedidos/:id → Acciones → Notas): lo que se escribe acá se ve allá
/// y al revés. Desde la app solo texto; los adjuntos cargados en la web se
/// indican con un contador.
///
/// La caja para escribir aparece solo con `pedidos.crear` (mismo permiso que
/// exige `POST /pedidos/notas-adm`); sin él la pantalla es de solo lectura.
class PedidoNotasScreen extends ConsumerStatefulWidget {
  const PedidoNotasScreen({super.key, required this.idPedido, this.codigo});

  final int idPedido;
  final String? codigo;

  @override
  ConsumerState<PedidoNotasScreen> createState() => _PedidoNotasScreenState();
}

class _PedidoNotasScreenState extends ConsumerState<PedidoNotasScreen> {
  final _ctrl = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final texto = _ctrl.text.trim();
    if (texto.isEmpty || _enviando) return;
    setState(() => _enviando = true);
    try {
      await ref
          .read(pedidosRepositoryProvider)
          .crearNotaPedido(widget.idPedido, texto);
      _ctrl.clear();
      ref.invalidate(pedidoNotasProvider(widget.idPedido));
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Nota guardada')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pedidoNotasProvider(widget.idPedido));
    final usuario = ref.watch(authControllerProvider).value;
    final puedeEscribir = usuario?.tienePermiso('pedidos.crear') ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.codigo == null ? 'Notas' : 'Notas · ${widget.codigo}',
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(pedidoNotasProvider(widget.idPedido));
                await ref
                    .read(pedidoNotasProvider(widget.idPedido).future)
                    .then<void>((_) {}, onError: (_) {});
              },
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 60),
                    Center(
                      child: Text(
                        describeError(e),
                        style: const TextStyle(color: AppColors.erTx),
                      ),
                    ),
                  ],
                ),
                data: (notas) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (notas.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 60),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.sticky_note_2_outlined,
                              size: 48,
                              color: AppColors.faint,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              puedeEscribir
                                  ? 'Este pedido no tiene notas.\nEscribí una abajo.'
                                  : 'Este pedido no tiene notas.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (final n in notas) ...[
                      _NotaTile(nota: n),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (puedeEscribir)
            // Caja para escribir — siempre visible abajo, como un chat.
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 4000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Escribir una nota…',
                          counterText: '',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      onPressed: _ctrl.text.trim().isEmpty || _enviando
                          ? null
                          : _enviar,
                      icon: _enviando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                      tooltip: 'Guardar',
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotaTile extends StatelessWidget {
  const _NotaTile({required this.nota});

  final PedidoNota nota;

  @override
  Widget build(BuildContext context) {
    String dos(int n) => n.toString().padLeft(2, '0');
    final f = nota.fecha;
    final meta = [
      nota.usuario,
      if (f != null)
        '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}',
    ].whereType<String>().join(' · ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nota.texto,
            style: const TextStyle(fontSize: 14, color: AppColors.text),
          ),
          if (nota.cantidadAdjuntos > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.attach_file, size: 14, color: AppColors.muted),
                const SizedBox(width: 4),
                Text(
                  '${nota.cantidadAdjuntos} adjunto${nota.cantidadAdjuntos != 1 ? 's' : ''} (ver en la web)',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ],
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              meta,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}
