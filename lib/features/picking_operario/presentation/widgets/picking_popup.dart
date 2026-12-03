import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import 'picking_colores.dart';

/// Marco de los popups de Picking · Trabajo (completar tarea, reportar
/// problema): ventana centrada con esquinas redondeadas, encabezado pastel
/// con la ubicación y el producto bien visibles, y el contenido debajo con
/// scroll (el teclado nunca tapa los botones).
class PickingPopup extends StatelessWidget {
  const PickingPopup({
    super.key,
    required this.titulo,
    this.ubicacion,
    this.subtitulo,
    this.colorEncabezado = PickingColores.pastel,
    this.colorAcento = PickingColores.oscuro,
    this.icono = Icons.shopping_basket_outlined,
    required this.child,
    this.onCerrar,
  });

  final String titulo;

  /// Código de ubicación — se muestra como píldora arriba del título.
  final String? ubicacion;
  final String? subtitulo;
  final Color colorEncabezado;
  final Color colorAcento;
  final IconData icono;
  final Widget child;

  /// `null` = sin botón ✕ (p. ej. mientras se está enviando).
  final VoidCallback? onCerrar;

  static Future<T?> mostrar<T>(BuildContext context, WidgetBuilder builder) => showDialog<T>(
        context: context,
        barrierDismissible: false,
        builder: builder,
      );

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      backgroundColor: AppColors.pageBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: colorEncabezado,
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Icon(icono, color: colorAcento, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (ubicacion != null && ubicacion!.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: colorAcento, borderRadius: BorderRadius.circular(999)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.location_on, size: 13, color: Colors.white),
                                const SizedBox(width: 3),
                                Text(
                                  ubicacion!,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          titulo,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.2),
                        ),
                        if (subtitulo != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitulo!, style: const TextStyle(fontSize: 12.5, color: AppColors.sub)),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: onCerrar,
                    icon: const Icon(Icons.close),
                    color: AppColors.sub,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
