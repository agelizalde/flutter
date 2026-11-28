import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../../domain/gerencia_areas_models.dart';
import '../gerencia_ui.dart' show fMontoCorto;
import 'ventas_card.dart' show PildoraGlass;

/// Tarjeta de Administración del hub (reemplaza a Mantenimiento en el
/// mosaico), en el lenguaje de [VentasCard] — glass sutil, rótulo + acceso —
/// en gris y SIN gráfico: dos cifras, "por cobrar" (facturas emitidas sin
/// cobrar) y "por pagar" (saldo de facturas de compra confirmadas).
class AdministracionCard extends StatelessWidget {
  const AdministracionCard({super.key, required this.tarjeta, required this.alto, this.onTap});

  final AreaTarjeta tarjeta;
  final double alto;
  final VoidCallback? onTap;

  static const _radio = 24.0;

  double _kpi(String clave) => tarjeta.kpi(clave)?.valor ?? 0;

  @override
  Widget build(BuildContext context) {
    final cobrar = _kpi('por_cobrar');
    final pagar = _kpi('por_pagar');
    final holgada = alto >= 150;
    final tamCifra = (alto * 0.13).clamp(18.0, 26.0);

    Widget cifra(String etiqueta, double monto, IconData icono) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icono, size: 12, color: Colors.white.withValues(alpha: 0.7)),
                const SizedBox(width: 4),
                Text(etiqueta,
                    style: TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Colors.white.withValues(alpha: 0.7))),
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                fMontoCorto(monto),
                maxLines: 1,
                style: TextStyle(
                  fontSize: tamCifra,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: Colors.white,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        );

    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [
          BoxShadow(color: const Color(0xFF374151).withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radio),
        child: Stack(
          children: [
            // Fondo gris grafito.
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF6B7280), Color(0xFF2B3340)],
                  ),
                ),
              ),
            ),
            // Una sola luz difusa (glass sutil).
            Positioned(
              top: -80,
              right: -70,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 44, sigmaY: 44),
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFE5E7EB).withValues(alpha: 0.30)),
                ),
              ),
            ),
            // Vidrio: brillo apenas perceptible + borde fino.
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_radio),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, holgada ? 12 : 10, 12, holgada ? 14 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Ícono + acceso arriba y el rótulo en su propia línea: la
                  // tarjeta es angosta y "ADMINISTRACIÓN" no entra al lado
                  // de la flecha sin achicarse de más.
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(Icons.account_balance_outlined, size: 16, color: Colors.white.withValues(alpha: 0.9)),
                      ),
                      const Spacer(),
                      if (onTap != null)
                        const PildoraGlass(circular: true, child: Icon(Icons.north_east_rounded, size: 15, color: Colors.white)),
                    ],
                  ),
                  SizedBox(height: holgada ? 8 : 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('ADMINISTRACIÓN',
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: Colors.white.withValues(alpha: 0.8))),
                  ),
                  const Spacer(),
                  cifra('POR COBRAR', cobrar, Icons.south_west_rounded),
                  SizedBox(height: holgada ? 12 : 6),
                  if (holgada) ...[
                    SizedBox(height: 1, child: CustomPaint(painter: _LineaPunteada())),
                    const SizedBox(height: 12),
                  ],
                  cifra('POR PAGAR', pagar, Icons.north_east_rounded),
                ],
              ),
            ),
            if (onTap != null)
              Positioned.fill(
                child: Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
              ),
          ],
        ),
      ),
    );
  }
}

class _LineaPunteada extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 3, 0.5), p);
    }
  }

  @override
  bool shouldRepaint(covariant _LineaPunteada old) => false;
}
