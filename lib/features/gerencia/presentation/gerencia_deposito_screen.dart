import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_models.dart' show MonedaFmt;
import 'widgets/beige.dart';
import 'widgets/deposito_card.dart';
import 'widgets/filtros_beige.dart';
import 'widgets/pedido_comun.dart';

/// Gerencia · Depósito (`/gerencia/deposito`): mismo esquema que Gerencia ·
/// Ventas en beige. Arriba la tarjeta verde (recepciones por día, 30 días);
/// debajo los accesos Productos · Recepciones · Mermas · Zonas y ubicaciones,
/// y los lotes vencidos o por vencer con stock.
class GerenciaDepositoScreen extends ConsumerWidget {
  const GerenciaDepositoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAreaProvider(GerenciaArea.deposito));
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 0),
              sliver: const SliverToBoxAdapter(child: CabeceraBeige(rotulo: 'Gerencia', titulo: 'Depósito')),
            ),
            refrescoInstagram(onRefresh: () => ref.refresh(gerenciaAreaProvider(GerenciaArea.deposito).future)),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + pad.bottom),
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
                            onPressed: () => ref.invalidate(gerenciaAreaProvider(GerenciaArea.deposito)),
                            style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  data: (d) => _contenido(context, d),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _contenido(BuildContext context, AreaDetalle d) {
    final r = (d.raw['resumen_deposito'] as Map<String, dynamic>?) ?? const {};
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    int k(String clave) => int.tryParse(d.tarjeta.kpi(clave)?.texto.replaceAll('.', '') ?? '') ?? 0;
    final porVencer = k('por_vencer');
    final vencidos = k('vencidos');
    final ubic = n(r['ubicaciones']);
    final ocup = n(r['ubicaciones_ocupadas']);
    final bloq = n(r['ubicaciones_bloqueadas']);
    final valorMermas = parseDouble(r['mermas_valor_30d']);
    final lotes = d.lista('lotes_por_vencer');
    final hoy = DateTime.now();

    return [
      DepositoCard(tarjeta: d.tarjeta, alto: 210),
      const RotuloBeige('CONSULTAR'),
      AccesoBeige(
        icono: Icons.inventory_2_rounded,
        color: const Color(0xFF047857),
        titulo: 'Productos',
        detalle: '$vencidos lotes vencidos · $porVencer por vencer',
        valor: '${k('productos')}',
        valorEtiqueta: 'con stock',
        alerta: vencidos > 0,
        onTap: () => context.push('/gerencia/productos?tab=1'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.move_to_inbox_rounded,
        color: const Color(0xFF0284C7),
        titulo: 'Recepciones',
        detalle: '${n(r['recepciones_hoy'])} hoy · ${n(r['recepciones_sin_confirmar'])} sin confirmar',
        valor: '${d.tarjeta.serieDias?.total.round() ?? 0}',
        valorEtiqueta: 'en 30 días',
        onTap: () => context.push('/gerencia/deposito/recepciones'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.heart_broken_rounded,
        color: const Color(0xFFBE123C),
        titulo: 'Mermas',
        detalle: valorMermas > 0 ? '${MonedaFmt.gs.formatear(valorMermas)} a costo · 30 días' : 'Últimos 30 días',
        valor: '${n(r['mermas_30d'])}',
        valorEtiqueta: 'registros',
        onTap: () => context.push('/gerencia/deposito/mermas'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.grid_view_rounded,
        color: const Color(0xFF7C3AED),
        titulo: 'Zonas y ubicaciones',
        detalle: [
          '$ubic ubicaciones',
          if (ubic > 0) '${(ocup / ubic * 100).round()}% ocupadas',
          if (bloq > 0) '$bloq bloqueadas',
        ].join(' · '),
        valor: '${n(r['zonas'])}',
        valorEtiqueta: 'zonas',
        alerta: bloq > 0,
        onTap: () => context.push('/gerencia/deposito/zonas'),
      ),
      if (lotes.isNotEmpty) ...[
        RotuloBeige('VENCIDOS Y POR VENCER', trailing: '${vencidos + porVencer} lotes'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (final (i, l) in lotes.take(5).indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _LoteFila(l: l, hoy: hoy),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

class _LoteFila extends StatelessWidget {
  const _LoteFila({required this.l, required this.hoy});

  final Map<String, dynamic> l;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final vence = parseDateOrNull(l['fecha_vencimiento']);
    final dias = vence?.difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;
    final vencido = dias != null && dias < 0;
    final color = vencido ? rojoAlerta : const Color(0xFFB45309);
    return InkWell(
      onTap: l['id_producto'] == null ? null : () => context.push('/gerencia/producto/${l['id_producto']}?tab=1'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(width: 4, height: 32, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${l['producto_nombre'] ?? 'Producto'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text(
                    '${formatNumeroPy(parseDouble(l['cantidad']))} ${l['unidad_simbolo'] ?? ''} · ${l['lote_interno'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                  ),
                ],
              ),
            ),
            Text(
              dias == null
                  ? '—'
                  : vencido
                      ? 'Venció ${fechaPastilla(vence!)}'
                      : (dias == 0 ? 'Vence hoy' : 'En $dias ${dias == 1 ? 'día' : 'días'}'),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
