import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';

/// Ítems de subpedido → ⋮ → Observaciones: la observación con la que se
/// creó el subpedido (fija arriba) + las notas que se fueron dejando, la más
/// nueva primero. Abajo, una caja para dejar una nota nueva.
class SubpedidoObservacionesScreen extends ConsumerStatefulWidget {
  const SubpedidoObservacionesScreen({
    super.key,
    required this.idPedidoSubpedido,
    this.titulo,
  });

  final int idPedidoSubpedido;
  final String? titulo;

  @override
  ConsumerState<SubpedidoObservacionesScreen> createState() =>
      _SubpedidoObservacionesScreenState();
}

class _SubpedidoObservacionesScreenState
    extends ConsumerState<SubpedidoObservacionesScreen> {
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
          .crearObservacionSubpedido(widget.idPedidoSubpedido, texto);
      _ctrl.clear();
      ref.invalidate(subpedidoObservacionesProvider(widget.idPedidoSubpedido));
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Observación guardada')));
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
    final async = ref.watch(
      subpedidoObservacionesProvider(widget.idPedidoSubpedido),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.titulo == null
              ? 'Observaciones'
              : 'Observaciones · ${widget.titulo}',
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(
                  subpedidoObservacionesProvider(widget.idPedidoSubpedido),
                );
                await ref
                    .read(
                      subpedidoObservacionesProvider(
                        widget.idPedidoSubpedido,
                      ).future,
                    )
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
                data: (obs) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (obs.observacionSubpedido != null) ...[
                      _ObsSubpedido(texto: obs.observacionSubpedido!),
                      const SizedBox(height: 14),
                    ],
                    if (obs.notas.isEmpty && obs.observacionSubpedido == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Column(
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 48,
                              color: AppColors.faint,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Este subpedido no tiene observaciones.\nEscribí una abajo si hace falta.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (final n in obs.notas) ...[
                      _NotaTile(nota: n),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
          ),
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
                      maxLines: 4,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Dejar una observación…',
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

/// La observación con la que se creó el subpedido — fija arriba.
class _ObsSubpedido extends StatelessWidget {
  const _ObsSubpedido({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.waBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.waTx.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.push_pin_outlined, size: 16, color: AppColors.waTx),
              SizedBox(width: 6),
              Text(
                'OBSERVACIÓN DEL SUBPEDIDO',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: AppColors.waTx,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            texto,
            style: const TextStyle(fontSize: 14, color: AppColors.text),
          ),
        ],
      ),
    );
  }
}

class _NotaTile extends StatelessWidget {
  const _NotaTile({required this.nota});

  final SubpedidoNota nota;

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
            nota.nota,
            style: const TextStyle(fontSize: 14, color: AppColors.text),
          ),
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
