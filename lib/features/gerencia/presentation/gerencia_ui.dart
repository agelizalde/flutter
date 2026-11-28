import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/utils/parsing.dart';

/// Lenguaje visual propio del módulo Gerencia: a diferencia del resto de la
/// app (operativa, blanco + azul), Gerencia abre su propia "experiencia":
/// cabeceras azul-noche con acento esmeralda, barra inferior oscura y
/// tarjetas con números grandes — pensado para consulta, no para operar.
class GColors {
  static const night = Color(0xFF0B1220);
  static const nightSoft = Color(0xFF111B2E);
  static const nightLine = Color(0xFF1E2A44);
  static const accent = Color(0xFF10B981);
  static const accentSoft = Color(0xFFD1FAE5);
  static const gold = Color(0xFFF5B83D);
  static const onNightMuted = Color(0xFF94A3B8);
  static const page = Color(0xFFF3F5F9);
}

/// Estilo "widgets de colores" (elegido 2026-11-27 para Gerencia · Inicio):
/// cada área del módulo tiene un degradé propio (claro → oscuro), así se
/// reconoce por color en cualquier pantalla. Usar estos pares, no colores
/// sueltos, al llevar el estilo al resto del módulo.
class GPaleta {
  // Áreas del hub (Inicio de Gerencia).
  static const ventas = (Color(0xFF3B82F6), Color(0xFF1D4ED8));
  static const compras = (Color(0xFFF59E0B), Color(0xFFC2410C));
  static const rrhh = (Color(0xFF8B5CF6), Color(0xFF6D28D9));
  static const deposito = (Color(0xFF10B981), Color(0xFF047857));
  static const mantenimiento = (Color(0xFF64748B), Color(0xFF334155));
  static const administracion = (Color(0xFF6B7280), Color(0xFF374151));

  /// Verde de "facturado" sobre fondos de color (contrasta con el azul de
  /// Ventas y con el blanco de lo no facturado).
  static const verdeFacturado = Color(0xFF4ADE80);

  static const pedidos = ventas;
  static const presupuestos = (Color(0xFF8B5CF6), Color(0xFF6D28D9));
  static const productos = (Color(0xFF10B981), Color(0xFF047857));
  static const alerta = (Color(0xFFF43F5E), Color(0xFFBE123C));
  static const facturar = (Color(0xFFF59E0B), Color(0xFFC2410C));
}

/// Bloque base del estilo bento: degradé, esquinas 24, sombra del mismo
/// color e ícono grande translúcido de fondo en la esquina.
class GBentoBase extends StatelessWidget {
  const GBentoBase({super.key, required this.colores, required this.icono, required this.child, this.onTap});

  final (Color, Color) colores;
  final IconData icono;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [colores.$1, colores.$2]),
        boxShadow: [BoxShadow(color: colores.$2.withValues(alpha: 0.16), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Stack(
            children: [
              Positioned(
                right: -14,
                top: -14,
                child: Icon(icono, size: 96, color: Colors.white.withValues(alpha: 0.12)),
              ),
              Padding(padding: const EdgeInsets.all(16), child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Widget chico (media columna): ícono en chip, título, cifra grande y pie.
/// Con [valor] null muestra [accion] como botón en lugar de la cifra.
class GBento extends StatelessWidget {
  const GBento({
    super.key,
    required this.colores,
    required this.icono,
    required this.titulo,
    required this.valor,
    required this.pie,
    this.accion,
    this.onTap,
  });

  final (Color, Color) colores;
  final IconData icono;
  final String titulo;
  final String? valor;
  final String pie;
  final String? accion;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GBentoBase(
      colores: colores,
      icono: icono,
      onTap: onTap,
      child: SizedBox(
        height: 112,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(10)),
              child: Icon(icono, size: 17, color: Colors.white),
            ),
            const Spacer(),
            Text(titulo, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
            if (valor != null)
              Text(valor!, style: const TextStyle(fontSize: 28, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white))
            else if (accion != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.search, size: 15, color: colores.$2),
                      const SizedBox(width: 4),
                      Text(accion!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: colores.$2)),
                    ],
                  ),
                ),
              ),
            Text(pie, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

/// Monto abreviado para cifras grandes: "₲ 152,4 M", "₲ 845 mil".
String fMontoCorto(double v, {String simbolo = '₲'}) {
  final a = v.abs();
  if (a >= 1e9) return '$simbolo ${formatNumeroPy(v / 1e9, maxDecimales: 1)} MM';
  if (a >= 1e6) return '$simbolo ${formatNumeroPy(v / 1e6, maxDecimales: 1)} M';
  if (a >= 1e3) return '$simbolo ${formatNumeroPy(v / 1e3, maxDecimales: 0)} mil';
  return '$simbolo ${formatNumeroPy(v, maxDecimales: 0)}';
}

String fFecha(DateTime? d) => d == null ? '—' : formatFecha(d);
String fFechaHora(DateTime? d) => d == null ? '—' : formatFechaHora(d);

/// Estado → (fondo, texto). Cubre presupuestos, subpedidos, OC y documentos.
(Color, Color) colorEstado(String estado) {
  switch (estado.toUpperCase()) {
    case 'APROBADA':
    case 'APROBADO':
    case 'ENTREGADO':
    case 'FACTURADO':
    case 'EMITIDO':
    case 'CERRADO':
    case 'OTORGADA':
    case 'COMPLETADA':
      return (AppColors.okBg, AppColors.okTx);
    case 'ENVIADA':
    case 'CONFIRMADO':
    case 'EN_PICKING':
    case 'PICKING':
    case 'CONTROLADO':
    case 'EN_CARGA':
    case 'EN_ENTREGA':
    case 'EXPEDIDO':
      return (AppColors.inBg, AppColors.inTx);
    case 'PEND_FACTURAR':
    case 'PEND_CONTROL_GER':
    case 'VENCIDA':
    case 'BORRADOR':
      return (AppColors.waBg, AppColors.waTx);
    case 'RECHAZADA':
    case 'ANULADA':
    case 'ANULADO':
      return (AppColors.erBg, AppColors.erTx);
    default:
      // Estados de firma/aprobación por pasos (PENDIENTE_JEFE, PENDIENTE_FIRMA…).
      if (estado.toUpperCase().startsWith('PENDIENTE')) return (AppColors.waBg, AppColors.waTx);
      return (AppColors.soft, AppColors.sub);
  }
}

String etiquetaEstado(String estado) {
  const map = {
    'PEND_FACTURAR': 'Pend. facturar',
    'PEND_CONTROL_GER': 'Pend. control ger.',
    'EN_CARGA': 'En carga',
    'EN_ENTREGA': 'En entrega',
    'PICKING': 'En picking',
  };
  final m = map[estado.toUpperCase()];
  if (m != null) return m;
  if (estado.isEmpty) return '—';
  final s = estado.replaceAll('_', ' ').toLowerCase();
  return s[0].toUpperCase() + s.substring(1);
}

class EstadoChip extends StatelessWidget {
  const EstadoChip(this.estado, {super.key, this.compacto = false});

  final String estado;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final (bg, tx) = colorEstado(estado);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compacto ? 7 : 9, vertical: compacto ? 2 : 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        etiquetaEstado(estado),
        style: TextStyle(fontSize: compacto ? 10.5 : 11.5, fontWeight: FontWeight.w700, color: tx),
      ),
    );
  }
}

/// Cabecera con degradé de las pantallas de Gerencia: el color del área
/// ([colores], ver `GPaleta`) o azul-noche si no se pasa. [abajo] va dentro
/// del bloque (buscador, KPIs, filtros).
class GHeader extends StatelessWidget {
  const GHeader({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.abajo,
    this.mostrarCerrar = false,
    this.mostrarAtras = true,
    this.acciones = const [],
    this.colores,
  });

  final (Color, Color)? colores;

  final String titulo;
  final String? subtitulo;
  final Widget? abajo;
  final bool mostrarCerrar;
  final bool mostrarAtras;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colores == null ? const [GColors.night, Color(0xFF0F2A2A)] : [colores!.$1, colores!.$2],
        ),
        borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(26), bottomRight: Radius.circular(26)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Row(
              children: [
                if (mostrarAtras)
                  _BotonRedondo(icono: Icons.arrow_back, onTap: () => context.pop())
                else if (mostrarCerrar)
                  _BotonRedondo(icono: Icons.close, onTap: () => context.pop()),
                if (mostrarAtras || mostrarCerrar) const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (subtitulo != null)
                        Text(
                          subtitulo!.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: colores == null ? GColors.accent : Colors.white70,
                          ),
                        ),
                      Text(
                        titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.3),
                      ),
                    ],
                  ),
                ),
                ...acciones,
              ],
            ),
            if (abajo != null) ...[const SizedBox(height: 16), abajo!],
          ],
        ),
      ),
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({required this.icono, required this.onTap});

  final IconData icono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.10),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 40, height: 40, child: Icon(icono, color: Colors.white, size: 20)),
      ),
    );
  }
}

/// Buscador sobre fondo oscuro, con debounce de 350 ms.
class GBuscador extends StatefulWidget {
  const GBuscador({super.key, required this.hint, required this.onChanged, this.autofocus = false});

  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  State<GBuscador> createState() => _GBuscadorState();
}

class _GBuscadorState extends State<GBuscador> {
  final _ctrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _cambio(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v.trim()));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      autofocus: widget.autofocus,
      onChanged: _cambio,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      cursorColor: GColors.accent,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: const TextStyle(color: GColors.onNightMuted, fontSize: 13.5),
        prefixIcon: const Icon(Icons.search, color: GColors.onNightMuted, size: 20),
        suffixIcon: _ctrl.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, color: GColors.onNightMuted, size: 18),
                onPressed: () {
                  _ctrl.clear();
                  _debounce?.cancel();
                  widget.onChanged('');
                  setState(() {});
                },
              ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: GColors.accent, width: 1.4),
        ),
      ),
    );
  }
}

/// Fila horizontal de filtros (chips) sobre fondo oscuro.
class GFiltros extends StatelessWidget {
  const GFiltros({super.key, required this.opciones, required this.seleccion, required this.onSelect});

  /// (valor, etiqueta). valor null = "Todos".
  final List<(String?, String)> opciones;
  final String? seleccion;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: opciones.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (valor, etiqueta) = opciones[i];
          final activo = valor == seleccion;
          return GestureDetector(
            onTap: () => onSelect(valor),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: activo ? Colors.white : Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                etiqueta,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: activo ? AppColors.ink : Colors.white,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Tarjeta blanca estándar del módulo.
class GCard extends StatelessWidget {
  const GCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 14, offset: const Offset(0, 5))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class GSeccion extends StatelessWidget {
  const GSeccion(this.texto, {super.key, this.trailing});

  final String texto;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto.toUpperCase(),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: AppColors.muted),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// KPI sobre fondo oscuro (cabecera).
class GKpiOscuro extends StatelessWidget {
  const GKpiOscuro({super.key, required this.valor, required this.etiqueta, this.color = Colors.white});

  final String valor;
  final String etiqueta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(valor, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            ),
            const SizedBox(height: 2),
            Text(
              etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: GColors.onNightMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class GVacio extends StatelessWidget {
  const GVacio({super.key, required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Icon(icono, size: 40, color: AppColors.faint),
          const SizedBox(height: 10),
          Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
        ],
      ),
    );
  }
}

class GError extends StatelessWidget {
  const GError({super.key, required this.mensaje, required this.onRetry});

  final String mensaje;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40, color: AppColors.faint),
          const SizedBox(height: 10),
          Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
          const SizedBox(height: 14),
          SizedBox(
            width: 160,
            child: OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh, size: 18), label: const Text('Reintentar')),
          ),
        ],
      ),
    );
  }
}

/// Fila "etiqueta ........ valor" para fichas de detalle.
class GDato extends StatelessWidget {
  const GDato(this.etiqueta, this.valor, {super.key, this.destacado = false});

  final String etiqueta;
  final String valor;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(etiqueta, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: destacado ? 15 : 13,
                fontWeight: destacado ? FontWeight.w800 : FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Línea de tiempo vertical (historial de presupuesto / pedido).
class GTimeline extends StatelessWidget {
  const GTimeline({super.key, required this.eventos});

  final List<({String titulo, String? detalle, String? usuario, DateTime? fecha})> eventos;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < eventos.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 22,
                  child: Column(
                    children: [
                      const SizedBox(height: 4),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: i == 0 ? GColors.accent : AppColors.borderStrong,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (i < eventos.length - 1)
                        Expanded(child: Container(width: 2, color: AppColors.border)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(eventos[i].titulo, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                        if (eventos[i].detalle != null && eventos[i].detalle!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(eventos[i].detalle!, style: const TextStyle(fontSize: 12.5, color: AppColors.sub)),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          [fFechaHora(eventos[i].fecha), ?eventos[i].usuario].join(' · '),
                          style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Mini gráfico de barras blancas para usar dentro de un bloque de color
/// (hub y portadas de área). La última barra (hoy / período actual) va
/// resaltada; los ceros quedan como una rayita.
class GMiniBarras extends StatelessWidget {
  const GMiniBarras({
    super.key,
    required this.valores,
    this.alto = 40,
    this.color = Colors.white,
    this.resaltados,
    this.colorResaltado = GPaleta.verdeFacturado,
  });

  final List<double> valores;
  final double alto;
  final Color color;

  /// Porción de cada barra a pintar desde abajo en [colorResaltado] (ej. lo
  /// facturado dentro del monto del día). Misma longitud que [valores].
  final List<double>? resaltados;
  final Color colorResaltado;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: alto,
      width: double.infinity,
      child: CustomPaint(painter: _MiniBarrasPainter(valores, color, resaltados, colorResaltado)),
    );
  }
}

class _MiniBarrasPainter extends CustomPainter {
  _MiniBarrasPainter(this.valores, this.color, this.resaltados, this.colorResaltado);

  final List<double> valores;
  final Color color;
  final List<double>? resaltados;
  final Color colorResaltado;

  @override
  void paint(Canvas canvas, Size size) {
    if (valores.isEmpty) return;
    final max = valores.reduce((a, b) => a > b ? a : b);
    var gap = valores.length > 16 ? 2.5 : 5.0;
    var ancho = (size.width - gap * (valores.length - 1)) / valores.length;
    // Con pocos puntos (ej. 6 meses) las barras quedaban como bloques:
    // se limita el ancho y el espacio sobrante va entre barras.
    const anchoMax = 18.0;
    if (ancho > anchoMax && valores.length > 1) {
      ancho = anchoMax;
      gap = (size.width - anchoMax * valores.length) / (valores.length - 1);
    }
    final radio = Radius.circular(ancho / 2 > 3 ? 3 : ancho / 2);
    for (var i = 0; i < valores.length; i++) {
      final v = valores[i];
      final h = v <= 0 || max <= 0 ? 3.0 : 5 + (size.height - 5) * v / max;
      final esUltima = i == valores.length - 1;
      final barra = RRect.fromRectAndRadius(Rect.fromLTWH(i * (ancho + gap), size.height - h, ancho, h), radio);
      canvas.drawRRect(
        barra,
        Paint()..color = color.withValues(alpha: v <= 0 ? 0.22 : (esUltima ? 1.0 : 0.72)),
      );
      final r = resaltados != null && i < resaltados!.length ? resaltados![i] : 0.0;
      if (v > 0 && r > 0) {
        // Porción resaltada desde la base, recortada a la forma de la barra.
        final hr = h * (r >= v ? 1 : r / v);
        canvas.save();
        canvas.clipRRect(barra);
        canvas.drawRect(Rect.fromLTWH(i * (ancho + gap), size.height - hr, ancho, hr), Paint()..color = colorResaltado);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MiniBarrasPainter old) =>
      old.valores != valores || old.color != color || old.resaltados != resaltados;
}

/// Mini gráfico de línea con área suave, para bloques de color.
class GMiniLinea extends StatelessWidget {
  const GMiniLinea({super.key, required this.valores, this.alto = 40, this.color = Colors.white});

  final List<double> valores;
  final double alto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: alto,
      width: double.infinity,
      child: CustomPaint(painter: _MiniLineaPainter(valores, color)),
    );
  }
}

class _MiniLineaPainter extends CustomPainter {
  _MiniLineaPainter(this.valores, this.color);

  final List<double> valores;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (valores.length < 2) return;
    var max = valores.reduce((a, b) => a > b ? a : b);
    var min = valores.reduce((a, b) => a < b ? a : b);
    if (max == min) {
      max += 1;
      min -= 1;
    }
    Offset p(int i) => Offset(
          i / (valores.length - 1) * size.width,
          size.height - 4 - (valores[i] - min) / (max - min) * (size.height - 8),
        );
    final linea = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < valores.length; i++) {
      // Curva suave entre puntos (punto de control a mitad de camino).
      final a = p(i - 1), b = p(i);
      final mx = (a.dx + b.dx) / 2;
      linea.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final area = Path.from(linea)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      linea,
      Paint()
        ..color = color
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(p(valores.length - 1), 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MiniLineaPainter old) => old.valores != valores || old.color != color;
}
