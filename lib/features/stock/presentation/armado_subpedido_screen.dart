import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart' show formatNumeroPy;
import '../application/stock_providers.dart';
import '../domain/stock_models.dart';

/// Stock · Productos en ubicación (armado) → un subpedido: qué tiene en el
/// armado — contenedores (tocando uno se ve lo que hay adentro) y productos
/// sueltos.
class ArmadoSubpedidoScreen extends ConsumerWidget {
  const ArmadoSubpedidoScreen({super.key, required this.idUbicacion, required this.subpedido});

  final int idUbicacion;
  final ArmadoSubpedido subpedido;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clave = (idUbicacion, subpedido.idPedidoSubpedido);
    final async = ref.watch(armadoContenidoProvider(clave));

    return Scaffold(
      appBar: AppBar(title: Text(subpedido.tipoSubpedido ?? 'Subpedido')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(armadoContenidoProvider(clave));
          await ref.read(armadoContenidoProvider(clave).future).then<void>((_) {}, onError: (_) {});
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.all(20),
          children: [
            Text(subpedido.titulo,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text)),
            if (subpedido.codigoPedido != null) ...[
              const SizedBox(height: 2),
              Text(subpedido.codigoPedido!, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            ],
            const SizedBox(height: 18),
            ...async.when(
              loading: () => [
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              ],
              error: (e, _) => [Text(describeError(e), style: const TextStyle(color: AppColors.erTx))],
              data: (c) {
                if (c.contenedores.isEmpty && c.sueltos.isEmpty) {
                  return const [
                    SizedBox(height: 40),
                    Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.faint),
                    SizedBox(height: 10),
                    Text(
                      'Todavía no hay nada de este subpedido en el armado.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
                    ),
                  ];
                }
                return [
                  if (c.contenedores.isNotEmpty) ...[
                    _Titulo('CONTENEDORES (${c.contenedores.length})'),
                    for (final cont in c.contenedores)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ContenedorTile(
                          contenedor: cont,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => _ContenedorScreen(contenedor: cont)),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                  ],
                  if (c.sueltos.isNotEmpty) ...[
                    _Titulo('PRODUCTOS SUELTOS (${c.sueltos.length})'),
                    for (final it in c.sueltos)
                      Padding(padding: const EdgeInsets.only(bottom: 10), child: ArmadoItemTile(item: it)),
                  ],
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo que hay adentro de un contenedor.
class _ContenedorScreen extends StatelessWidget {
  const _ContenedorScreen({required this.contenedor});

  final ArmadoContenedor contenedor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(contenedor.identificador)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _Titulo('${contenedor.items.length} PRODUCTO${contenedor.items.length != 1 ? 'S' : ''} ADENTRO'),
          for (final it in contenedor.items)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: ArmadoItemTile(item: it)),
        ],
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
      ),
    );
  }
}

class _ContenedorTile extends StatelessWidget {
  const _ContenedorTile({required this.contenedor, required this.onTap});

  final ArmadoContenedor contenedor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = contenedor.items.length;
    final resumen = contenedor.items.take(2).map((i) => i.productoNombre).join(', ') + (n > 2 ? '…' : '');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.all_inbox_outlined, color: AppColors.accentDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(contenedor.identificador,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.text)),
                    const SizedBox(height: 2),
                    Text(resumen,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(999)),
                child: Text('$n producto${n != 1 ? 's' : ''}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentDark)),
              ),
              const Icon(Icons.chevron_right, color: AppColors.faint),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un producto en el armado: nombre, cantidad, lote/vencimiento, cómo lo
/// pidió el cliente y si ya se controló.
class ArmadoItemTile extends StatelessWidget {
  const ArmadoItemTile({super.key, required this.item});

  final ArmadoItem item;

  @override
  Widget build(BuildContext context) {
    final controlado = item.estadoItem == 'CONTROLADO';
    final detalle = [
      if (item.lote != null) 'Lote ${item.lote}',
      if (item.vencimiento != null) 'Vence ${item.vencimiento}',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.productoNombre,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
                if (item.productoCliente != null &&
                    item.productoCliente!.toLowerCase() != item.productoNombre.toLowerCase()) ...[
                  const SizedBox(height: 2),
                  Text('Pide: ${item.productoCliente}', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ],
                if (detalle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(detalle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: controlado ? AppColors.okBg : AppColors.waBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    controlado ? 'Controlado' : 'Sin controlar',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: controlado ? AppColors.okTx : AppColors.waTx,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${formatNumeroPy(item.cantidad)} ${item.unidad ?? ''}'.trim(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
          ),
        ],
      ),
    );
  }
}
