import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_compras_models.dart';
import 'widgets/beige.dart';
import 'widgets/compras_card.dart';

/// Gerencia · Compras (`/gerencia/compras`): mismo esquema que Gerencia ·
/// Ventas, en beige. Arriba la tarjeta naranja (OC por día de los últimos
/// 30 días); debajo los accesos Órdenes de compra y Proveedores, y las OC
/// que esperan firma.
class GerenciaComprasScreen extends ConsumerWidget {
  const GerenciaComprasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAreaProvider(GerenciaArea.compras));
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 0),
              sliver: const SliverToBoxAdapter(child: CabeceraBeige(rotulo: 'Gerencia', titulo: 'Compras')),
            ),
            refrescoInstagram(onRefresh: () => ref.refresh(gerenciaAreaProvider(GerenciaArea.compras).future)),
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
                            onPressed: () => ref.invalidate(gerenciaAreaProvider(GerenciaArea.compras)),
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
    final r = (d.raw['resumen_compras'] as Map<String, dynamic>?) ?? const {};
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final porEstado = (r['oc_por_estado'] as Map<String, dynamic>?) ?? const {};
    final porFirmar = n(porEstado['PENDIENTE_FIRMA']);
    final pendientes =
        ((r['pendientes_firma'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(OcResumen.fromJson).toList();
    final serie30 = d.raw['serie_30d'] is Map<String, dynamic>
        ? AreaSerie.fromJson(d.raw['serie_30d'] as Map<String, dynamic>)
        : null;

    return [
      ComprasCard(tarjeta: d.tarjeta, alto: 210, serie: serie30),
      const RotuloBeige('CONSULTAR'),
      AccesoBeige(
        icono: Icons.receipt_long_rounded,
        color: const Color(0xFFC2410C),
        titulo: 'Órdenes de compra',
        detalle: '$porFirmar por firmar · ${n(porEstado['BORRADOR'])} en borrador',
        valor: '${n(porEstado['APROBADO'])}',
        valorEtiqueta: 'abiertas',
        alerta: porFirmar > 0,
        onTap: () => context.push('/gerencia/compras/ordenes'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.local_shipping_rounded,
        color: const Color(0xFF0F766E),
        titulo: 'Proveedores',
        detalle: [
          '${n(r['proveedores_con_oc_30d'])} con OC en 30 días',
          if (n(r['proveedores_nuevos_30d']) > 0) '${n(r['proveedores_nuevos_30d'])} nuevos',
        ].join(' · '),
        valor: '${n(r['proveedores_activos'])}',
        valorEtiqueta: 'activos',
        onTap: () => context.push('/gerencia/compras/proveedores'),
      ),
      if (pendientes.isNotEmpty) ...[
        RotuloBeige('ESPERAN FIRMA', trailing: porFirmar > pendientes.length ? '$porFirmar en total' : null),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (final (i, oc) in pendientes.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _PorFirmarFila(oc: oc),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

/// OC pendiente de firma: proveedor, código y hace cuántos días espera.
class _PorFirmarFila extends StatelessWidget {
  const _PorFirmarFila({required this.oc});

  final OcResumen oc;

  @override
  Widget build(BuildContext context) {
    final dias = oc.creadoEn == null ? null : DateTime.now().difference(oc.creadoEn!).inDays;
    return InkWell(
      onTap: () => context.push('/gerencia/orden-compra/${oc.idOc}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 32,
              decoration: BoxDecoration(color: const Color(0xFFD97706), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(oc.proveedor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text('${oc.codigo} · ${oc.moneda.formatear(oc.total)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                ],
              ),
            ),
            Text(
              dias == null ? '—' : (dias == 0 ? 'Hoy' : '$dias ${dias == 1 ? 'día' : 'días'}'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
            ),
          ],
        ),
      ),
    );
  }
}
