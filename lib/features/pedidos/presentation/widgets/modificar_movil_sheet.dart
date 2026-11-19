import 'package:flutter/material.dart';

import '../../../../core/widgets/form_sheet.dart';
import '../../../../core/widgets/picker_field.dart';
import '../../../../core/widgets/selector_sheet.dart';
import '../../data/pedidos_repository.dart';
import '../../domain/pedido_models.dart';

String _etiqueta(VehiculoEntregaSimple v) =>
    v.patente != null && v.patente!.isNotEmpty
    ? '${v.nombre} (${v.patente})'
    : v.nombre;

/// Edita el móvil de entrega de un pedido ya creado — acción "Modificar
/// móvil" del menú de ajustes en `PedidoInfoScreen`. Usa `PATCH
/// /pedidos/{id}` (campo `id_vehiculo_entrega`, editable en BORRADOR y
/// ACTIVO, ver `pedidos_service.py`). Si la config de creación lo marca
/// obligatorio no se puede dejar vacío (el servidor también lo valida).
/// Devuelve `true` si guardó, `false` si se canceló.
Future<bool> abrirModificarMovilSheet(
  BuildContext context,
  PedidosRepository repositorio,
  PedidoDetalle detalle, {
  bool obligatorio = false,
}) async {
  VehiculoEntregaSimple? vehiculo = detalle.idVehiculoEntrega != null
      ? VehiculoEntregaSimple(
          idVehiculo: detalle.idVehiculoEntrega!,
          nombre: detalle.vehiculoNombre ?? '',
          patente: detalle.vehiculoPatente,
        )
      : null;

  final ok = await showFormSheet(
    context,
    titulo: 'Modificar móvil',
    textoGuardar: 'Guardar',
    initialChildSize: 0.4,
    minChildSize: 0.28,
    camposBuilder: (context, setStateSheet) => [
      PickerField(
        label: 'Móvil${obligatorio ? ' *' : ''}',
        value: vehiculo != null ? _etiqueta(vehiculo!) : null,
        placeholder: 'Sin asignar',
        onClear: obligatorio
            ? null
            : () => setStateSheet(() => vehiculo = null),
        onTap: () async {
          final elegido = await showSelectorSheet<VehiculoEntregaSimple>(
            context,
            titulo: 'Elegir móvil',
            cargar: (q) => repositorio.vehiculosListar(q: q),
            etiqueta: (v) => v.nombre,
            subtitulo: (v) => v.patente,
            seleccionado: vehiculo,
            esIgual: (v) => v.idVehiculo == vehiculo?.idVehiculo,
          );
          if (elegido != null) setStateSheet(() => vehiculo = elegido);
        },
      ),
    ],
    onGuardar: () async {
      if (obligatorio && vehiculo == null) {
        throw Exception('Elegí un móvil');
      }
      await repositorio.patch(
        idPedido: detalle.idPedido,
        expectedVersion: detalle.rowVersion,
        patch: {'id_vehiculo_entrega': vehiculo?.idVehiculo},
      );
    },
  );

  return ok == true;
}
