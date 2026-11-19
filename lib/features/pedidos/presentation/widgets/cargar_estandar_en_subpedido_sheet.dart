import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/form_sheet.dart';
import '../../../../core/widgets/picker_field.dart';
import '../../../../core/widgets/selector_sheet.dart';
import '../../data/pedidos_repository.dart';
import '../../domain/pedido_models.dart';

/// "Cargar desde estándar" en un subpedido vacío que ya existe (estado vacío
/// de `SubpedidoItemsScreen`). A diferencia de `abrirNuevoSubpedidoSheet`, no
/// crea subpedidos: se elige un estándar del cliente y, si tiene varios
/// subpedidos, cuál de ellos; sus productos se cargan en ESTE subpedido
/// (`POST /pedidos/estandar/{id}/cargar-en-subpedido`).
/// Devuelve cuántos ítems se cargaron, o `null` si se canceló.
Future<int?> abrirCargarEstandarEnSubpedidoSheet(
  BuildContext context,
  PedidosRepository repositorio, {
  required int idCliente,
  required int idPedidoSubpedido,
  String? tipoNombreActual,
}) async {
  PedidoEstandarResumen? estandar;
  List<EstandarSubpedidoOpcion> opciones = const [];
  EstandarSubpedidoOpcion? opcion;
  String? errorCarga;
  var cargandoOpciones = false;
  int? cargados;

  final ok = await showFormSheet(
    context,
    titulo: 'Cargar desde estándar',
    textoGuardar: 'Cargar productos',
    camposBuilder: (context, setStateSheet) => [
      PickerField(
        label: 'Estándar *',
        value: estandar?.nombre,
        placeholder: 'Elegí un estándar del cliente',
        onTap: () async {
          final elegido = await showSelectorSheet<PedidoEstandarResumen>(
            context,
            titulo: 'Elegir estándar',
            cargar: (q) => repositorio.estandaresDeCliente(idCliente, q: q),
            etiqueta: (e) => e.nombre,
            subtitulo: (e) =>
                '${e.cantidadSubpedidos} subpedido${e.cantidadSubpedidos != 1 ? 's' : ''} · '
                '${e.cantidadItems} ítem${e.cantidadItems != 1 ? 's' : ''}',
            seleccionado: estandar,
            esIgual: (e) => e.idPedidoEstandar == estandar?.idPedidoEstandar,
          );
          if (elegido == null) return;
          setStateSheet(() {
            estandar = elegido;
            opciones = const [];
            opcion = null;
            errorCarga = null;
            cargandoOpciones = true;
          });
          try {
            final lista = (await repositorio.subpedidosDeEstandar(
              elegido.idPedidoEstandar,
            )).where((o) => o.cantidadProductos > 0).toList();
            // Preselecciona: único subpedido, o el del mismo tipo que este.
            EstandarSubpedidoOpcion? pre;
            if (lista.length == 1) {
              pre = lista.first;
            } else if (tipoNombreActual != null) {
              for (final o in lista) {
                if (o.nombreTipo.toLowerCase() ==
                    tipoNombreActual.toLowerCase()) {
                  pre = o;
                  break;
                }
              }
            }
            setStateSheet(() {
              opciones = lista;
              opcion = pre;
              cargandoOpciones = false;
              if (lista.isEmpty) {
                errorCarga = 'Ese estándar no tiene productos para cargar';
              }
            });
          } catch (e) {
            setStateSheet(() {
              cargandoOpciones = false;
              errorCarga = 'No se pudo leer el estándar';
            });
          }
        },
      ),
      if (cargandoOpciones)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (opciones.length > 1) ...[
        const SizedBox(height: 12),
        PickerField(
          label: 'Subpedido del estándar *',
          value: opcion?.nombreTipo,
          placeholder: 'Elegí cuál cargar',
          onTap: () async {
            final elegida = await showSelectorSheet<EstandarSubpedidoOpcion>(
              context,
              titulo: 'Subpedido del estándar',
              cargar: (q) async => opciones
                  .where(
                    (o) => o.nombreTipo.toLowerCase().contains(q.toLowerCase()),
                  )
                  .toList(),
              etiqueta: (o) => o.nombreTipo,
              subtitulo: (o) =>
                  '${o.cantidadProductos} producto${o.cantidadProductos != 1 ? 's' : ''}',
              seleccionado: opcion,
              esIgual: (o) =>
                  o.idPedidoEstandarSubpedido ==
                  opcion?.idPedidoEstandarSubpedido,
            );
            if (elegida != null) setStateSheet(() => opcion = elegida);
          },
        ),
      ],
      if (opcion != null) ...[
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            'Se van a cargar ${opcion!.cantidadProductos} producto${opcion!.cantidadProductos != 1 ? 's' : ''} '
            'en este subpedido.',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
      ],
      if (errorCarga != null) ...[
        const SizedBox(height: 8),
        Text(
          errorCarga!,
          style: const TextStyle(fontSize: 12, color: AppColors.erTx),
        ),
      ],
    ],
    onGuardar: () async {
      if (estandar == null) throw Exception('Elegí un estándar');
      if (opcion == null) {
        throw Exception('Elegí qué subpedido del estándar cargar');
      }
      cargados = await repositorio.cargarEstandarEnSubpedido(
        idPedidoEstandar: estandar!.idPedidoEstandar,
        idPedidoEstandarSubpedido: opcion!.idPedidoEstandarSubpedido,
        idPedidoSubpedido: idPedidoSubpedido,
      );
    },
  );

  return ok == true ? cargados : null;
}
