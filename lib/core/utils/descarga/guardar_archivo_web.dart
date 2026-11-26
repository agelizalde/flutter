import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<String> guardarYAbrirArchivo(
  Uint8List bytes, {
  required String nombre,
  required String mime,
  String subcarpeta = 'descargas',
}) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = nombre
    ..style.display = 'none';
  web.document.body?.appendChild(a);
  a.click();
  a.remove();
  // Darle tiempo al navegador a tomar la descarga antes de liberar la URL.
  Future<void>.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return 'Archivo descargado ($nombre).';
}
