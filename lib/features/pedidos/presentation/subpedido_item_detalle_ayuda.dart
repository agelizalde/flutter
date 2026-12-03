import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/walkthrough_modulo.dart';

/// Presentación "Conocé la pantalla" del Detalle del ítem — se abre desde el
/// (?) del AppBar de `SubpedidoItemDetalleScreen` (o desde el menú ⋮ si el
/// usuario tiene acciones). El contenedor y las pantallas son comunes
/// (`walkthrough_modulo.dart`); acá solo vive el contenido y la demo. Mismo
/// azul que la ayuda de Pedidos.
Future<void> abrirAyudaDetalleItem(BuildContext context) =>
    abrirWalkthrough(context, _modulo);

const _pastel = Color(0xFFDBEAFE);
const _fuerte = AppColors.accent;
const _oscuro = AppColors.accentDark;
const _verde = Color(0xFF16A34A);

const _modulo = WalkthroughModulo(
  icono: Icons.inventory_2_outlined,
  nombre: 'Detalle del ítem',
  pastel: _pastel,
  fuerte: _fuerte,
  oscuro: _oscuro,
  proposito:
      'Ver qué pidió el cliente, qué producto le vamos a entregar y en qué anda: '
      'si ya se reservó, se pickeó, se controló, se cargó o se entregó.',
  pasos: [
    'Arriba está lo que pide el cliente (como él lo llama) y abajo lo que le entregamos nosotros.',
    '"¿En qué anda?" muestra solo los pasos que ya pasaron: reservado, pickeado (y en qué cajón), controlado, cargado y entregado.',
    'Si aparece el recuadro naranja "Ojo con este producto", es una indicación fija del cliente: leela antes de preparar.',
  ],
  consejo:
      'Deslizá la pantalla hacia abajo para actualizar el seguimiento. '
      'Las cantidades del seguimiento están en la unidad del depósito (kg, unidades).',
  textoFinal: '¡Entendido!',
  demo: _DemoDetalleItem(),
);

typedef _Ejemplo = ({
  String pide,
  String entrega,
  String cantidad,
  String cajon,
  String obs,
});

/// Cada vuelta de la demo usa el siguiente ejemplo.
const _ejemplos = <_Ejemplo>[
  (
    pide: 'Costilla de vaca',
    entrega: 'Costilla ancha x/kg',
    cantidad: '5 kg',
    cajon: 'Cajón COS-00012',
    obs: 'Siempre en piezas de 2 kg',
  ),
  (
    pide: 'Tomate liza',
    entrega: 'Tomate perita x/kg',
    cantidad: '8 kg',
    cajon: 'Cajón VER-00003',
    obs: 'Que sea mitad maduro',
  ),
  (
    pide: 'Arroz 5kg IB',
    entrega: 'Arroz tipo 1 5 kg',
    cantidad: '4 U.',
    cajon: 'Sin cajón',
    obs: 'No mandar marca Sol',
  ),
];

typedef _PasoDemo = ({IconData icono, Color color, String titulo});

const _pasos = <_PasoDemo>[
  (icono: Icons.lock_outline, color: _fuerte, titulo: 'Reservado'),
  (icono: Icons.shopping_basket_outlined, color: _fuerte, titulo: 'Pickeado'),
  (icono: Icons.fact_check_outlined, color: _verde, titulo: 'Controlado'),
  (icono: Icons.local_shipping_outlined, color: _fuerte, titulo: 'Cargado'),
  (icono: Icons.check_circle, color: _verde, titulo: 'Entregado'),
];

/// Demo — línea de tiempo de cada vuelta (0 a 1):
/// - 0–0,10 entran las dos tarjetas (pide / entregamos).
/// - 0,14 / 0,26 / 0,38 / 0,50 / 0,62 aparece cada paso del seguimiento con
///   un saltito del círculo (Pickeado muestra además el cajón).
/// - 0,72–0,84 cae con rebote el recuadro naranja "Ojo con este producto".
class _DemoDetalleItem extends StatelessWidget {
  const _DemoDetalleItem();

  static const _aparicion = [0.14, 0.26, 0.38, 0.50, 0.62];
  static const _yPasos = 64.0;
  static const _altoPaso = 18.0;

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      duracion: const Duration(milliseconds: 5200),
      builder: (context, t, vuelta) {
        final e = _ejemplos[vuelta % _ejemplos.length];
        final entrada = Curves.easeOutCubic.transform(
          walkthroughTramo(t, 0, 0.10),
        );
        final alerta = walkthroughTramo(t, 0.72, 0.84);

        return Stack(
          children: [
            // Lo que pide el cliente / lo que entregamos.
            Positioned(
              left: 10,
              right: 10,
              top: 8 - 10 * (1 - entrada),
              child: Opacity(
                opacity: entrada,
                child: Column(
                  children: [
                    _Tarjeta(
                      etiqueta: 'PIDE',
                      texto: e.pide,
                      cantidad: e.cantidad,
                      color: AppColors.muted,
                      fondo: AppColors.surface,
                    ),
                    const SizedBox(height: 4),
                    _Tarjeta(
                      etiqueta: 'ENTREGAMOS',
                      texto: e.entrega,
                      cantidad: e.cantidad,
                      color: _oscuro,
                      fondo: AppColors.accentSoft,
                    ),
                  ],
                ),
              ),
            ),
            // Seguimiento: los pasos van apareciendo.
            for (var i = 0; i < _pasos.length; i++)
              if (t >= _aparicion[i])
                Positioned(
                  left: 14,
                  right: 14,
                  top: _yPasos + i * _altoPaso,
                  height: _altoPaso,
                  child: _FilaPaso(
                    paso: _pasos[i],
                    valor: i == 4 ? '' : e.cantidad,
                    detalle: i == 1 ? e.cajon : null,
                    aparicion: walkthroughTramo(
                      t,
                      _aparicion[i],
                      _aparicion[i] + 0.1,
                    ),
                    conLinea:
                        i < _pasos.length - 1 &&
                        t >=
                            (i + 1 < _aparicion.length ? _aparicion[i + 1] : 1),
                  ),
                ),
            // Alerta del cliente.
            if (alerta > 0)
              Positioned(
                left: 10,
                right: 10,
                top: 160,
                height: 40,
                child: Transform.scale(
                  scale: Curves.elasticOut.transform(alerta),
                  child: _Alerta(texto: e.obs),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.etiqueta,
    required this.texto,
    required this.cantidad,
    required this.color,
    required this.fondo,
  });

  final String etiqueta;
  final String texto;
  final String cantidad;
  final Color color;
  final Color fondo;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: 0.6,
              ),
            ),
          ),
          Expanded(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          Text(
            cantidad,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaPaso extends StatelessWidget {
  const _FilaPaso({
    required this.paso,
    required this.valor,
    required this.aparicion,
    required this.conLinea,
    this.detalle,
  });

  final _PasoDemo paso;
  final String valor;
  final String? detalle;

  /// 0→1 al aparecer: el círculo da un saltito y la fila entra con fundido.
  final double aparicion;
  final bool conLinea;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: aparicion.clamp(0, 1),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (conLinea)
                  Positioned(
                    top: 14,
                    bottom: -4,
                    child: Container(width: 1.5, color: AppColors.border),
                  ),
                Transform.scale(
                  scale: 1 + 0.35 * math.sin(math.pi * aparicion),
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: paso.color.withValues(alpha: 0.15),
                    ),
                    child: Icon(paso.icono, size: 9, color: paso.color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            paso.titulo,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          if (detalle != null) ...[
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                detalle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 8.5, color: AppColors.muted),
              ),
            ),
          ] else
            const Spacer(),
          if (detalle != null) const SizedBox(width: 4),
          Text(
            valor,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: paso.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Alerta extends StatelessWidget {
  const _Alerta({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.alertTx.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: AppColors.alertTx,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ojo con este producto',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.alertTx,
                  ),
                ),
                Text(
                  texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
