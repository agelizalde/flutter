import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/parsing.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_areas_models.dart';
import '../../domain/gerencia_models.dart' show MonedaFmt;
import '../gerencia_ui.dart' show fMontoCorto;
import '../widgets/beige.dart';

/// Gerencia · Administración (`/gerencia/administracion`): mismo esquema que
/// Gerencia · Compras en beige, con la tarjeta gris arriba (por cobrar / por
/// pagar) y los accesos F. Compras · Facturación · Pagos · Cobros.
class GerenciaAdministracionScreen extends ConsumerWidget {
  const GerenciaAdministracionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAreaProvider(GerenciaArea.administracion));
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 0),
              sliver: const SliverToBoxAdapter(child: CabeceraBeige(rotulo: 'Gerencia', titulo: 'Administración')),
            ),
            refrescoInstagram(onRefresh: () => ref.refresh(gerenciaAreaProvider(GerenciaArea.administracion).future)),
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
                            onPressed: () => ref.invalidate(gerenciaAreaProvider(GerenciaArea.administracion)),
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
    final r = (d.raw['resumen_administracion'] as Map<String, dynamic>?) ?? const {};
    int n(String k) => (r[k] as num?)?.toInt() ?? 0;
    double m(String k) => parseDouble(r[k]);

    return [
      _ResumenCard(
        porCobrar: m('por_cobrar'),
        facturasPorCobrar: n('facturas_por_cobrar'),
        vencidas: n('facturas_vencidas'),
        porPagar: m('por_pagar'),
        facturasPorPagar: n('facturas_por_pagar'),
      ),
      const RotuloBeige('CONSULTAR'),
      AccesoBeige(
        icono: Icons.receipt_long_rounded,
        color: const Color(0xFFC2410C),
        titulo: 'Compras',
        detalle: '${n('compras_docs_mes')} este mes · ${n('compras_borradores')} borradores',
        valor: '${n('facturas_por_pagar')}',
        valorEtiqueta: 'por pagar',
        onTap: () => context.push('/gerencia/administracion/compras'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.request_page_rounded,
        color: const Color(0xFF1D4ED8),
        titulo: 'Facturación',
        detalle: m('facturado_mes') > 0 ? '${fMontoCorto(m('facturado_mes'))} facturado este mes' : 'Sin facturas este mes',
        valor: '${n('facturas_emitidas_mes')}',
        valorEtiqueta: 'este mes',
        onTap: () => context.push('/gerencia/administracion/facturacion'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.payments_rounded,
        color: const Color(0xFF0F766E),
        titulo: 'Pagos',
        detalle: '${fMontoCorto(m('op_monto_pendiente'))} pendiente · ${n('op_pagadas_mes')} pagadas',
        valor: '${n('op_pendientes')}',
        valorEtiqueta: 'OP pendientes',
        onTap: () => context.push('/gerencia/administracion/pagos'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.savings_rounded,
        color: const Color(0xFF15803D),
        titulo: 'Cobros',
        detalle: [
          if (m('cobrado_mes') > 0) '${fMontoCorto(m('cobrado_mes'))} cobrado' else 'Sin cobros',
          if (n('facturas_vencidas') > 0) '${n('facturas_vencidas')} vencidas',
        ].join(' · '),
        valor: '${n('cobros_mes')}',
        valorEtiqueta: 'este mes',
        alerta: n('facturas_vencidas') > 0,
        onTap: () => context.push('/gerencia/administracion/cobros'),
      ),
    ];
  }
}

/// Tarjeta gris (mismo vidrio que la del hub) con por cobrar y por pagar lado
/// a lado y el saldo neto abajo.
class _ResumenCard extends StatelessWidget {
  const _ResumenCard({
    required this.porCobrar,
    required this.facturasPorCobrar,
    required this.vencidas,
    required this.porPagar,
    required this.facturasPorPagar,
  });

  final double porCobrar;
  final int facturasPorCobrar;
  final int vencidas;
  final double porPagar;
  final int facturasPorPagar;

  static const _radio = 26.0;

  @override
  Widget build(BuildContext context) {
    final neto = porCobrar - porPagar;
    Widget columna(String rotulo, IconData icono, double monto, String detalle, {Color? detalleColor}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icono, size: 13, color: Colors.white.withValues(alpha: 0.7)),
                  const SizedBox(width: 4),
                  Text(rotulo,
                      style: TextStyle(
                          fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.white.withValues(alpha: 0.7))),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  MonedaFmt.gs.formatear(monto),
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: Colors.white,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(detalle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: detalleColor ?? Colors.white.withValues(alpha: 0.7))),
            ],
          ),
        );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [BoxShadow(color: const Color(0xFF374151).withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radio),
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF6B7280), Color(0xFF1F2937)],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -90,
              right: -60,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFE5E7EB).withValues(alpha: 0.28)),
                ),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_radio),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.08), Colors.white.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_balance_outlined, size: 15, color: Colors.white.withValues(alpha: 0.8)),
                      const SizedBox(width: 6),
                      Text('ADMINISTRACIÓN',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Colors.white.withValues(alpha: 0.8))),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      columna(
                        'POR COBRAR',
                        Icons.south_west_rounded,
                        porCobrar,
                        vencidas > 0 ? '$facturasPorCobrar facturas · $vencidas vencidas' : '$facturasPorCobrar facturas',
                        detalleColor: vencidas > 0 ? const Color(0xFFFECACA) : null,
                      ),
                      Container(width: 1, height: 58, margin: const EdgeInsets.symmetric(horizontal: 14), color: Colors.white.withValues(alpha: 0.18)),
                      columna('POR PAGAR', Icons.north_east_rounded, porPagar, '$facturasPorPagar facturas de compra'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text('Saldo neto', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.75))),
                      const Spacer(),
                      Text(
                        '${neto >= 0 ? '+' : '−'}${MonedaFmt.gs.formatear(neto.abs())}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: neto >= 0 ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
