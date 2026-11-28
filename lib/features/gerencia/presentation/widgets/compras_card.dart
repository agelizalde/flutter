import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../../domain/gerencia_areas_models.dart';
import 'ventas_card.dart' show PildoraGlass;

/// Tarjeta de Compras del hub, en el mismo lenguaje que [VentasCard]
/// ("encabezado + franja", glass sutil) pero en naranja:
///   · rótulo COMPRAS + acceso
///   · cifra: OC creadas en los últimos 7 días
///   · franja con la línea de OC por día (7 días) + eje de días, hoy con brillo.
/// Se adapta al alto que le da la grilla: si es bajita saca el separador y el
/// eje para dejarle lugar al gráfico.
class ComprasCard extends StatelessWidget {
  const ComprasCard({super.key, required this.tarjeta, required this.alto, this.onTap, this.serie});

  final AreaTarjeta tarjeta;
  final double alto;
  final VoidCallback? onTap;

  /// Serie a graficar; por defecto la de 7 días del hub (`serieDias`). La
  /// portada de Compras pasa la de 30 días: con más de 7 puntos el eje pasa a
  /// "fecha inicial · HOY" y solo se marcan los días con OC.
  final AreaSerie? serie;

  static const _radio = 24.0;

  @override
  Widget build(BuildContext context) {
    final serie = this.serie ?? tarjeta.serieDias ?? tarjeta.serie;
    final valores = serie.valores;
    final total = serie.total.round();
    final holgada = alto >= 150;
    final tamCifra = (alto * 0.2).clamp(28.0, 42.0);

    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [
          BoxShadow(color: const Color(0xFFC2410C).withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radio),
        child: Stack(
          children: [
            // Fondo naranja profundo.
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE5750B), Color(0xFFB0360B)],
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
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFDE68A).withValues(alpha: 0.38)),
                ),
              ),
            ),
            // Vidrio: brillo apenas perceptible + borde fino.
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_radio),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Rótulo + acceso.
                  Row(
                    children: [
                      Icon(Icons.shopping_cart_outlined, size: 14, color: Colors.white.withValues(alpha: 0.8)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('COMPRAS',
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                                color: Colors.white.withValues(alpha: 0.8))),
                      ),
                      if (onTap != null)
                        const PildoraGlass(circular: true, child: Icon(Icons.north_east_rounded, size: 15, color: Colors.white)),
                    ],
                  ),
                  SizedBox(height: holgada ? 4 : 2),
                  // Cifra + "OC / 7 días".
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
                            Text('OC',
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
                    const SizedBox(height: 6),
                  ] else
                    const SizedBox(height: 6),
                  // Franja del gráfico: todo el alto que sobra.
                  Expanded(child: CustomPaint(painter: _LineaDiasPainter(valores))),
                  if (holgada && serie.etiquetas.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    if (valores.length <= 7) _EjeDias(etiquetas: serie.etiquetas) else _EjeRango(dias: valores.length),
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

/// Iniciales de los 7 días alineadas con los puntos del gráfico; el último
/// dice HOY.
class _EjeDias extends StatelessWidget {
  const _EjeDias({required this.etiquetas});

  final List<String> etiquetas;

  @override
  Widget build(BuildContext context) {
    final n = etiquetas.length;
    return SizedBox(
      height: 13,
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < n; i++)
              Positioned(
                left: (n == 1 ? c.maxWidth / 2 : _LineaDiasPainter.xDe(i, n, c.maxWidth)) - 14,
                width: 28,
                child: Text(
                  i == n - 1 ? 'HOY' : etiquetas[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: i == n - 1 ? 0.6 : 0,
                    color: i == n - 1 ? Colors.white : Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Eje de series largas: fecha del primer día a la izquierda, HOY a la derecha.
class _EjeRango extends StatelessWidget {
  const _EjeRango({required this.dias});

  final int dias;

  @override
  Widget build(BuildContext context) {
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    final desde = DateTime.now().subtract(Duration(days: dias - 1));
    return Row(
      children: [
        Text('${desde.day} ${meses[desde.month - 1]}',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.6))),
        const Spacer(),
        const Text('HOY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.white)),
      ],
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

/// Línea suave de OC por día con área en degradé, un punto por día y el de
/// hoy con brillo. Sin datos queda una línea plana sobre la base.
class _LineaDiasPainter extends CustomPainter {
  _LineaDiasPainter(this.valores);

  final List<double> valores;

  /// Margen lateral para que los puntos de los extremos no se corten.
  static const _margen = 6.0;

  static double xDe(int i, int n, double ancho) => _margen + (ancho - _margen * 2) * i / (n - 1);

  @override
  void paint(Canvas canvas, Size size) {
    final n = valores.length;
    if (n < 2 || size.height <= 4) return;
    final max = valores.reduce((a, b) => a > b ? a : b);
    const arriba = 6.0;
    const abajo = 4.0;
    final util = size.height - arriba - abajo;
    final puntos = [
      for (var i = 0; i < n; i++)
        Offset(xDe(i, n, size.width), size.height - abajo - (max <= 0 ? 0 : util * valores[i] / max)),
    ];

    // Curva suave. Con pocos puntos: cúbica con tangentes horizontales. Con
    // muchos (30 días): Catmull-Rom con tensión baja, que no "rebota" a cero
    // entre días; los controles se acotan para no salirse de la franja.
    final linea = Path()..moveTo(puntos.first.dx, puntos.first.dy);
    final yMin = arriba;
    final yMax = size.height - abajo;
    for (var i = 1; i < n; i++) {
      final a = puntos[i - 1];
      final b = puntos[i];
      if (n <= 7) {
        final mx = (a.dx + b.dx) / 2;
        linea.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
      } else {
        final p0 = i > 1 ? puntos[i - 2] : a;
        final p3 = i + 1 < n ? puntos[i + 1] : b;
        const t = 0.12;
        final c1 = Offset(a.dx + (b.dx - p0.dx) * t, (a.dy + (b.dy - p0.dy) * t).clamp(yMin, yMax));
        final c2 = Offset(b.dx - (p3.dx - a.dx) * t, (b.dy - (p3.dy - a.dy) * t).clamp(yMin, yMax));
        linea.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, b.dx, b.dy);
      }
    }
    final area = Path.from(linea)
      ..lineTo(puntos.last.dx, size.height)
      ..lineTo(puntos.first.dx, size.height)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.38), Colors.white.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      linea,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < n; i++) {
      final p = puntos[i];
      final esHoy = i == n - 1;
      if (esHoy) {
        canvas.drawCircle(
          p,
          8,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawCircle(p, 4.6, Paint()..color = Colors.white);
        canvas.drawCircle(p, 2.2, Paint()..color = const Color(0xFFC2410C));
      } else if (n <= 7 || valores[i] > 0) {
        // En series largas solo se marcan los días con OC.
        final r = n <= 7 ? 3.4 : 2.6;
        canvas.drawCircle(p, r, Paint()..color = const Color(0xFFD9530F));
        canvas.drawCircle(
          p,
          r,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LineaDiasPainter old) => old.valores != valores;
}
