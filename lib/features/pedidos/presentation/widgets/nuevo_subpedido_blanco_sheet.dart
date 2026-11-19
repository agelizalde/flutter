import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/form_sheet.dart';
import '../../../../core/widgets/picker_field.dart';
import '../../../../core/widgets/selector_sheet.dart';
import '../../data/pedidos_repository.dart';
import '../../domain/pedido_models.dart';

/// "Subpedido en blanco" sobre un pedido ya creado, desde `PedidoInfoScreen`
/// — solo si "Cargar subpedido en blanco" está prendido en Ajustes -> Ventas
/// -> Nuevo pedido (`PedidosConfigCreacion.appSubpedidoBlancoHabilitado`).
/// Se elige únicamente el tipo; el subpedido nace en BORRADOR sin ítems y
/// los ítems se cargan después desde la web. Devuelve el tipo elegido, o
/// `null` si se canceló.
Future<SubpedidoTipoSimple?> abrirNuevoSubpedidoBlancoSheet(
  BuildContext context,
  PedidosRepository repositorio, {
  required int idPedido,
}) async {
  SubpedidoTipoSimple? tipo;

  final ok = await showFormSheet(
    context,
    titulo: 'Subpedido en blanco',
    textoGuardar: 'Crear subpedido',
    camposBuilder: (context, setStateSheet) => [
      PickerField(
        label: 'Tipo de subpedido *',
        value: tipo?.nombre,
        placeholder: 'Elegí un tipo',
        onTap: () async {
          final elegido = await showSelectorSheet<SubpedidoTipoSimple>(
            context,
            titulo: 'Elegir tipo de subpedido',
            cargar: (q) => repositorio.tiposSubpedidoListar(q: q),
            etiqueta: (t) => t.nombre,
            seleccionado: tipo,
            esIgual: (t) =>
                t.idPedidoSubpedidoTipo == tipo?.idPedidoSubpedidoTipo,
          );
          if (elegido != null) setStateSheet(() => tipo = elegido);
        },
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6, left: 4),
        child: Text(
          'Se crea vacío, en borrador. Los ítems se cargan después desde la web.',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ),
    ],
    onGuardar: () async {
      if (tipo == null) throw Exception('Elegí un tipo de subpedido');
      await repositorio.crearSubpedidoEnBlanco(
        idPedido: idPedido,
        idPedidoSubpedidoTipo: tipo!.idPedidoSubpedidoTipo,
      );
    },
  );

  return ok == true ? tipo : null;
}
