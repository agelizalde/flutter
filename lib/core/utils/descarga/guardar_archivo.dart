/// Guarda/abre un archivo generado en memoria (ej. el PDF de una remisión),
/// en cualquier plataforma:
/// - Android/iOS/escritorio: lo escribe en la carpeta de la app y lo abre
///   con el visor del sistema (open_filex).
/// - Web (la app corriendo en el navegador): no hay sistema de archivos
///   (`dart:io` tira "Unsupported operation: _Namespace" y path_provider no
///   existe) → dispara la descarga del navegador.
///
/// Devuelve un texto para mostrarle al usuario.
library;

export 'guardar_archivo_io.dart' if (dart.library.js_interop) 'guardar_archivo_web.dart';
