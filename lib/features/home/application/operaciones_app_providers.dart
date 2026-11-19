import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/utils/refresco_por_accion.dart';
import '../../auth/application/auth_controller.dart';

/// Estado EFECTIVO de los submódulos de Ajustes -> Operaciones (web) para el
/// almacén BASE del usuario — `GET /operaciones/resumen/app` (ver
/// `operaciones_resumen_service.py::operaciones_app_modulos_get`). El Home lo
/// usa para ocultar la tarjeta de cada submódulo apagado:
///   - Picking apagado -> "Picking" y "Asignar pickers"
///   - Control apagado -> "Control de calidad"
///   - Carga apagada   -> "Cargar camión"
///   - Operaciones apagado -> además "Entregar pedido" (Entrega apagada sola
///     NO la oculta: pasa a "Entrega simple", que se confirma desde ahí).
class OperacionesApp {
  const OperacionesApp({
    required this.picking,
    required this.control,
    required this.carga,
    required this.entrega,
  });

  /// Todo prendido — comportamiento de siempre, para cuando no se pudo
  /// consultar (ej. acceso `public.`, que no sirve esta ruta).
  static const todoHabilitado = OperacionesApp(picking: true, control: true, carga: true, entrega: true);

  factory OperacionesApp.fromJson(Map<String, dynamic> j) => OperacionesApp(
        picking: j['picking_habilitado'] as bool? ?? true,
        control: j['control_habilitado'] as bool? ?? true,
        carga: j['carga_habilitada'] as bool? ?? true,
        entrega: j['entrega_app'] as bool? ?? true,
      );

  final bool picking;
  final bool control;
  final bool carga;
  final bool entrega;

  /// ¿La tarjeta del Home con esta ruta queda visible según la config?
  bool permiteRuta(String ruta) {
    switch (ruta) {
      case '/picking-operario':
      case '/picking-asignacion':
        return picking;
      case '/picking-control':
        return control;
      case '/expedicion':
        return carga;
      case '/entrega':
        return entrega;
      default:
        return true;
    }
  }
}

/// Falla abierto (todo habilitado) a propósito: la ruta no está en el
/// allowlist de `public.`, y ahí "Entregar pedido" tiene que seguir
/// apareciendo. Se refresca con cada acción del usuario (volver a la app,
/// escritura exitosa), así un cambio en la web se ve sin reabrir la app.
final operacionesAppProvider = FutureProvider.autoDispose<OperacionesApp>((ref) async {
  refrescarEnAcciones(ref);
  final usuario = ref.watch(authControllerProvider).value;
  if (usuario == null) return OperacionesApp.todoHabilitado;
  try {
    final res = await ref.watch(dioClientProvider).dio.get<Map<String, dynamic>>('/operaciones/resumen/app');
    return OperacionesApp.fromJson(res.data!);
  } catch (_) {
    return OperacionesApp.todoHabilitado;
  }
});
