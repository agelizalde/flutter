import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/firmas_providers.dart';
import '../domain/oc_detalle.dart';

/// Popup "últimos precios de compra" al tocar un ítem en el detalle de una
/// firma de OC/OP — equivalente mobile de `OCPrecioHistorialModal.jsx`:
/// lista de las últimas compras (precio en rojo si subió respecto de la
/// compra anterior, verde si bajó) + gráfico de variación de los últimos 2
/// meses (fondo celeste, línea negra, punto rojo en el máximo, línea verde
/// en el mínimo y el precio de este documento en azul punteado).
///
/// [idOcActual] se excluye del historial (la OC que se está firmando puede
/// figurar ya como APROBADO); en la OP va null porque no hay una OC única.
Future<void> mostrarHistorialPrecios(
  BuildContext context, {
  required int idProducto,
  required String productoNombre,
  required double precioActual,
  required String etiquetaActual,
  int? idOcActual,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(productoNombre, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: _HistorialPreciosBody(
            idProducto: idProducto,
            precioActual: precioActual,
            etiquetaActual: etiquetaActual,
            idOcActual: idOcActual,
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cerrar')),
      ],
    ),
  );
}

const _verde = Color(0xFF16A34A);
const _rojo = Color(0xFFDC2626);
const _azul = Color(0xFF2563EB);
const _negro = Color(0xFF0F172A);
const _celeste = Color(0xFFE0F2FE);
const _celesteBorde = Color(0xFFBAE6FD);
const _grilla = Color(0xFFBFE3F7);

/// Umbral para considerar "sin cambio" (evita colorear por redondeos).
const _epsilonPct = 0.05;

class _HistorialPreciosBody extends ConsumerWidget {
  const _HistorialPreciosBody({
    required this.idProducto,
    required this.precioActual,
    required this.etiquetaActual,
    required this.idOcActual,
  });

  final int idProducto;
  final double precioActual;
  final String etiquetaActual;
  final int? idOcActual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ultimasAsync = ref.watch(ocUltimasComprasProvider(idProducto));
    final dosMesesAsync = ref.watch(ocComprasDosMesesProvider(idProducto));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Titulo('Últimas compras'),
        const SizedBox(height: 6),
        ultimasAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(describeError(e), style: const TextStyle(color: AppColors.erTx)),
          ),
          data: (todas) {
            final compras = todas.where((c) => c.idOc != idOcActual).take(4).toList();
            if (compras.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Sin compras previas registradas.', style: TextStyle(color: AppColors.muted)),
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FilaActual(
                  etiqueta: etiquetaActual,
                  precio: precioActual,
                  anterior: compras.first.precioUnitario,
                  simbolo: compras.first.monedaSimbolo,
                ),
                const Divider(height: 20, color: AppColors.border),
                for (var i = 0; i < compras.length; i++) ...[
                  // Lista DESC: la compra anterior a la fila i es la i+1.
                  _FilaCompra(compra: compras[i], anterior: i + 1 < compras.length ? compras[i + 1] : null),
                  if (i != compras.length - 1) const Divider(height: 20, color: AppColors.border),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        const _Titulo('Variación de precio · últimos 2 meses'),
        const SizedBox(height: 8),
        dosMesesAsync.when(
          loading: () => const SizedBox(height: 150, child: Center(child: CircularProgressIndicator())),
          error: (e, _) => Text(describeError(e), style: const TextStyle(color: AppColors.erTx)),
          data: (todas) => _GraficoPrecio(
            compras: todas.where((c) => c.idOc != idOcActual).toList(),
            precioActual: precioActual,
          ),
        ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto.toUpperCase(),
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.muted),
    );
  }
}

/// % de variación de [actual] contra [referencia]; null si no se puede.
double? _pctVar(double actual, double referencia) {
  if (referencia == 0) return null;
  return (actual - referencia) / referencia * 100;
}

Color _colorVar(double? pct) {
  if (pct == null || pct.abs() < _epsilonPct) return AppColors.text;
  return pct > 0 ? _rojo : _verde;
}

class _VarChip extends StatelessWidget {
  const _VarChip({required this.pct});

  final double? pct;

  @override
  Widget build(BuildContext context) {
    final p = pct;
    if (p == null) return const SizedBox.shrink();
    final sube = p > _epsilonPct;
    final baja = p < -_epsilonPct;
    final color = sube ? _rojo : baja ? _verde : AppColors.muted;
    final bg = sube ? const Color(0xFFFEF2F2) : baja ? const Color(0xFFF0FDF4) : const Color(0xFFF1F5F9);
    final flecha = sube ? '▲' : baja ? '▼' : '=';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        '$flecha ${_formatPct(p.abs())}%',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

/// Precio del documento que se está firmando, comparado contra la última
/// compra: rojo si es más caro, verde si es más barato.
class _FilaActual extends StatelessWidget {
  const _FilaActual({required this.etiqueta, required this.precio, required this.anterior, required this.simbolo});

  final String etiqueta;
  final double precio;
  final double anterior;
  final String simbolo;

  @override
  Widget build(BuildContext context) {
    final pct = _pctVar(precio, anterior);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etiqueta, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _azul)),
                const SizedBox(height: 2),
                const Text('vs. última compra', style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatMonto(precio, simbolo),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _colorVar(pct)),
              ),
              const SizedBox(height: 2),
              _VarChip(pct: pct),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilaCompra extends StatelessWidget {
  const _FilaCompra({required this.compra, required this.anterior});

  final OcUltimaCompra compra;
  final OcUltimaCompra? anterior;

  @override
  Widget build(BuildContext context) {
    final ant = anterior;
    final pct = ant == null ? null : _pctVar(compra.precioUnitario, ant.precioUnitario);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formatFecha(compra.fechaEmision),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text),
              ),
              const SizedBox(height: 2),
              Text(compra.proveedorNombre, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _formatMonto(compra.precioUnitario, compra.monedaSimbolo),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _colorVar(pct)),
            ),
            if (pct != null) ...[const SizedBox(height: 2), _VarChip(pct: pct)],
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Gráfico
// ---------------------------------------------------------------------------

class _Punto {
  _Punto(this.fecha, this.precio, this.compra);

  final DateTime fecha;
  final double precio;
  final OcUltimaCompra? compra; // null = precio de este documento (hoy)
}

class _GraficoPrecio extends StatefulWidget {
  const _GraficoPrecio({required this.compras, required this.precioActual});

  final List<OcUltimaCompra> compras;
  final double precioActual;

  @override
  State<_GraficoPrecio> createState() => _GraficoPrecioState();
}

class _GraficoPrecioState extends State<_GraficoPrecio> {
  int? _seleccionado; // índice en _puntos; puntos.length = punto actual

  List<_Punto> get _puntos {
    final pts = widget.compras.map((c) => _Punto(c.fechaEmision, c.precioUnitario, c)).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    return pts;
  }

  @override
  Widget build(BuildContext context) {
    final puntos = _puntos;
    final decoracion = BoxDecoration(
      color: _celeste,
      border: Border.all(color: _celesteBorde),
      borderRadius: BorderRadius.circular(14),
    );

    if (puntos.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: decoracion,
        child: const Text('Sin compras en los últimos 2 meses', style: TextStyle(fontSize: 13, color: AppColors.muted)),
      );
    }

    final simbolo = puntos.last.compra!.monedaSimbolo;
    final tieneActual = widget.precioActual > 0;
    final hoy = DateTime.now();
    final actual = tieneActual ? _Punto(hoy, widget.precioActual, null) : null;
    final precios = puntos.map((p) => p.precio).toList();
    final minimo = precios.reduce(math.min);
    final maximo = precios.reduce(math.max);
    final promedio = precios.reduce((a, b) => a + b) / precios.length;

    final sel = _seleccionado;
    final _Punto? puntoSel = sel == null
        ? null
        : sel < puntos.length
            ? puntos[sel]
            : actual;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _Chip(color: _verde, label: 'Mín', valor: _formatNumero(minimo)),
            _Chip(color: _rojo, label: 'Máx', valor: _formatNumero(maximo)),
            _Chip(color: AppColors.muted, label: 'Prom', valor: _formatNumero(promedio)),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: decoracion,
          padding: const EdgeInsets.all(6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, 190);
              final painter = _GraficoPainter(puntos: puntos, actual: actual, hoy: hoy, seleccionado: sel);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  final i = painter.puntoMasCercano(size, d.localPosition);
                  setState(() => _seleccionado = i == _seleccionado ? null : i);
                },
                child: CustomPaint(size: size, painter: painter),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        if (puntoSel != null)
          _DetallePunto(punto: puntoSel, simbolo: simbolo)
        else
          const Text(
            'Tocá un punto para ver el detalle.',
            style: TextStyle(fontSize: 11, color: AppColors.muted),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.color, required this.label, required this.valor});

  final Color color;
  final String label;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label ', style: TextStyle(fontWeight: FontWeight.w700, color: color)),
            TextSpan(text: valor, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.text)),
          ],
        ),
        style: const TextStyle(fontSize: 11),
      ),
    );
  }
}

class _DetallePunto extends StatelessWidget {
  const _DetallePunto({required this.punto, required this.simbolo});

  final _Punto punto;
  final String simbolo;

  @override
  Widget build(BuildContext context) {
    final c = punto.compra;
    final titulo = c == null ? 'Este documento · hoy' : '${formatFecha(c.fechaEmision)} · ${c.codigo ?? '#${c.idOc}'}';
    final sub = c == null ? 'Precio a aprobar' : c.proveedorNombre;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: _negro, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
                ),
              ],
            ),
          ),
          Text(
            _formatMonto(punto.precio, simbolo),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: c == null ? const Color(0xFF93C5FD) : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _GraficoPainter extends CustomPainter {
  _GraficoPainter({required this.puntos, required this.actual, required this.hoy, required this.seleccionado});

  final List<_Punto> puntos; // ordenados ASC por fecha, no vacío
  final _Punto? actual;
  final DateTime hoy;
  final int? seleccionado;

  static const _padIzq = 50.0;
  static const _padDer = 10.0;
  static const _padArriba = 16.0;
  static const _padAbajo = 22.0;

  late double _t0, _t1, _yMin, _yMax;

  void _calcularEscala() {
    final desde = DateTime(hoy.year, hoy.month - 2, hoy.day);
    _t0 = math.min(desde.millisecondsSinceEpoch, puntos.first.fecha.millisecondsSinceEpoch).toDouble();
    _t1 = math.max(hoy.millisecondsSinceEpoch, puntos.last.fecha.millisecondsSinceEpoch).toDouble();
    final rango = [...puntos.map((p) => p.precio), ?actual?.precio];
    final rMax = rango.reduce(math.max);
    final rMin = rango.reduce(math.min);
    final margen = rMax == rMin ? math.max(rMax * 0.1, 1.0) : (rMax - rMin) * 0.2;
    _yMax = rMax + margen;
    _yMin = math.max(0, rMin - margen);
  }

  double _x(Size s, DateTime d) {
    final w = s.width - _padIzq - _padDer;
    final span = (_t1 - _t0) == 0 ? 1 : (_t1 - _t0);
    return _padIzq + (d.millisecondsSinceEpoch - _t0) / span * w;
  }

  double _y(Size s, double v) {
    final h = s.height - _padArriba - _padAbajo;
    final span = (_yMax - _yMin) == 0 ? 1 : (_yMax - _yMin);
    return _padArriba + (1 - (v - _yMin) / span) * h;
  }

  /// Índice del punto más cercano al toque (puntos.length = punto actual),
  /// o null si el toque cae lejos de todos.
  int? puntoMasCercano(Size size, Offset pos) {
    _calcularEscala();
    int? mejor;
    var mejorDist = 28.0;
    final todos = [...puntos, ?actual];
    for (var i = 0; i < todos.length; i++) {
      final p = Offset(_x(size, todos[i].fecha), _y(size, todos[i].precio));
      final d = (p - pos).distance;
      if (d < mejorDist) {
        mejorDist = d;
        mejor = i;
      }
    }
    return mejor;
  }

  void _texto(Canvas canvas, String t, Offset pos, {Color color = AppColors.muted, double size = 10, TextAlign align = TextAlign.left, FontWeight weight = FontWeight.w500}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontSize: size, color: color, fontWeight: weight)),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = pos.dx;
    if (align == TextAlign.right) dx -= tp.width;
    if (align == TextAlign.center) dx -= tp.width / 2;
    tp.paint(canvas, Offset(dx, pos.dy - tp.height / 2));
  }

  void _lineaPunteada(Canvas canvas, Offset a, Offset b, Paint paint, {double dash = 5, double gap = 4}) {
    final total = (b - a).distance;
    if (total == 0) return;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      final fin = math.min(d + dash, total);
      canvas.drawLine(a + dir * d, a + dir * fin, paint);
      d += dash + gap;
    }
  }

  void _etiqueta(Canvas canvas, String t, Offset centro, Color fondo) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: centro, width: tp.width + 12, height: tp.height + 4),
      const Radius.circular(8),
    );
    canvas.drawRRect(rect, Paint()..color = fondo);
    tp.paint(canvas, Offset(centro.dx - tp.width / 2, centro.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _calcularEscala();
    final izq = _padIzq;
    final der = size.width - _padDer;
    final base = size.height - _padAbajo;

    // Grilla + eje Y
    final grilla = Paint()
      ..color = _grilla
      ..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final v = _yMin + (_yMax - _yMin) * k / 3;
      final y = _y(size, v);
      _lineaPunteada(canvas, Offset(izq, y), Offset(der, y), grilla, dash: 3, gap: 4);
      _texto(canvas, _formatCompacto(v), Offset(izq - 6, y), align: TextAlign.right);
    }

    // Eje X: inicio / mitad / fin
    for (var k = 0; k <= 2; k++) {
      final t = _t0 + (_t1 - _t0) * k / 2;
      final d = DateTime.fromMillisecondsSinceEpoch(t.round());
      final align = k == 0 ? TextAlign.left : k == 2 ? TextAlign.right : TextAlign.center;
      _texto(canvas, _fechaCorta(d), Offset(_x(size, d), size.height - 8), align: align);
    }

    final pts = [for (final p in puntos) Offset(_x(size, p.fecha), _y(size, p.precio))];
    final precios = puntos.map((p) => p.precio).toList();
    final minimo = precios.reduce(math.min);
    var iMax = 0;
    for (var i = 1; i < puntos.length; i++) {
      if (puntos[i].precio > puntos[iMax].precio) iMax = i;
    }

    // Línea verde en el mínimo
    final yMinLinea = _y(size, minimo);
    canvas.drawLine(Offset(izq, yMinLinea), Offset(der, yMinLinea), Paint()
      ..color = _verde
      ..strokeWidth = 1.8);
    _etiqueta(canvas, 'Mín ${_formatNumero(minimo)}', Offset(der - 40, yMinLinea - 10), _verde);

    // Precio de este documento: guía horizontal azul punteada
    final a = actual;
    Offset? pActual;
    if (a != null) {
      pActual = Offset(_x(size, a.fecha), _y(size, a.precio));
      _lineaPunteada(canvas, Offset(izq, pActual.dy), Offset(der, pActual.dy), Paint()
        ..color = _azul.withValues(alpha: 0.7)
        ..strokeWidth = 1.3);
      _etiqueta(canvas, 'Este doc. ${_formatNumero(a.precio)}', Offset(izq + 48, pActual.dy - 10), _azul);
    }

    // Guía vertical del punto seleccionado
    final sel = seleccionado;
    if (sel != null) {
      final ps = sel < pts.length ? pts[sel] : pActual;
      if (ps != null) {
        _lineaPunteada(canvas, Offset(ps.dx, _padArriba), Offset(ps.dx, base), Paint()
          ..color = _negro.withValues(alpha: 0.3)
          ..strokeWidth = 1, dash: 2, gap: 3);
      }
    }

    // Área + línea negra
    final linea = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      linea.lineTo(p.dx, p.dy);
    }
    if (pts.length > 1) {
      final area = Path.from(linea)
        ..lineTo(pts.last.dx, base)
        ..lineTo(pts.first.dx, base)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_negro.withValues(alpha: 0.14), _negro.withValues(alpha: 0)],
          ).createShader(Rect.fromLTRB(izq, _padArriba, der, base)),
      );
    }
    canvas.drawPath(
      linea,
      Paint()
        ..color = _negro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Tramo punteado: última compra → este documento
    if (pActual != null) {
      _lineaPunteada(canvas, pts.last, pActual, Paint()
        ..color = _azul
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round, dash: 6, gap: 5);
    }

    // Puntos
    for (var i = 0; i < pts.length; i++) {
      final activo = sel == i;
      if (i == iMax) {
        canvas.drawCircle(pts[i], activo ? 10 : 8, Paint()..color = _rojo.withValues(alpha: 0.2));
        canvas.drawCircle(pts[i], activo ? 6.5 : 5.5, Paint()..color = _rojo);
        canvas.drawCircle(pts[i], activo ? 6.5 : 5.5, Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8);
      } else {
        canvas.drawCircle(pts[i], activo ? 5.5 : 3.8, Paint()..color = Colors.white);
        canvas.drawCircle(pts[i], activo ? 5.5 : 3.8, Paint()
          ..color = _negro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8);
      }
    }
    if (pActual != null) {
      final activo = sel == pts.length;
      canvas.drawCircle(pActual, activo ? 6.5 : 5.5, Paint()..color = _azul);
      canvas.drawCircle(pActual, activo ? 6.5 : 5.5, Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8);
    }
  }

  @override
  bool shouldRepaint(covariant _GraficoPainter old) =>
      old.puntos != puntos || old.actual?.precio != actual?.precio || old.seleccionado != seleccionado;
}

// ---------------------------------------------------------------------------
// Formato
// ---------------------------------------------------------------------------

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

String _fechaCorta(DateTime d) => '${d.day.toString().padLeft(2, '0')} ${_meses[d.month - 1]}';

/// "150.000" (sin decimales, separador de miles con punto).
String _formatNumero(double v) {
  final entero = v.round().abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) b.write('.');
    b.write(entero[i]);
  }
  return b.toString();
}

/// Etiquetas del eje Y: "150k", "1,2M" — en pantalla chica no entra "1.250.000".
String _formatCompacto(double v) {
  if (v.abs() >= 1000000) return '${_formatDecimal(v / 1000000)}M';
  if (v.abs() >= 10000) return '${(v / 1000).round()}k';
  return _formatNumero(v);
}

String _formatDecimal(double v) {
  final s = v.toStringAsFixed(1);
  return (s.endsWith('.0') ? s.substring(0, s.length - 2) : s).replaceAll('.', ',');
}

String _formatPct(double v) => _formatDecimal(v);

/// "{símbolo} 150.000" / "{símbolo} 150.000,50" — mismo formato que
/// `_formatMonto` de la pantalla de detalle.
String _formatMonto(double valor, String simbolo) {
  final absoluto = valor.abs();
  final parteEntera = absoluto.truncate();
  final signo = valor < 0 ? '-' : '';
  final enteroStr = _formatNumero(parteEntera.toDouble());
  if (absoluto == parteEntera.toDouble()) return '$simbolo $signo$enteroStr';
  final decimales = ((absoluto - parteEntera) * 100).round().toString().padLeft(2, '0');
  return '$simbolo $signo$enteroStr,$decimales';
}
