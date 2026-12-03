import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/walkthrough_modulo.dart';

/// Ayuda de la pantalla "Picking · Trabajo" — se abre desde el (?) del
/// AppBar de `PickingTrabajoScreen`. Mismo patrón que `picking_ayuda.dart`
/// (contenedor común en `walkthrough_modulo.dart`), con una pantalla "Cómo
/// funciona" por cada parte de la pantalla: pickear un producto, qué hacer si
/// falta o está mal, y cajón + cierre.
///
/// Es estático: no lee la config del almacén (escaneos obligatorios, cajón,
/// etc.), así que describe el flujo general.
Future<void> abrirAyudaPickingTrabajo(BuildContext context) => abrirWalkthrough(context, _modulo);

const _pastel = Color(0xFFE0F2FE);
const _fuerte = Color(0xFF0EA5E9);
const _oscuro = Color(0xFF0369A1);
const _rojo = Color(0xFFDC2626);
const _rojoPastel = Color(0xFFFEE2E2);
const _verde = Color(0xFF22C55E);

const _modulo = WalkthroughModulo(
  icono: Icons.shopping_basket_outlined,
  nombre: 'Picking · Trabajo',
  pastel: _pastel,
  fuerte: _fuerte,
  oscuro: _oscuro,
  proposito: 'Acá pickeás una zona: ves qué productos buscar, en qué ubicación y cuánto llevar, '
      'y los vas confirmando uno por uno.',
  consejo: 'Arriba tenés el pedido, la zona, el cronómetro y la barra de avance. '
      'Si la sesión queda un rato sin actividad se cierra sola: volvés a elegir la zona y seguís donde estabas.',
  textoFinal: '¡A pickear!',
  tipos: [
    WalkthroughTipo(
      titulo: 'Pickear un producto',
      icono: Icons.touch_app_outlined,
      pasos: [
        'Tocá un producto de "Pendientes": se abre una ventana con la ubicación y cuánto llevar.',
        'Cargá lo que pickeaste (con − / + o escribiendo). Si querés, agregá una observación.',
        'Tocá "Confirmar picking": la tarea pasa a "Completadas".',
      ],
      demo: _DemoPickear(),
    ),
    WalkthroughTipo(
      titulo: 'Si falta o está mal',
      icono: Icons.report_problem_outlined,
      pasos: [
        'Si no había, había menos, o está dañado o vencido, tocá "Reportar problema".',
        'Elegí qué pasó y cuánto pudiste pickear en buen estado.',
        'Se pide un control de esa ubicación y, si hay stock en otra, te aparece como tarea nueva.',
      ],
      demo: _DemoProblema(),
    ),
    WalkthroughTipo(
      titulo: 'Cajón y cierre',
      icono: Icons.inbox_outlined,
      pasos: [
        'El cajón activo es donde ponés lo que pickeás; tocá "Cambiar" cuando se llena.',
        'Si te equivocaste, en una tarea completada tocá "Devolver".',
        'Al terminar la zona, tocá "Terminar picking" y dejá los cajones en armado.',
      ],
      demo: _DemoCierre(),
    ),
  ],
);

// ---------------------------------------------------------------------------
// Piezas comunes
// ---------------------------------------------------------------------------

const _sinEscala = TextStyle(color: AppColors.text);

Offset _mover(double t, Offset a, Offset b, double desde, double hasta) =>
    Offset.lerp(a, b, Curves.easeInOutCubic.transform(walkthroughTramo(t, desde, hasta)))!;

Widget _dedo(Offset p, bool tocando, {Color color = _fuerte}) => Positioned(
      left: p.dx - WalkthroughDedo.radio,
      top: p.dy - WalkthroughDedo.radio,
      child: WalkthroughDedo(color: color, tocando: tocando),
    );

class _Pildora extends StatelessWidget {
  const _Pildora(this.texto, {this.color = _oscuro});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_on, size: 9, color: Colors.white),
            const SizedBox(width: 2),
            Text(texto, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
          ],
        ),
      );
}

class _Fila extends StatelessWidget {
  const _Fila({required this.producto, required this.detalle, required this.check, this.presionada = false, this.extra});

  final String producto;
  final String detalle;

  /// 0 = pendiente; 0→1 = pasa a tilde con rebote.
  final double check;
  final bool presionada;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final hecha = check > 0;
    return AnimatedScale(
      duration: const Duration(milliseconds: 90),
      scale: presionada ? 0.97 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: hecha ? _pastel : AppColors.surface, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Transform.scale(
              scale: hecha ? Curves.elasticOut.transform(check) : 1,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hecha ? _fuerte : Colors.transparent,
                  border: Border.all(color: hecha ? _fuerte : AppColors.borderStrong, width: 2),
                ),
                child: hecha ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    producto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sinEscala.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    detalle,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: hecha ? FontWeight.w700 : FontWeight.w400,
                      color: hecha ? _oscuro : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            ?extra,
          ],
        ),
      ),
    );
  }
}

/// Botón de las demos (se "hunde" al tocarlo).
class _Boton extends StatelessWidget {
  const _Boton(this.texto, {required this.color, this.presionado = false, this.icono});

  final String texto;
  final Color color;
  final bool presionado;
  final IconData? icono;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        duration: const Duration(milliseconds: 90),
        scale: presionado ? 0.95 : 1,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icono != null) ...[
                Icon(icono, size: 12, color: Colors.white),
                const SizedBox(width: 4),
              ],
              Text(texto, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
            ],
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Demo 1: tocar un producto → popup → Confirmar → tilde
// ---------------------------------------------------------------------------

typedef _Ejemplo = ({String producto, String ubicacion, String cantidad, String otro, String otroDetalle});

const _ejemplosPickear = <_Ejemplo>[
  (producto: 'Galleta molida 5kg', ubicacion: 'A-03-02', cantidad: '10 un', otro: 'Aceite 900ml', otroDetalle: 'A-01-04 · 4 un'),
  (producto: 'Yogur frutilla 200g', ubicacion: 'F-02-01', cantidad: '24 un', otro: 'Manteca 200g', otroDetalle: 'F-01-02 · 10 un'),
  (producto: 'Detergente 750ml', ubicacion: 'L-01-01', cantidad: '8 un', otro: 'Lavandina 1L', otroDetalle: 'L-02-04 · 6 un'),
];

class _DemoPickear extends StatelessWidget {
  const _DemoPickear();

  static const _tocaFila = 0.18;
  static const _tocaBoton = 0.48;

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      duracion: const Duration(milliseconds: 4800),
      builder: (context, t, vuelta) {
        final e = _ejemplosPickear[vuelta % _ejemplosPickear.length];
        final pop = walkthroughTramo(t, 0.21, 0.29) * (1 - walkthroughTramo(t, 0.53, 0.6));
        final check = walkthroughTramo(t, 0.6, 0.74);
        final hechas = check > 0 ? 1 : 0;

        const fuera = Offset(250, 240);
        const fila = Offset(205, 66);
        const boton = Offset(135, 157);
        Offset dedo;
        if (t < 0.15) {
          dedo = _mover(t, fuera, fila, 0.0, 0.15);
        } else if (t < 0.45) {
          dedo = _mover(t, fila, boton, 0.3, 0.45);
        } else {
          dedo = _mover(t, boton, fuera, 0.7, 0.88);
        }
        final tocando = (t >= _tocaFila && t < _tocaFila + 0.04) || (t >= _tocaBoton && t < _tocaBoton + 0.04);

        return Stack(
          children: [
            Positioned(
              left: 14,
              right: 14,
              top: 12,
              child: Row(
                children: [
                  const Text('PENDIENTES',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.muted, letterSpacing: 1)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: _pastel, borderRadius: BorderRadius.circular(999)),
                    child: Text('$hechas/2',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _oscuro)),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              top: 44,
              height: 44,
              child: _Fila(
                producto: e.producto,
                detalle: check > 0 ? 'Pickeado: ${e.cantidad}' : '${e.ubicacion} · ${e.cantidad}',
                check: check,
                presionada: t >= _tocaFila && t < _tocaFila + 0.04,
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              top: 96,
              height: 44,
              child: _Fila(producto: e.otro, detalle: e.otroDetalle, check: 0),
            ),
            if (pop > 0) ...[
              Positioned.fill(child: ColoredBox(color: AppColors.ink.withValues(alpha: 0.28 * pop))),
              Positioned(
                left: 30,
                right: 30,
                top: 30,
                height: 150,
                child: Opacity(
                  opacity: pop,
                  child: Transform.scale(
                    scale: 0.9 + 0.1 * pop,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(color: AppColors.pageBg, borderRadius: BorderRadius.circular(16)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            color: _pastel,
                            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Pildora(e.ubicacion),
                                const SizedBox(height: 3),
                                Text(e.producto,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _sinEscala.copyWith(fontSize: 11.5, fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                            child: Row(
                              children: [
                                const Text('LLEVAR',
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.muted)),
                                const Spacer(),
                                Text(e.cantidad,
                                    style: _sinEscala.copyWith(fontSize: 17, fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                            child: SizedBox(
                              height: 26,
                              child: _Boton(
                                'Confirmar picking',
                                color: _oscuro,
                                icono: Icons.check_circle_outline,
                                presionado: t >= _tocaBoton && t < _tocaBoton + 0.04,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            _dedo(dedo, tocando),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Demo 2: popup → Reportar problema → motivo → Enviar → resumen
// ---------------------------------------------------------------------------

typedef _EjemploProblema = ({String producto, String ubicacion, int motivo, String otraUbicacion});

const _motivos = ['No había nada', 'Había menos', 'Dañado / roto', 'Vencido'];

const _ejemplosProblema = <_EjemploProblema>[
  (producto: 'Galleta molida 5kg', ubicacion: 'A-03-02', motivo: 0, otraUbicacion: 'B-02-01'),
  (producto: 'Yogur frutilla 200g', ubicacion: 'F-02-01', motivo: 3, otraUbicacion: 'F-05-02'),
  (producto: 'Lavandina 1L', ubicacion: 'L-02-04', motivo: 2, otraUbicacion: 'L-04-01'),
];

class _DemoProblema extends StatelessWidget {
  const _DemoProblema();

  static const _tocaLink = 0.2;
  static const _tocaMotivo = 0.42;
  static const _tocaEnviar = 0.58;

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      duracion: const Duration(milliseconds: 5600),
      builder: (context, t, vuelta) {
        final e = _ejemplosProblema[vuelta % _ejemplosProblema.length];
        final o1 = 1 - walkthroughTramo(t, 0.24, 0.3);
        final o2 = walkthroughTramo(t, 0.27, 0.33) * (1 - walkthroughTramo(t, 0.62, 0.68));
        final o3 = walkthroughTramo(t, 0.66, 0.74);
        final rojo = walkthroughTramo(t, 0.24, 0.3);
        final elegido = t >= _tocaMotivo + 0.02;

        const fuera = Offset(250, 240);
        const link = Offset(135, 150);
        final motivo = Offset(110, 70 + e.motivo * 24.0);
        const enviar = Offset(135, 171);
        Offset dedo;
        if (t < 0.2) {
          dedo = _mover(t, fuera, link, 0.0, 0.16);
        } else if (t < 0.42) {
          dedo = _mover(t, link, motivo, 0.28, 0.38);
        } else if (t < 0.58) {
          dedo = _mover(t, motivo, enviar, 0.46, 0.55);
        } else {
          dedo = _mover(t, enviar, fuera, 0.66, 0.86);
        }
        bool toca(double k) => t >= k && t < k + 0.04;

        return Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: AppColors.ink.withValues(alpha: 0.22))),
            Positioned(
              left: 18,
              right: 18,
              top: 12,
              bottom: 12,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: AppColors.pageBg, borderRadius: BorderRadius.circular(16)),
                child: Stack(
                  children: [
                    // encabezado: celeste → rojo al entrar a "Reportar problema"
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 40,
                      child: Container(
                        color: Color.lerp(_pastel, _rojoPastel, rojo),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            _Pildora(e.ubicacion, color: Color.lerp(_oscuro, _rojo, rojo)!),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                rojo > 0.5 ? 'Reportar problema' : e.producto,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _sinEscala.copyWith(fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // fase 1: cantidad + Confirmar + link
                    if (o1 > 0)
                      Positioned(
                        left: 10,
                        right: 10,
                        top: 48,
                        bottom: 8,
                        child: Opacity(
                          opacity: o1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Text('LLEVAR',
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.muted)),
                                  const Spacer(),
                                  Text('10 un', style: _sinEscala.copyWith(fontSize: 16, fontWeight: FontWeight.w900)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const SizedBox(
                                height: 26,
                                child: _Boton('Confirmar picking', color: _oscuro, icono: Icons.check_circle_outline),
                              ),
                              const SizedBox(height: 14),
                              AnimatedScale(
                                duration: const Duration(milliseconds: 90),
                                scale: toca(_tocaLink) ? 0.94 : 1,
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.report_problem_outlined, size: 12, color: _rojo),
                                    SizedBox(width: 4),
                                    Text('Reportar problema',
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _rojo)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // fase 2: motivos + Enviar
                    if (o2 > 0)
                      Positioned(
                        left: 10,
                        right: 10,
                        top: 46,
                        bottom: 8,
                        child: Opacity(
                          opacity: o2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < 4; i++)
                                Container(
                                  height: 20,
                                  margin: const EdgeInsets.only(bottom: 4),
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: elegido && i == e.motivo ? _rojoPastel : AppColors.surface,
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: elegido && i == e.motivo ? _rojo : AppColors.border,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(_motivos[i],
                                          style: _sinEscala.copyWith(fontSize: 10, fontWeight: FontWeight.w700)),
                                      const Spacer(),
                                      if (elegido && i == e.motivo)
                                        const Icon(Icons.check_circle, size: 11, color: _rojo),
                                    ],
                                  ),
                                ),
                              const Spacer(),
                              SizedBox(
                                height: 26,
                                child: _Boton('Enviar reporte',
                                    color: elegido ? _rojo : AppColors.borderStrong, presionado: toca(_tocaEnviar)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // fase 3: resumen
                    if (o3 > 0)
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 50,
                        bottom: 8,
                        child: Opacity(
                          opacity: o3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Transform.scale(
                                    scale: Curves.elasticOut.transform(walkthroughTramo(t, 0.68, 0.84)),
                                    child: const Icon(Icons.check_circle, size: 18, color: _verde),
                                  ),
                                  const SizedBox(width: 6),
                                  Text('Reporte enviado',
                                      style: _sinEscala.copyWith(fontSize: 12, fontWeight: FontWeight.w800)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _LineaResultado(
                                icono: Icons.alt_route,
                                color: _oscuro,
                                texto: 'Hay stock en ${e.otraUbicacion}: tenés una tarea nueva.',
                              ),
                              const SizedBox(height: 6),
                              _LineaResultado(
                                icono: Icons.fact_check_outlined,
                                color: AppColors.muted,
                                texto: 'Se pidió un control de stock de ${e.ubicacion}.',
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _dedo(dedo, toca(_tocaLink) || toca(_tocaMotivo) || toca(_tocaEnviar), color: _rojo),
          ],
        );
      },
    );
  }
}

class _LineaResultado extends StatelessWidget {
  const _LineaResultado({required this.icono, required this.color, required this.texto});

  final IconData icono;
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 12, color: color),
          const SizedBox(width: 5),
          Expanded(child: Text(texto, style: _sinEscala.copyWith(fontSize: 10.5))),
        ],
      );
}

// ---------------------------------------------------------------------------
// Demo 3: cajón activo + Devolver + Terminar picking → ¡Picking completo!
// ---------------------------------------------------------------------------

const _ejemplosCierre = <({String cajon, String armado, List<String> productos})>[
  (cajon: 'C-12', armado: 'ARM-01', productos: ['Galleta molida 5kg', 'Aceite 900ml']),
  (cajon: 'C-07', armado: 'ARM-03', productos: ['Yogur frutilla 200g', 'Manteca 200g']),
  (cajon: 'C-21', armado: 'ARM-02', productos: ['Detergente 750ml', 'Lavandina 1L']),
];

class _DemoCierre extends StatelessWidget {
  const _DemoCierre();

  static const _tocaTerminar = 0.34;

  @override
  Widget build(BuildContext context) {
    return WalkthroughDemo(
      duracion: const Duration(milliseconds: 4600),
      builder: (context, t, vuelta) {
        final e = _ejemplosCierre[vuelta % _ejemplosCierre.length];
        final cartel = walkthroughTramo(t, 0.38, 0.48);
        const fuera = Offset(250, 240);
        const boton = Offset(135, 168);
        final dedo = t < 0.34 ? _mover(t, fuera, boton, 0.1, 0.28) : _mover(t, boton, fuera, 0.62, 0.84);
        final tocando = t >= _tocaTerminar && t < _tocaTerminar + 0.04;

        return Stack(
          children: [
            Positioned(
              left: 12,
              right: 12,
              top: 12,
              height: 30,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: [
                    const Icon(Icons.inbox_outlined, size: 14, color: AppColors.text),
                    const SizedBox(width: 6),
                    Text('Cajón activo: ${e.cajon}',
                        style: _sinEscala.copyWith(fontSize: 10.5, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    const Text('Cambiar',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.accent)),
                  ],
                ),
              ),
            ),
            for (var i = 0; i < 2; i++)
              Positioned(
                left: 12,
                right: 12,
                top: 52 + i * 44.0,
                height: 38,
                child: _Fila(
                  producto: e.productos[i],
                  detalle: 'Pickeado · ${e.cajon}',
                  check: 1,
                  extra: const Text('Devolver',
                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.accent)),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              top: 152,
              height: 32,
              child: _Boton('Terminar picking',
                  color: _verde, icono: Icons.check_circle_outline, presionado: tocando),
            ),
            if (cartel > 0)
              Positioned.fill(
                child: Opacity(
                  opacity: cartel,
                  child: Container(
                    color: AppColors.pageBg,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Transform.scale(
                          scale: Curves.elasticOut.transform(walkthroughTramo(t, 0.42, 0.62)),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(color: _verde, shape: BoxShape.circle),
                            child: const Icon(Icons.check, color: Colors.white, size: 24),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text('¡Picking completo!', style: _sinEscala.copyWith(fontSize: 14, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                          'Dejá los cajones en ${e.armado}',
                          style: const TextStyle(fontSize: 11, color: AppColors.sub, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            _dedo(dedo, tocando, color: _verde),
          ],
        );
      },
    );
  }
}
