import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../../domain/gerencia_areas_models.dart';
import '../../domain/gerencia_personal_models.dart';
import 'ventas_card.dart' show PildoraGlass;

/// Tarjeta de Personal del hub, en el lenguaje de [VentasCard] (glass sutil,
/// rótulo + acceso, cifra grande) pero en violeta y SIN gráfico: solo la
/// cantidad de trabajadores activos = personas no dadas de baja
/// (`usuarios.es_persona = 1 AND activo = 1`, mismo criterio que el informe
/// de RRHH), no los que están trabajando en este momento.
class PersonalCard extends StatelessWidget {
  const PersonalCard({super.key, required this.tarjeta, required this.alto, this.onTap});

  final AreaTarjeta tarjeta;
  final double alto;
  final VoidCallback? onTap;

  static const _radio = 24.0;

  @override
  Widget build(BuildContext context) {
    final activos = tarjeta.kpi('activos')?.texto ?? (tarjeta.kpis.isNotEmpty ? tarjeta.kpis.first.texto : '0');
    final tamCifra = (alto * 0.3).clamp(26.0, 46.0);
    final holgada = alto >= 120;

    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [
          BoxShadow(color: const Color(0xFF6D28D9).withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radio),
        child: Stack(
          children: [
            // Fondo violeta profundo.
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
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
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFC4B5FD).withValues(alpha: 0.45)),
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
                  // Rótulo + acceso.
                  Row(
                    children: [
                      Icon(Icons.groups_rounded, size: 15, color: Colors.white.withValues(alpha: 0.8)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('PERSONAL',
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
                  const Spacer(),
                  // Cifra: trabajadores activos, con la etiqueta debajo (la
                  // tarjeta es angosta: al lado no entra "trabajadores").
                  Text(
                    activos,
                    style: TextStyle(
                      fontSize: tamCifra,
                      height: 0.95,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  SizedBox(height: holgada ? 4 : 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(
                            text: 'trabajadores ',
                            style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          TextSpan(
                            text: 'activos',
                            style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.75)),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      style: const TextStyle(fontSize: 13),
                    ),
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

/// Colores de la serie de Personal (sobre el violeta).
const colorVacaciones = Color(0xFFFCD34D);
const colorAusentes = Color(0xFFFDA4AF);

/// Versión ancha para Gerencia · Personal: mismo fondo violeta glass, cifra
/// de activos y un gráfico de los últimos 30 días — línea = trabajadores
/// activos por día; barras abajo = cuántos estuvieron de vacaciones
/// (amarillo) o ausentes (rosa). Tocar el gráfico elige el día ([onDia]).
class PersonalSerieCard extends StatelessWidget {
  const PersonalSerieCard({
    super.key,
    required this.activos,
    required this.serie,
    required this.alto,
    this.onDia,
    this.diaElegido,
  });

  final String activos;
  final PersonalSerie serie;
  final double alto;
  final ValueChanged<int>? onDia;
  final int? diaElegido;

  static const _radio = 26.0;

  @override
  Widget build(BuildContext context) {
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    final dias = serie.dias;
    final desde = dias.isEmpty ? DateTime.now() : dias.first.fecha;
    final tamCifra = (alto * 0.24).clamp(40.0, 56.0);
    final conAusencias = serie.diasConAusencias;

    Widget leyenda(Color c, String t) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 4),
            Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.8))),
          ],
        );

    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radio),
        boxShadow: [
          BoxShadow(color: const Color(0xFF6D28D9).withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 8)),
        ],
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
                    colors: [Color(0xFF7C3AED), Color(0xFF4C1D95)],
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
                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFC4B5FD).withValues(alpha: 0.42)),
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
              padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.groups_rounded, size: 15, color: Colors.white.withValues(alpha: 0.8)),
                      const SizedBox(width: 6),
                      Text('PERSONAL',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Colors.white.withValues(alpha: 0.8))),
                      const Spacer(),
                      PildoraGlass(
                        child: Text(
                          conAusencias == 0 ? 'Sin ausencias' : '$conAusencias día${conAusencias == 1 ? '' : 's'} con ausencias',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        activos,
                        style: TextStyle(
                          fontSize: tamCifra,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                          color: Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('trabajadores',
                              style: TextStyle(fontSize: 14, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
                          Text('activos', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.75))),
                        ],
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          leyenda(Colors.white, 'Activos'),
                          const SizedBox(height: 3),
                          leyenda(colorVacaciones, 'Vacaciones'),
                          const SizedBox(height: 3),
                          leyenda(colorAusentes, 'Ausentes'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: onDia == null || dias.length < 2
                            ? null
                            : (d) {
                                final i = (d.localPosition.dx / c.maxWidth * (dias.length - 1)).round().clamp(0, dias.length - 1);
                                onDia!(i);
                              },
                        child: CustomPaint(size: Size(c.maxWidth, c.maxHeight), painter: _PersonalPainter(dias, diaElegido)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('${desde.day} ${meses[desde.month - 1]}',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.6))),
                      const Spacer(),
                      Text('Tocá un día para ver quiénes',
                          style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.55))),
                      const Spacer(),
                      const Text('HOY',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.white)),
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

/// Línea de activos arriba (escala desde 0, así un cambio de 1 persona no
/// parece un desplome) y barras de vacaciones + ausentes abajo, con escala
/// propia. El día elegido se marca con una guía vertical.
class _PersonalPainter extends CustomPainter {
  _PersonalPainter(this.dias, this.elegido);

  final List<PersonalDia> dias;
  final int? elegido;

  @override
  void paint(Canvas canvas, Size size) {
    final n = dias.length;
    if (n < 2 || size.height <= 10) return;
    const margen = 4.0;
    double x(int i) => margen + (size.width - margen * 2) * i / (n - 1);

    // Zonas: línea en el 62% superior, barras en el 30% inferior.
    final altoLinea = size.height * 0.62;
    final baseBarras = size.height;
    final altoBarras = size.height * 0.30;

    final maxActivos = dias.map((d) => d.activos).fold<int>(0, (a, b) => b > a ? b : a);
    final maxFuera = dias.map((d) => d.fuera).fold<int>(0, (a, b) => b > a ? b : a);

    if (elegido != null && elegido! >= 0 && elegido! < n) {
      canvas.drawLine(
        Offset(x(elegido!), 0),
        Offset(x(elegido!), size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 1.2,
      );
    }

    // Línea base de las barras (para que se lea la franja aunque no haya ausencias).
    canvas.drawLine(
      Offset(margen, baseBarras - 0.5),
      Offset(size.width - margen, baseBarras - 0.5),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..strokeWidth = 1,
    );

    if (maxFuera > 0) {
      final ancho = ((size.width - margen * 2) / n * 0.6).clamp(2.0, 8.0);
      final unidad = altoBarras / maxFuera;
      for (var i = 0; i < n; i++) {
        final d = dias[i];
        if (d.fuera == 0) continue;
        var y = baseBarras;
        for (final (cant, color) in [(d.vacaciones.length, colorVacaciones), (d.ausentes.length, colorAusentes)]) {
          if (cant == 0) continue;
          final h = unidad * cant;
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x(i) - ancho / 2, y - h, ancho, h - 1), const Radius.circular(2)),
            Paint()..color = color,
          );
          y -= h;
        }
      }
    }

    final tope = maxActivos <= 0 ? 1.0 : maxActivos * 1.1;
    Offset p(int i) => Offset(x(i), 6 + (altoLinea - 6) * (1 - dias[i].activos / tope));
    final linea = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < n; i++) {
      final a = p(i - 1);
      final b = p(i);
      final mx = (a.dx + b.dx) / 2;
      linea.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final area = Path.from(linea)
      ..lineTo(p(n - 1).dx, altoLinea)
      ..lineTo(p(0).dx, altoLinea)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, altoLinea)),
    );
    canvas.drawPath(
      linea,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    final hoy = p(n - 1);
    canvas.drawCircle(
      hoy,
      8,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(hoy, 4.4, Paint()..color = Colors.white);
    if (elegido != null && elegido! >= 0 && elegido! < n - 1) {
      final e = p(elegido!);
      canvas.drawCircle(e, 4.6, Paint()..color = Colors.white);
      canvas.drawCircle(e, 2.4, Paint()..color = const Color(0xFF6D28D9));
    }
  }

  @override
  bool shouldRepaint(covariant _PersonalPainter old) => old.dias != dias || old.elegido != elegido;
}
