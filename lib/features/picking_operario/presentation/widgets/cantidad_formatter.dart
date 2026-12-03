import 'package:flutter/services.dart';

/// Solo dígitos y UN separador decimal ("." o ","); si la unidad no permite
/// decimales (`unidades.permite_decimales = 0`), solo dígitos. Mismo
/// criterio que el de Agregar ítem.
class CantidadInputFormatter extends TextInputFormatter {
  CantidadInputFormatter({required this.permiteDecimales});

  final bool permiteDecimales;

  static final _conDecimales = RegExp(r'^\d*([.,]\d*)?$');
  static final _entero = RegExp(r'^\d*$');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final valido = (permiteDecimales ? _conDecimales : _entero).hasMatch(newValue.text);
    return valido ? newValue : oldValue;
  }
}

String fmtCantidad(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
