import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<String> guardarYAbrirArchivo(
  Uint8List bytes, {
  required String nombre,
  required String mime,
  String subcarpeta = 'descargas',
}) async {
  Directory base;
  try {
    base = await getApplicationDocumentsDirectory();
  } on MissingPluginException {
    // path_provider sin registrar en este build: carpeta temporal de Dart
    // (open_filex igual la abre, su FileProvider cubre toda la app).
    base = Directory.systemTemp;
  }
  final carpeta = Directory('${base.path}/$subcarpeta');
  if (!carpeta.existsSync()) carpeta.createSync(recursive: true);
  final archivo = File('${carpeta.path}/$nombre');
  await archivo.writeAsBytes(bytes, flush: true);
  final res = await OpenFilex.open(archivo.path, type: mime);
  return res.type == ResultType.done
      ? 'Archivo descargado.'
      : 'Guardado en ${archivo.path} (no hay app para abrirlo: ${res.message}).';
}
