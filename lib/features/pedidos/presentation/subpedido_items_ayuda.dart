import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/walkthrough_modulo.dart';

/// Presentación "Conocé la pantalla" de Pedidos · Ítems de subpedido — se
/// abre desde ⋮ → Ayuda de `SubpedidoItemsScreen`. El contenedor y las
/// pantallas son comunes (`walkthrough_modulo.dart`); acá solo vive el
/// contenido y la demo. Mismo azul que la ayuda de Pedidos.
Future<void> abrirAyudaItemsSubpedido(BuildContext context) =>
    abrirWalkthrough(context, _modulo);

const _pastel = Color(0xFFDBEAFE);
const _fuerte = AppColors.accent;
const _oscuro = AppColors.accentDark;

const _modulo = WalkthroughModulo(
  icono: Icons.list_alt,
  nombre: 'Ítems del subpedido',
  pastel: _pastel,
  fuerte: _fuerte,
  oscuro: _oscuro,
  proposito:
      'Ver todo lo que lleva este subpedido: cada producto, cuánto, en qué estado está '
      'y cómo lo pidió el cliente.',
  pasos: [
    'Cada tarjeta es un producto: en negro lo que entregamos y, debajo en gris, cómo lo pidió el cliente.',
    'Tocá un producto para ver su detalle: en qué anda, las observaciones del cliente y qué se puede hacer.',
    'En ⋮ tenés Información (quién pickeó, controló y cargó) y Observaciones; si hay alguna, vas a ver un punto rojo.',
  ],
  consejo:
      'Usá el buscador para encontrar un producto por nombre, código o como lo llama el cliente. '
      'Si dejás una observación, la ve todo el que abra este subpedido.',
  textoFinal: '¡Entendido!',
  demo: _DemoItems(),
);

typedef _Item = ({String nuestro, String cliente, String cantidad});

const _ejemplos = <List<_Item>>[
  [
    (
      nuestro: 'Costilla ancha x/kg',
      cliente: 'Costilla de vaca',
      cantidad: '5',
    ),
    (nuestro: 'Tomate perita x/kg', cliente: 'Tomate', cantidad: '8'),
    (nuestro: 'Cebolla blanca x/kg', cliente: 'Cebolla', cantidad: '3'),
  ],
  [
    (nuestro: 'Arroz tipo 1 5 kg', cliente: 'Arroz 5kg IB', cantidad: '4'),
    (nuestro: 'Aceite girasol 900 ml', cliente: 'Aceite', cantidad: '6'),
    (nuestro: 'Azúcar 1 kg', cliente: 'Azucar blanca', cantidad: '10'),
  ],
];

typedef _Estado = ({String etiqueta, Color bg, Color fg});

const _estados = <_Estado>[
  (etiqueta: 'Reservado', bg: AppColors.inBg, fg: AppColors.inTx),
  (etiqueta: 'Pickeado', bg: AppColors.waBg, fg: AppColors.waTx),
  (etiqueta: 'Controlado', bg: AppColors.okBg, fg: AppColors.okTx),
];

/// Demo — línea de tiempo de cada vuelta (0 a 1):
/// - 0–0,10 entran las tarjetas.
/// - 0,16 / 0,30 el primer ítem avanza de estado (saltito de la píldora).
/// - 0,40–0,52 el dedo va al ⋮ (que tiene el punto rojo); 0,52–0,56 toca.
/// - 0,56–0,64 se abre el menú; 0,66–0,76 el dedo baja a "Observaciones"
///   (con el punto rojo); 0,76–0,80 toca y el ítem se resalta.
class _DemoItems extends StatelessWidget {
  const _DemoItems();

  static const _cambios = [0.16, 0.30];
  static const _pMenu = Offset(250, 16);
  static const _pObs = Offset(196, 76);
  static const _yTarjetas = 34.0;
  static const _altoTarjeta = 50.0;

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      duracion: const Duration(milliseconds: 5000),
      builder: (context, t, vuelta) {
        final items = _ejemplos[vuelta % _ejemplos.length];
        final entrada = Curves.easeOutCubic.transform(
          walkthroughTramo(t, 0, 0.10),
        );
        final paso = _cambios.where((k) => t >= k).length;
        final salto = paso > 0
            ? walkthroughTramo(t, _cambios[paso - 1], _cambios[paso - 1] + 0.1)
            : 1.0;
        final menu = walkthroughTramo(t, 0.56, 0.64);
        final tocaMenu = t >= 0.52 && t < 0.56;
        final tocaObs = t >= 0.76 && t < 0.80;
        final obsResaltada = t >= 0.76;

        const fuera = Offset(250, WalkthroughDemo.alto + 30);
        final Offset dedo;
        if (t < 0.56) {
          dedo = Offset.lerp(
            fuera,
            _pMenu,
            Curves.easeInOutCubic.transform(walkthroughTramo(t, 0.40, 0.52)),
          )!;
        } else if (t < 0.80) {
          dedo = Offset.lerp(
            _pMenu,
            _pObs,
            Curves.easeInOutCubic.transform(walkthroughTramo(t, 0.66, 0.76)),
          )!;
        } else {
          dedo = Offset.lerp(
            _pObs,
            fuera,
            Curves.easeInOutCubic.transform(walkthroughTramo(t, 0.82, 0.92)),
          )!;
        }

        return Stack(
          children: [
            // Barra superior chiquita con ⋮ y su punto rojo.
            Positioned(
              left: 12,
              right: 8,
              top: 6,
              height: 22,
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ítems del subpedido',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  AnimatedScale(
                    duration: const Duration(milliseconds: 90),
                    scale: tocaMenu ? 0.8 : 1,
                    child: const _ConPunto(
                      child: Icon(
                        Icons.more_vert,
                        size: 18,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Positioned(
                left: 10,
                right: 10,
                top: _yTarjetas + i * (_altoTarjeta + 6) + 12 * (1 - entrada),
                height: _altoTarjeta,
                child: Opacity(
                  opacity: entrada,
                  child: _Tarjeta(
                    item: items[i],
                    estado: i == 0 ? _estados[paso] : _estados[0],
                    salto: i == 0 ? salto : 1,
                  ),
                ),
              ),
            if (menu > 0)
              Positioned(
                right: 10,
                top: 26,
                child: Transform.scale(
                  scale: 0.85 + 0.15 * Curves.easeOutBack.transform(menu),
                  alignment: Alignment.topRight,
                  child: Opacity(
                    opacity: menu,
                    child: _Menu(obsResaltada: obsResaltada),
                  ),
                ),
              ),
            Positioned(
              left: dedo.dx - WalkthroughDedo.radio,
              top: dedo.dy - WalkthroughDedo.radio,
              child: WalkthroughDedo(
                color: _fuerte,
                tocando: tocaMenu || tocaObs,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Punto rojo arriba a la derecha de un ícono/texto.
class _ConPunto extends StatelessWidget {
  const _ConPunto({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -1,
          top: -1,
          child: Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: Color(0xFFDC2626),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.item,
    required this.estado,
    required this.salto,
  });

  final _Item item;
  final _Estado estado;
  final double salto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.nuestro,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Text(
                item.cantidad,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 6),
              Transform.scale(
                scale: 1 + 0.25 * math.sin(math.pi * salto),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: estado.bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    estado.etiqueta,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: estado.fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  item.cliente,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppColors.sub,
                  ),
                ),
              ),
              Text(
                item.cantidad,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.sub,
                ),
              ),
              const SizedBox(width: 52),
            ],
          ),
        ],
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.obsResaltada});

  final bool obsResaltada;

  @override
  Widget build(BuildContext context) {
    Widget fila(
      IconData icono,
      String texto, {
      bool punto = false,
      bool resaltada = false,
    }) {
      return Container(
        width: 128,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        color: resaltada ? AppColors.accentSoft : Colors.transparent,
        child: Row(
          children: [
            Icon(icono, size: 13, color: AppColors.sub),
            const SizedBox(width: 7),
            punto
                ? _ConPunto(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(texto, style: _estilo),
                    ),
                  )
                : Text(texto, style: _estilo),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          fila(Icons.info_outline, 'Información'),
          fila(
            Icons.chat_bubble_outline,
            'Observaciones',
            punto: true,
            resaltada: obsResaltada,
          ),
          fila(Icons.help_outline, 'Ayuda'),
        ],
      ),
    );
  }

  static const _estilo = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );
}
