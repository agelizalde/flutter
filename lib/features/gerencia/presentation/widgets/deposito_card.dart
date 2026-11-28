import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../../domain/gerencia_areas_models.dart';
import 'ventas_card.dart' show PildoraGlass;

/// Tarjeta de Depósito del hub, en el lenguaje de [VentasCard] (glass sutil,
/// rótulo + acceso, cifra, franja de barras con hoy brillando) en verde.
/// Cifra = recepciones de los últimos 30 días; barras = recepciones por día
/// (`serie_dias` del área depósito). Si la tarjeta es bajita, saca el
/// separador y el eje para dejarle lugar a las barras.
class DepositoCard extends StatelessWidget {
  const DepositoCard({super.key, required this.tarjeta, required this.alto, this.onTap});

  final AreaTarjeta tarjeta;
  final double alto;
  final VoidCallback? onTap;

  static const _radio = 24.0;

  @override
  Widget build(BuildContext context) {
    final serie = tarjeta.serieDias ?? tarjeta.serie;
    final valores = serie.valores;
    final total = serie.total.round();
    final holgada = alto >= 150;
    final tamCifra = (alto * 0.22).clamp(26.0, 40.0);
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    final desde = DateTime.now().subtract(Duration(days: valores.isEmpty ? 0 : valores.length - 1));

    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [
          BoxShadow(color: const Color(0xFF047857).withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radio),
        child: Stack(
          children: [
            // Fondo verde profundo.
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0B8F63), Color(0xFF065F46)],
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
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFA7F3D0).withValues(alpha: 0.30)),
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
              padding: EdgeInsets.fromLTRB(16, holgada ? 12 : 10, 12, holgada ? 10 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Rótulo + acceso.
                  Row(
                    children: [
                      Icon(Icons.warehouse_outlined, size: 14, color: Colors.white.withValues(alpha: 0.8)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('DEPÓSITO',
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                  color: Colors.white.withValues(alpha: 0.8))),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (onTap != null)
                        const PildoraGlass(circular: true, child: Icon(Icons.north_east_rounded, size: 15, color: Colors.white)),
                    ],
                  ),
                  SizedBox(height: holgada ? 4 : 2),
                  // Cifra + "recepciones / 30 días".
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '$total',
                        style: TextStyle(
                          fontSize: tamCifra,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          color: Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(total == 1 ? 'recepción' : 'recepciones',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
                            Text('últimos ${valores.length} días',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.75))),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (holgada) ...[
                    const SizedBox(height: 8),
                    SizedBox(height: 1, child: CustomPaint(painter: _LineaPunteada())),
                    const SizedBox(height: 8),
                  ] else
                    const SizedBox(height: 6),
                  // Franja de barras: todo el alto que sobra.
                  Expanded(child: CustomPaint(painter: _BarrasPainter(valores))),
                  if (holgada) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Text('${desde.day} ${meses[desde.month - 1]}',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.6))),
                        const Spacer(),
                        const Text('HOY',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.white)),
                      ],
                    ),
                  ],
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

/// Barras por día (como las de Ventas): degradé blanco, puntito en los días
/// sin recepciones y brillo en la de hoy.
class _BarrasPainter extends CustomPainter {
  _BarrasPainter(this.valores);

  final List<double> valores;

  @override
  void paint(Canvas canvas, Size size) {
    if (valores.isEmpty || size.height <= 0) return;
    final max = valores.reduce((a, b) => a > b ? a : b);
    var gap = valores.length > 16 ? 2.5 : 5.0;
    var ancho = (size.width - gap * (valores.length - 1)) / valores.length;
    const anchoMax = 12.0;
    if (ancho > anchoMax && valores.length > 1) {
      ancho = anchoMax;
      gap = (size.width - anchoMax * valores.length) / (valores.length - 1);
    }
    final radio = Radius.circular(ancho / 2);

    for (var i = 0; i < valores.length; i++) {
      final v = valores[i];
      final x = i * (ancho + gap);
      final esHoy = i == valores.length - 1;
      if (v <= 0 || max <= 0) {
        canvas.drawCircle(
          Offset(x + ancho / 2, size.height - 2),
          esHoy ? 2.2 : 1.4,
          Paint()..color = Colors.white.withValues(alpha: esHoy ? 0.9 : 0.3),
        );
        continue;
      }
      final h = 5 + (size.height - 5) * v / max;
      final rect = Rect.fromLTWH(x, size.height - h, ancho, h);
      final barra = RRect.fromRectAndCorners(
        rect,
        topLeft: radio,
        topRight: radio,
        bottomLeft: const Radius.circular(2),
        bottomRight: const Radius.circular(2),
      );
      if (esHoy) {
        canvas.drawRRect(
          barra,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      canvas.drawRRect(
        barra,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: esHoy ? 1.0 : 0.9),
              Colors.white.withValues(alpha: esHoy ? 0.8 : 0.4),
            ],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarrasPainter old) => old.valores != valores;
}
