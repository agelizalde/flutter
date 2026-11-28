import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_areas_models.dart';
import 'gerencia_ui.dart';
import 'widgets/administracion_card.dart';
import 'widgets/compras_card.dart';
import 'widgets/deposito_card.dart';
import 'widgets/personal_card.dart';
import 'widgets/ventas_card.dart';

/// Apariencia de cada área: colores (`GPaleta`), ícono, tipo de mini gráfico
/// y ruta de su portada. Única fuente para el hub y las portadas.
extension GerenciaAreaUi on GerenciaArea {
  (Color, Color) get colores => switch (this) {
        GerenciaArea.ventas => GPaleta.ventas,
        GerenciaArea.compras => GPaleta.compras,
        GerenciaArea.rrhh => GPaleta.rrhh,
        GerenciaArea.deposito => GPaleta.deposito,
        GerenciaArea.mantenimiento => GPaleta.mantenimiento,
        GerenciaArea.administracion => GPaleta.administracion,
      };

  IconData get icono => switch (this) {
        GerenciaArea.ventas => Icons.trending_up,
        GerenciaArea.compras => Icons.shopping_cart_outlined,
        GerenciaArea.rrhh => Icons.groups_outlined,
        GerenciaArea.deposito => Icons.warehouse_outlined,
        GerenciaArea.mantenimiento => Icons.build_outlined,
        GerenciaArea.administracion => Icons.account_balance_outlined,
      };

  /// Línea para series "de flujo" (compras por mes, movimientos por día),
  /// barras para conteos por día/semana/mes.
  bool get graficoLinea => this == GerenciaArea.compras || this == GerenciaArea.deposito;

  String get ruta => '/gerencia/$clave';
}

const _sep = 12.0;

/// Alturas de la grilla calculadas a partir del alto REAL disponible, para
/// que entre siempre en una pantalla sin scroll (teléfonos chicos, barra de
/// navegación de Android, letra agrandada). Proporción base Ventas : alta :
/// baja = 200 : 180 : 124, escalada para llenar el alto; con tope para que
/// en pantallas grandes/tablets no queden tarjetas gigantes.
class _Alturas {
  _Alturas(double disponible) {
    const base = 200.0 + 180.0 + 124.0;
    final util = disponible - _sep * 2;
    final escala = (util / base).clamp(0.6, 1.25);
    ventas = 200 * escala;
    alta = 180 * escala;
    baja = 124 * escala;
  }

  late final double ventas;
  late final double alta;
  late final double baja;
}

/// Gerencia · Inicio (`/gerencia`): central del módulo. Arriba Ventas (la
/// más importante, estilo glass sutil); abajo un mosaico desparejo de dos
/// columnas con alturas alternadas (alta/baja · baja/alta) y anchos
/// distintos. Vive dentro del shell de la app, así que la barra inferior es
/// la del Home.
class GerenciaInicioScreen extends ConsumerWidget {
  const GerenciaInicioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(gerenciaHubProvider);
    final arriba = MediaQuery.paddingOf(context).top + 12;
    const abajo = 14.0;

    return Scaffold(
      backgroundColor: GColors.page,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final alturas = _Alturas(constraints.maxHeight - arriba - abajo);
          return RefreshIndicator(
            onRefresh: () => ref.refresh(gerenciaHubProvider.future),
            // ListView solo para el "tirar para actualizar": el contenido
            // está calculado para entrar justo, no scrollea.
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, arriba, 16, abajo),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                hub.when(
                  loading: () => const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator())),
                  error: (e, _) => GError(mensaje: describeError(e), onRetry: () => ref.invalidate(gerenciaHubProvider)),
                  data: (h) {
                    Widget bloque(GerenciaArea a, double alto) {
                      final t = h.areas[a];
                      if (t == null) return SizedBox(height: alto);
                      if (a == GerenciaArea.compras) {
                        return ComprasCard(tarjeta: t, alto: alto, onTap: () => context.push(a.ruta));
                      }
                      if (a == GerenciaArea.administracion) {
                        return AdministracionCard(tarjeta: t, alto: alto, onTap: () => context.push(a.ruta));
                      }
                      if (a == GerenciaArea.deposito) {
                        return DepositoCard(tarjeta: t, alto: alto, onTap: () => context.push(a.ruta));
                      }
                      if (a == GerenciaArea.rrhh) {
                        return PersonalCard(tarjeta: t, alto: alto, onTap: () => context.push(a.ruta));
                      }
                      return _AreaBloque(area: a, tarjeta: t, alto: alto);
                    }

                    final ventas = h.areas[GerenciaArea.ventas];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ventas != null)
                          VentasCard(
                            tarjeta: ventas,
                            alto: alturas.ventas,
                            onTap: () => context.push(GerenciaArea.ventas.ruta),
                          )
                        else
                          SizedBox(height: alturas.ventas),
                        const SizedBox(height: _sep),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 11,
                              child: Column(
                                children: [
                                  bloque(GerenciaArea.compras, alturas.alta),
                                  const SizedBox(height: _sep),
                                  bloque(GerenciaArea.deposito, alturas.baja),
                                ],
                              ),
                            ),
                            const SizedBox(width: _sep),
                            Expanded(
                              flex: 9,
                              child: Column(
                                children: [
                                  bloque(GerenciaArea.rrhh, alturas.baja),
                                  const SizedBox(height: _sep),
                                  bloque(GerenciaArea.administracion, alturas.alta),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Bloque de área del mosaico. Elige cuánto mostrar según su [alto]:
/// completo (cifra + etiqueta + gráfico + pie), compacto (cifra y etiqueta
/// en fila + gráfico bajito) o mínimo (solo cifra y etiqueta).
class _AreaBloque extends StatelessWidget {
  const _AreaBloque({required this.area, required this.tarjeta, required this.alto});

  final GerenciaArea area;
  final AreaTarjeta tarjeta;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final principal = tarjeta.kpis.isNotEmpty ? tarjeta.kpis.first : null;
    final secundario = tarjeta.kpis.length > 1 ? tarjeta.kpis[1] : null;
    final completo = alto >= 168;
    final conGrafico = alto >= 118;
    final altoGrafico = completo ? (alto * 0.2).clamp(32.0, 48.0) : 22.0;
    final grafico = area.graficoLinea
        ? GMiniLinea(valores: tarjeta.serie.valores, alto: altoGrafico)
        : GMiniBarras(valores: tarjeta.serie.valores, alto: altoGrafico);

    final encabezado = Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(9)),
          child: Icon(area.icono, size: 16, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(area.titulo, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
        const Icon(Icons.north_east_rounded, size: 15, color: Colors.white70),
      ],
    );

    final cifraEnFila = principal == null
        ? const SizedBox.shrink()
        : Row(
            children: [
              Text(principal.texto,
                  style: const TextStyle(fontSize: 26, height: 1.0, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.6)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(principal.etiqueta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, height: 1.15, color: Colors.white70)),
              ),
            ],
          );

    return GBentoBase(
      colores: area.colores,
      icono: area.icono,
      onTap: () => context.push(area.ruta),
      child: SizedBox(
        height: alto - 32, // GBentoBase tiene padding 16
        child: completo
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  encabezado,
                  const SizedBox(height: 10),
                  if (principal != null) ...[
                    Text(principal.texto,
                        style: const TextStyle(fontSize: 30, height: 1.0, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.8)),
                    const SizedBox(height: 2),
                    Text(principal.etiqueta,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                  ],
                  const Spacer(),
                  grafico,
                  if (secundario != null) ...[
                    const SizedBox(height: 6),
                    Text('${secundario.texto} ${secundario.etiqueta}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  encabezado,
                  const Spacer(),
                  cifraEnFila,
                  if (conGrafico) ...[const SizedBox(height: 8), grafico],
                ],
              ),
      ),
    );
  }
}
