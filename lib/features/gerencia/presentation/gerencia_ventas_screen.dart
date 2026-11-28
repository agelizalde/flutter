import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_models.dart';
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/ventas_card.dart';

/// Gerencia · Ventas (`/gerencia/ventas`): misma estética que la tarjeta de
/// Ventas del hub (azul profundo + vidrio sutil) llevada a toda la pantalla.
/// Arriba la tarjeta (en curso + 30 días); debajo los 3 accesos de vidrio
/// —Pedidos, Presupuestos, Listas de precios— cada uno con su dato clave, y
/// los subpedidos atrasados.
class GerenciaVentasScreen extends ConsumerWidget {
  const GerenciaVentasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAreaProvider(GerenciaArea.ventas));

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child:           RefreshIndicator(
            onRefresh: () => ref.refresh(gerenciaAreaProvider(GerenciaArea.ventas).future),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 24),
              children: [
                const CabeceraBeige(rotulo: 'Gerencia', titulo: 'Ventas'),
                const SizedBox(height: 16),
                ...async.when(
                  loading: () => [
                    const Padding(
                      padding: EdgeInsets.all(60),
                      child: Center(child: CircularProgressIndicator(color: Tinta.fuerte)),
                    ),
                  ],
                  error: (e, _) => [
                    VidrioClaro(
                      child: Column(
                        children: [
                          Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                          TextButton(
                            onPressed: () => ref.invalidate(gerenciaAreaProvider(GerenciaArea.ventas)),
                            style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  data: (d) => _contenido(context, d),
                ),
              ],
            ),
          ),
      ),
    );
  }

  List<Widget> _contenido(BuildContext context, AreaDetalle d) {
    final r = d.resumenVentas;
    final listas = (d.raw['listas'] as Map<String, dynamic>?) ?? const {};
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final pe = r?.presupuestosPorEstado ?? const {};

    return [
      VentasCard(tarjeta: d.tarjeta, alto: 210),
      const RotuloBeige('CONSULTAR'),
      AccesoBeige(
        icono: Icons.receipt_long_rounded,
        color: const Color(0xFF0284C7),
        titulo: 'Pedidos',
        detalle: '${r?.atrasadosTotal ?? 0} atrasados · ${r?.subpedidosPendFacturar ?? 0} por facturar',
        valor: '${r?.subpedidosEnCurso ?? 0}',
        valorEtiqueta: 'en curso',
        onTap: () => context.push('/gerencia/ventas/pedidos'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.request_quote_rounded,
        color: const Color(0xFF7C3AED),
        titulo: 'Presupuestos',
        detalle: '${pe['APROBADA'] ?? 0} aprobados · ${pe['BORRADOR'] ?? 0} en borrador',
        valor: '${pe['ENVIADA'] ?? 0}',
        valorEtiqueta: 'enviados',
        onTap: () => context.push('/gerencia/ventas/presupuestos'),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.sell_rounded,
        color: const Color(0xFF059669),
        titulo: 'Listas de precios',
        detalle: '${n(listas['por_vencer'])} por vencer · ${n(listas['vencidas'])} vencidas',
        valor: '${n(listas['vigentes'])}',
        valorEtiqueta: 'vigentes',
        alerta: n(listas['por_vencer']) > 0,
        onTap: () => context.push('/gerencia/ventas/listas-precio'),
      ),
      if (r != null && r.atrasados.isNotEmpty) ...[
        RotuloBeige('REQUIEREN ATENCIÓN', trailing: r.atrasadosTotal > 3 ? '${r.atrasadosTotal} en total' : null),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (final (i, a) in r.atrasados.take(3).indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _AtrasadoFila(a: a),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

class _AtrasadoFila extends StatelessWidget {
  const _AtrasadoFila({required this.a});

  final SubpedidoAtrasado a;

  @override
  Widget build(BuildContext context) {
    final dias = a.eta == null ? null : DateTime.now().difference(a.eta!).inDays;
    return InkWell(
      onTap: () => context.push('/gerencia/pedido/${a.idPedido}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 32,
              decoration: BoxDecoration(color: const Color(0xFFE11D48), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.cliente,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text('${a.codigoPedido} · ${etiquetaEstado(a.estado)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                ],
              ),
            ),
            Text(
              dias == null ? '—' : (dias == 0 ? 'Hoy' : '$dias ${dias == 1 ? 'día' : 'días'}'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFBE123C)),
            ),
          ],
        ),
      ),
    );
  }
}
