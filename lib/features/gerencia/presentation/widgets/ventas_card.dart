import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../../domain/gerencia_areas_models.dart';
import '../gerencia_ui.dart';

/// Tarjeta de Ventas del hub — distribución "encabezado + franja":
///   · fila superior: rótulo VENTAS y acceso
///   · fila de datos: cifra de subpedidos + "subpedidos" + pastilla
///     "En curso" con punto verde que late, alineados en una línea
///   · franja de gráfico de 30 días debajo, sin superposiciones (lo
///     facturado en verde, la barra de hoy con brillo) + eje "fecha · HOY".
/// Glass sutil: fondo azul profundo, una sola luz difusa y borde fino.
class VentasCard extends StatelessWidget {
  const VentasCard({super.key, required this.tarjeta, required this.alto, this.onTap});

  final AreaTarjeta tarjeta;
  final double alto;
  final VoidCallback? onTap;

  static const _radio = 26.0;

  @override
  Widget build(BuildContext context) {
    final enCurso = tarjeta.kpi('en_curso')?.texto ?? (tarjeta.kpis.isNotEmpty ? tarjeta.kpis.first.texto : '0');
    final valores = tarjeta.serie.valores;
    final desde = DateTime.now().subtract(Duration(days: valores.isEmpty ? 0 : valores.length - 1));
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    // En pantallas bajas la cifra se achica un poco para dejarle lugar al gráfico.
    final tamCifra = (alto * 0.26).clamp(40.0, 58.0);

    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [
          BoxShadow(color: const Color(0xFF1D4ED8).withValues(alpha: 0.20), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radio),
        child: Stack(
          children: [
            // Fondo profundo.
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0B1E57), Color(0xFF1838A6)],
                  ),
                ),
              ),
            ),
            // Una sola luz difusa (glass sutil).
            Positioned(
              top: -90,
              right: -60,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF60A5FA).withValues(alpha: 0.45)),
                ),
              ),
            ),
            // Vidrio: brillo apenas perceptible + borde fino.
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
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Rótulo + acceso.
                  Row(
                    children: [
                      Icon(Icons.show_chart_rounded, size: 15, color: Colors.white.withValues(alpha: 0.75)),
                      const SizedBox(width: 6),
                      Text('VENTAS',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Colors.white.withValues(alpha: 0.75))),
                      const Spacer(),
                      if (onTap != null)
                        const PildoraGlass(circular: true, child: Icon(Icons.north_east_rounded, size: 15, color: Colors.white))
                      else
                        const SizedBox(height: 32),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Datos: cifra + "subpedidos" a la izquierda, "En curso" a la derecha.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        enCurso,
                        style: TextStyle(
                          fontSize: tamCifra,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                          color: Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: EdgeInsets.only(top: tamCifra * 0.3),
                        child: Text('subpedidos',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.7))),
                      ),
                      const Spacer(),
                      const EnCursoLatido(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Separador punteado.
                  SizedBox(height: 1, child: CustomPaint(painter: _LineaPunteada())),
                  const SizedBox(height: 10),
                  // Franja de gráfico: ocupa todo el alto que sobra.
                  Expanded(child: CustomPaint(painter: _BarrasPainter(valores, tarjeta.serie.facturados))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('${desde.day} ${meses[desde.month - 1]}',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.55))),
                      const Spacer(),
                      const Text('HOY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.white)),
                    ],
                  ),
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
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 3, 0.5), p);
    }
  }

  @override
  bool shouldRepaint(covariant _LineaPunteada old) => false;
}

/// Pastilla "En curso" con un punto verde que late (anillo que se expande y
/// se desvanece en loop).
class EnCursoLatido extends StatefulWidget {
  const EnCursoLatido({super.key});

  @override
  State<EnCursoLatido> createState() => EnCursoLatidoState();
}

class EnCursoLatidoState extends State<EnCursoLatido> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PildoraGlass(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = Curves.easeOut.transform(_ctrl.value);
                return Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Transform.scale(
                      scale: 1 + t * 1.6,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: GPaleta.verdeFacturado.withValues(alpha: 0.55 * (1 - t)),
                        ),
                      ),
                    ),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: GPaleta.verdeFacturado,
                        boxShadow: [BoxShadow(color: GPaleta.verdeFacturado.withValues(alpha: 0.8), blurRadius: 6)],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(width: 6),
          const Text('En curso', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
        ],
      ),
    );
  }
}

class PildoraGlass extends StatelessWidget {
  const PildoraGlass({super.key, required this.child, this.circular = false});

  final Widget child;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: circular ? 32 : null,
      height: 32,
      padding: circular ? null : const EdgeInsets.symmetric(horizontal: 11),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: child,
    );
  }
}

/// Barras de 30 días: degradé blanco (sin facturar) con la parte facturada en
/// verde desde la base y brillo en la de hoy. Tope de ancho para que con
/// pocos datos no queden bloques.
class _BarrasPainter extends CustomPainter {
  _BarrasPainter(this.valores, this.facturados);

  final List<double> valores;
  final List<double>? facturados;

  @override
  void paint(Canvas canvas, Size size) {
    if (valores.isEmpty || size.height <= 0) return;
    final max = valores.reduce((a, b) => a > b ? a : b);
    var gap = valores.length > 16 ? 3.0 : 6.0;
    var ancho = (size.width - gap * (valores.length - 1)) / valores.length;
    const anchoMax = 16.0;
    if (ancho > anchoMax && valores.length > 1) {
      ancho = anchoMax;
      gap = (size.width - anchoMax * valores.length) / (valores.length - 1);
    }
    final radio = Radius.circular(ancho / 2);
    const verdeA = Color(0xFF86EFAC);
    const verdeB = Color(0xFF22C55E);

    for (var i = 0; i < valores.length; i++) {
      final v = valores[i];
      final x = i * (ancho + gap);
      final esHoy = i == valores.length - 1;
      if (v <= 0 || max <= 0) {
        canvas.drawCircle(
          Offset(x + ancho / 2, size.height - 2),
          esHoy ? 2.4 : 1.6,
          Paint()..color = Colors.white.withValues(alpha: esHoy ? 0.9 : 0.3),
        );
        continue;
      }
      final h = 6 + (size.height - 6) * v / max;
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
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
        );
      }
      canvas.drawRRect(
        barra,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: esHoy ? 1.0 : 0.85),
              Colors.white.withValues(alpha: esHoy ? 0.8 : 0.35),
            ],
          ).createShader(rect),
      );

      final f = facturados != null && i < facturados!.length ? facturados![i] : 0.0;
      if (f > 0) {
        final hf = h * (f >= v ? 1 : f / v);
        final rf = Rect.fromLTWH(x, size.height - hf, ancho, hf);
        canvas.save();
        canvas.clipRRect(barra);
        canvas.drawRect(
          rf,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [verdeA, verdeB],
            ).createShader(rf),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarrasPainter old) => old.valores != valores || old.facturados != facturados;
}
