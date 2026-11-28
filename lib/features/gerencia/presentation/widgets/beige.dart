import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator, CupertinoSliverRefreshControl, RefreshIndicatorMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Estilo "beige" de Gerencia (elegido 2026-11-27 en Gerencia · Ventas):
/// fondo crema cálido, vidrio claro y tintas marrones en vez de negro/gris
/// frío. Usar estas piezas en toda pantalla nueva de Gerencia que vaya con
/// este estilo, en vez de copiar colores sueltos.
class Tinta {
  static const fuerte = Color(0xFF2A2118);
  static const media = Color(0xFF6B5E4F);
  static const suave = Color(0xFF9A8B78);
  static const borde = Color(0xFFE6DACA);
  static const fondoA = Color(0xFFF7F1E8);
  static const fondoB = Color(0xFFEDE3D4);
}

/// Fondo de página: degradé crema → beige con una luz durazno difusa arriba
/// a la derecha. [child] va encima.
class FondoBeige extends StatelessWidget {
  const FondoBeige({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Tinta.fondoA, Tinta.fondoB],
              ),
            ),
          ),
        ),
        Positioned(
          top: -120,
          right: -80,
          child: IgnorePointer(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFF5C99B).withValues(alpha: 0.45)),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// Caja de vidrio claro: blanco translúcido, borde beige y desenfoque de lo
/// que hay detrás.
class VidrioClaro extends StatelessWidget {
  const VidrioClaro({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radio = 20,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final double radio;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Material(
          color: Colors.white.withValues(alpha: 0.62),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radio),
            side: const BorderSide(color: Tinta.borde),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Botón circular claro (atrás, acciones de cabecera).
class BotonBeige extends StatelessWidget {
  const BotonBeige({super.key, required this.icono, required this.onTap, this.size = 36});

  final IconData icono;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.7),
      shape: const CircleBorder(side: BorderSide(color: Tinta.borde)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Icon(icono, size: 18, color: Tinta.fuerte)),
      ),
    );
  }
}

/// Cabecera de pantalla beige: botón atrás, rótulo chico en mayúsculas y
/// título grande; [acciones] a la derecha.
class CabeceraBeige extends StatelessWidget {
  const CabeceraBeige({
    super.key,
    required this.rotulo,
    required this.titulo,
    this.acciones = const [],
    this.tituloLineas = 1,
  });

  final String rotulo;
  final String titulo;
  final List<Widget> acciones;

  /// 2 = títulos largos (ej. "Cliente - Sucursal"): hasta dos líneas y letra
  /// un poco más chica.
  final int tituloLineas;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BotonBeige(icono: Icons.arrow_back_rounded, onTap: () => context.pop()),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rotulo.toUpperCase(),
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Tinta.suave)),
              Text(titulo,
                  maxLines: tituloLineas,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: tituloLineas > 1 ? 20 : 24,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: Tinta.fuerte,
                  )),
            ],
          ),
        ),
        ...acciones,
      ],
    );
  }
}

/// Rótulo de sección en mayúsculas.
class RotuloBeige extends StatelessWidget {
  const RotuloBeige(this.texto, {super.key, this.trailing});

  final String texto;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Text(texto.toUpperCase(),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: Tinta.suave)),
          const Spacer(),
          if (trailing != null) Text(trailing!, style: const TextStyle(fontSize: 11.5, color: Tinta.suave)),
        ],
      ),
    );
  }
}


/// Colores de avatar de cliente (siempre el mismo color para el mismo nombre).
const _coloresAvatar = [
  Color(0xFF0284C7),
  Color(0xFF7C3AED),
  Color(0xFF059669),
  Color(0xFFD97706),
  Color(0xFFDB2777),
  Color(0xFF4F46E5),
  Color(0xFF0D9488),
];

Color colorAvatarDe(String nombre) => _coloresAvatar[nombre.hashCode.abs() % _coloresAvatar.length];

/// Dos iniciales con solo letras/números ("P&O" → "PO", "River Services" → "RS").
String inicialesDe(String nombre) {
  final partes = nombre
      .split(RegExp(r'\s+'))
      .map((x) => x.replaceAll(RegExp(r'[^A-Za-z0-9ÁÉÍÓÚÑáéíóúñ]'), ''))
      .where((x) => x.isNotEmpty)
      .toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) return partes.first.substring(0, partes.first.length >= 2 ? 2 : 1).toUpperCase();
  return (partes[0][0] + partes[1][0]).toUpperCase();
}

/// Círculo con las iniciales del cliente en su color.
class AvatarCliente extends StatelessWidget {
  const AvatarCliente({super.key, required this.nombre, this.size = 40});

  final String nombre;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = colorAvatarDe(nombre);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.85), color],
        ),
      ),
      child: Text(inicialesDe(nombre),
          style: TextStyle(fontSize: size * 0.34, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}

/// "Tirar para actualizar" estilo Instagram: indicador gris que se completa
/// al tirar y gira mientras actualiza. Va como primer sliver de un
/// `CustomScrollView` con `BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())`.
Widget refrescoInstagram({required Future<void> Function() onRefresh}) {
  return CupertinoSliverRefreshControl(
    onRefresh: onRefresh,
    refreshTriggerPullDistance: 90,
    refreshIndicatorExtent: 56,
    builder: (context, modo, arrastre, disparo, extension) {
      final progreso = (arrastre / disparo).clamp(0.0, 1.0);
      return Center(
        child: Opacity(
          opacity: modo == RefreshIndicatorMode.inactive ? 0 : 1,
          child: modo == RefreshIndicatorMode.drag
              ? CupertinoActivityIndicator.partiallyRevealed(radius: 13, progress: progreso, color: Tinta.media)
              : const CupertinoActivityIndicator(radius: 13, color: Tinta.media),
        ),
      );
    },
  );
}

/// Acceso a una sección: ícono con su color, título, detalle y a la derecha
/// la cifra clave grande.
class AccesoBeige extends StatelessWidget {
  const AccesoBeige({
    super.key,
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
    required this.valor,
    required this.valorEtiqueta,
    required this.onTap,
    this.alerta = false,
  });

  final IconData icono;
  final Color color;
  final String titulo;
  final String detalle;
  final String valor;
  final String valorEtiqueta;
  final VoidCallback onTap;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    return VidrioClaro(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.08)],
              ),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Icon(icono, color: color, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (alerta) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFD97706)),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(detalle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Tinta.media)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(valor, style: const TextStyle(fontSize: 24, height: 1.0, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
              Text(valorEtiqueta, style: const TextStyle(fontSize: 10.5, color: Tinta.suave)),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
        ],
      ),
    );
  }
}
