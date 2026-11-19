import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/walkthrough_modulo.dart';

/// Presentación "Conocé el módulo" de Asignar pickers — se abre desde el (?)
/// del AppBar de `AsignacionHomeScreen` y de `AsignacionSubpedidoScreen`.
/// El contenedor y las pantallas son comunes (`walkthrough_modulo.dart`);
/// acá solo vive el contenido y las demos.
///
/// Dos formas de uso -> dos pantallas "Cómo funciona" ([WalkthroughTipo]):
/// asignar un pedido nuevo, y cambiar / reemplazar a alguien con el picking
/// ya empezado.
Future<void> abrirAyudaAsignacion(BuildContext context) => abrirWalkthrough(context, _modulo);

// Color de la tarjeta en el menú (`home_screen.dart`: 0xFFD97706).
const _pastel = Color(0xFFFEF3C7);
const _fuerte = Color(0xFFD97706);
const _oscuro = Color(0xFFB45309);

// Mismos colores de estado que la lista (`asignacion_home_screen.dart`).
const _rojo = Color(0xFFDC2626);
const _azul = Color(0xFF2563EB);
const _verde = Color(0xFF16A34A);

const _modulo = WalkthroughModulo(
  icono: Icons.assignment_ind_outlined,
  nombre: 'Asignar pickers',
  pastel: _pastel,
  fuerte: _fuerte,
  oscuro: _oscuro,
  proposito: 'Decidir quién arma cada pedido y dónde se deja armado. '
      'Los pickers reciben su tarea al instante en su app de Picking.',
  tipos: [
    WalkthroughTipo(
      titulo: 'Asignar un pedido',
      icono: Icons.person_add_alt_1,
      pasos: [
        'Tocá un pedido en rojo ("Asignar pickers") o azul ("Iniciar picking").',
        'Elegí el lugar de armado: dónde queda el pedido listo.',
        'Elegí el equipo (o un picker por zona) y confirmá: queda en verde.',
      ],
      demo: _DemoAsignar(),
    ),
    WalkthroughTipo(
      titulo: 'Cambiar o reemplazar',
      icono: Icons.swap_horiz,
      pasos: [
        'Abrí un pedido asignado: ves quién arma, qué zona y cuántos ítems.',
        'Si alguien se tiene que ir, tocá "Reemplazar" y elegí quién sigue.',
        'Lo que ya pickeó queda; lo que le falta pasa al nuevo.',
      ],
      demo: _DemoReemplazar(),
    ),
  ],
  consejo: 'El color te dice qué hacer: rojo falta asignar, ámbar quedó incompleto, '
      'azul está confirmado y pasa a picking al asignarlo, verde ya está. '
      'Con "Editar" podés cambiar el modo o el equipo aunque el picking haya empezado.',
  textoFinal: '¡A asignar!',
);

// ---------------------------------------------------------------------------
// Demo 1: lista -> tocar pedido rojo -> lugar -> equipo -> verde
// ---------------------------------------------------------------------------

typedef _Pedido = ({String cliente, String tipo});

const _ejemplosAsignar = <List<_Pedido>>[
  [
    (cliente: 'Supermercado Central', tipo: 'Seco · hoy 14:00'),
    (cliente: 'Almacén Don Pedro', tipo: 'Frío · hoy 16:30'),
  ],
  [
    (cliente: 'Hotel Las Palmas', tipo: 'Frío · hoy 11:00'),
    (cliente: 'Restaurante El Puerto', tipo: 'Seco · mañana'),
  ],
  [
    (cliente: 'Kiosco La Esquina', tipo: 'Limpieza · hoy 15:00'),
    (cliente: 'Despensa San José', tipo: 'Seco · hoy 17:00'),
  ],
];

/// Línea de tiempo (t 0..1):
/// 0.00–0.15 el dedo entra y toca el pedido rojo (0.17)
/// 0.22–0.40 aparece "Lugar de armado" con tilde
/// 0.42–0.62 aparece el equipo (avatares de a uno)
/// 0.64–0.70 el dedo toca "Asignar"
/// 0.72–0.85 la tarjeta pasa a verde "Asignado"
class _DemoAsignar extends StatelessWidget {
  const _DemoAsignar();

  static const _toquePedido = 0.17;
  static const _toqueBoton = 0.66;

  static Offset _posDedo(double t) {
    const fuera = Offset(260, WalkthroughDemo.alto + 30);
    const pedido = Offset(200, 46);
    const boton = Offset(205, 125);
    Offset mover(Offset a, Offset b, double desde, double hasta) =>
        Offset.lerp(a, b, Curves.easeInOutCubic.transform(walkthroughTramo(t, desde, hasta)))!;
    if (t < 0.5) return mover(fuera, pedido, 0.0, 0.15);
    if (t < 0.75) return mover(pedido, boton, 0.48, 0.63);
    return mover(boton, fuera, 0.76, 0.9);
  }

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      builder: (context, t, vuelta) {
        final pedidos = _ejemplosAsignar[vuelta % _ejemplosAsignar.length];
        final dedo = _posDedo(t);
        final tocando = (t >= _toquePedido && t < _toquePedido + 0.04) || (t >= _toqueBoton && t < _toqueBoton + 0.04);
        final abierto = t >= _toquePedido + 0.03;
        final lugar = walkthroughTramo(t, 0.22, 0.32);
        final equipo = walkthroughTramo(t, 0.42, 0.6);
        final listo = walkthroughTramo(t, 0.72, 0.84);

        return Stack(
          children: [
            Positioned(
              left: 12,
              right: 12,
              top: 22,
              height: 48,
              child: _TarjetaPedido(
                pedido: pedidos[0],
                color: Color.lerp(_rojo, _verde, listo)!,
                etiqueta: listo > 0.5 ? 'Asignado' : 'Asignar pickers',
                presionada: t >= _toquePedido && t < _toquePedido + 0.04,
                salto: listo,
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              top: 76,
              height: 48,
              child: Opacity(
                opacity: abierto ? 0.35 : 1,
                child: _TarjetaPedido(pedido: pedidos[1], color: _azul, etiqueta: 'Iniciar picking'),
              ),
            ),
            // Panel de pasos que "se abre" encima de la segunda tarjeta.
            if (abierto)
              Positioned(
                left: 24,
                right: 24,
                top: 80,
                child: Opacity(
                  opacity: walkthroughTramo(t, _toquePedido + 0.03, _toquePedido + 0.1) * (1 - listo),
                  child: _PanelPasos(lugar: lugar, equipo: equipo, presionado: t >= _toqueBoton && t < _toqueBoton + 0.04),
                ),
              ),
            Positioned(
              left: dedo.dx - WalkthroughDedo.radio,
              top: dedo.dy - WalkthroughDedo.radio,
              child: WalkthroughDedo(color: _fuerte, tocando: tocando),
            ),
          ],
        );
      },
    );
  }
}

class _TarjetaPedido extends StatelessWidget {
  const _TarjetaPedido({
    required this.pedido,
    required this.color,
    required this.etiqueta,
    this.presionada = false,
    this.salto = 0,
  });

  final _Pedido pedido;
  final Color color;
  final String etiqueta;
  final bool presionada;

  /// 0→1 cuando pasa a "Asignado": pequeño rebote del chip.
  final double salto;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      duration: const Duration(milliseconds: 90),
      scale: presionada ? 0.97 : 1,
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Container(width: 5, color: color),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pedido.cliente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                  const SizedBox(height: 1),
                  Text(pedido.tipo, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                ],
              ),
            ),
            Transform.scale(
              scale: 1 + 0.2 * math.sin(math.pi * salto),
              child: Container(
                margin: const EdgeInsets.only(right: 9),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  etiqueta,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelPasos extends StatelessWidget {
  const _PanelPasos({required this.lugar, required this.equipo, required this.presionado});

  final double lugar;
  final double equipo;
  final bool presionado;

  static const _iniciales = ['J', 'M', 'L'];

  @override
  Widget build(BuildContext context) {
    final visibles = (equipo * _iniciales.length).ceil().clamp(0, _iniciales.length);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Opacity(
            opacity: lugar,
            child: Row(
              children: [
                const Icon(Icons.place, size: 15, color: _fuerte),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Armado · Andén 2',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.text),
                  ),
                ),
                Transform.scale(
                  scale: Curves.elasticOut.transform(lugar),
                  child: const Icon(Icons.check_circle, size: 15, color: _verde),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.groups_outlined, size: 15, color: _fuerte),
              const SizedBox(width: 6),
              for (var i = 0; i < visibles; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: _fuerte,
                    child: Text(
                      _iniciales[i],
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
              const Spacer(),
              AnimatedScale(
                duration: const Duration(milliseconds: 90),
                scale: presionado ? 0.94 : 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: visibles == _iniciales.length ? _oscuro : AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Asignar',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Demo 2: tarjeta de un picker -> "Reemplazar" -> pasa a otro
// ---------------------------------------------------------------------------

typedef _Cambio = ({String sale, String entra, String zona});

const _ejemplosReemplazo = <_Cambio>[
  (sale: 'Juan', entra: 'María', zona: 'Secos'),
  (sale: 'Lucas', entra: 'Ana', zona: 'Frío'),
  (sale: 'Pedro', entra: 'Sofía', zona: 'Limpieza'),
];

/// Línea de tiempo (t 0..1):
/// 0.00–0.20 el dedo entra y toca "Reemplazar" (0.22)
/// 0.28–0.44 aparece la lista de pickers; el dedo toca al nuevo (0.48)
/// 0.55–0.75 la tarjeta se divide: lo pickeado queda, lo pendiente pasa
class _DemoReemplazar extends StatelessWidget {
  const _DemoReemplazar();

  static const _toqueReemplazar = 0.22;
  static const _toqueNuevo = 0.48;

  static Offset _posDedo(double t) {
    const fuera = Offset(260, WalkthroughDemo.alto + 30);
    const reemplazar = Offset(215, 86);
    const nuevo = Offset(110, 124);
    Offset mover(Offset a, Offset b, double desde, double hasta) =>
        Offset.lerp(a, b, Curves.easeInOutCubic.transform(walkthroughTramo(t, desde, hasta)))!;
    if (t < 0.3) return mover(fuera, reemplazar, 0.0, 0.2);
    if (t < 0.55) return mover(reemplazar, nuevo, 0.32, 0.46);
    return mover(nuevo, fuera, 0.56, 0.72);
  }

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      builder: (context, t, vuelta) {
        final c = _ejemplosReemplazo[vuelta % _ejemplosReemplazo.length];
        final dedo = _posDedo(t);
        final tocando =
            (t >= _toqueReemplazar && t < _toqueReemplazar + 0.04) || (t >= _toqueNuevo && t < _toqueNuevo + 0.04);
        final lista = walkthroughTramo(t, _toqueReemplazar + 0.04, _toqueReemplazar + 0.12) *
            (1 - walkthroughTramo(t, _toqueNuevo + 0.04, _toqueNuevo + 0.1));
        final paso = walkthroughTramo(t, 0.58, 0.74);

        return Stack(
          children: [
            // Quien se va: arranca con 2/5 pickeados; al final le queda solo lo pickeado.
            Positioned(
              left: 12,
              right: 12,
              top: 14,
              child: _TarjetaPicker(
                nombre: c.sale,
                zona: c.zona,
                texto: paso < 0.5 ? '2/5 pickeados' : 'Terminó · 2',
                colorTexto: paso < 0.5 ? AppColors.sub : _verde,
                mostrarBoton: paso == 0,
                botonPresionado: t >= _toqueReemplazar && t < _toqueReemplazar + 0.04,
              ),
            ),
            // Quien entra: aparece con lo pendiente.
            if (paso > 0)
              Positioned(
                left: 12,
                right: 12,
                top: 112,
                child: Opacity(
                  opacity: paso,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - Curves.easeOutBack.transform(paso))),
                    child: _TarjetaPicker(
                      nombre: c.entra,
                      zona: c.zona,
                      texto: '3 ítems',
                      colorTexto: AppColors.sub,
                      mostrarBoton: false,
                    ),
                  ),
                ),
              ),
            // Selector de picker.
            if (lista > 0)
              Positioned(
                left: 40,
                right: 40,
                top: 104,
                child: Opacity(
                  opacity: lista,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4))],
                    ),
                    child: Column(
                      children: [
                        _OpcionPicker(nombre: c.entra, resaltada: t >= _toqueNuevo),
                        const _OpcionPicker(nombre: 'Otro picker', resaltada: false),
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(
              left: dedo.dx - WalkthroughDedo.radio,
              top: dedo.dy - WalkthroughDedo.radio,
              child: WalkthroughDedo(color: _fuerte, tocando: tocando),
            ),
          ],
        );
      },
    );
  }
}

class _TarjetaPicker extends StatelessWidget {
  const _TarjetaPicker({
    required this.nombre,
    required this.zona,
    required this.texto,
    required this.colorTexto,
    required this.mostrarBoton,
    this.botonPresionado = false,
  });

  final String nombre;
  final String zona;
  final String texto;
  final Color colorTexto;
  final bool mostrarBoton;
  final bool botonPresionado;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 86,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: _fuerte,
                child: Text(
                  nombre.characters.first,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  nombre,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ),
              Text(texto, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: colorTexto)),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Row(
              children: [
                const Icon(Icons.grid_view_outlined, size: 12, color: AppColors.muted),
                const SizedBox(width: 4),
                Text(zona, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
              ],
            ),
          ),
          const Spacer(),
          if (mostrarBoton)
            Align(
              alignment: Alignment.centerRight,
              child: AnimatedScale(
                duration: const Duration(milliseconds: 90),
                scale: botonPresionado ? 0.92 : 1,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.swap_horiz, size: 14, color: _oscuro),
                    SizedBox(width: 3),
                    Text(
                      'Reemplazar',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _oscuro),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OpcionPicker extends StatelessWidget {
  const _OpcionPicker({required this.nombre, required this.resaltada});

  final String nombre;
  final bool resaltada;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: resaltada ? _pastel : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 8, color: _verde),
          const SizedBox(width: 6),
          Text(nombre, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.text)),
        ],
      ),
    );
  }
}
