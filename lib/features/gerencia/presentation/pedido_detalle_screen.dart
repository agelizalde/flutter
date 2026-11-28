import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_models.dart';
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/pedido_comun.dart';

/// Gerencia · Pedido (`/gerencia/pedido/:id`), estilo beige.
///   1. Cabecera: "Cliente - Sucursal" (código del pedido arriba, chico).
///   2. Datos principales: ETA · Estado · Móvil · Lugar de entrega.
///   3. Subpedidos: tipo + estado y su línea de tiempo; tocar abre
///      Gerencia · Subpedido.
/// Menú ⋮: Detalle técnico (datos internos, documentos, historial completo)
/// y Notas (observaciones + notas administrativas).
class GerenciaPedidoScreen extends ConsumerWidget {
  const GerenciaPedidoScreen({super.key, required this.idPedido});

  final int idPedido;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaPedidoProvider(idPedido));
    final pad = MediaQuery.paddingOf(context);
    final d = async.value;

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: d?.codigo ?? 'Gerencia · Pedido',
                titulo: d == null ? 'Pedido' : '${d.clienteNombre} - ${d.sucursalNombre ?? 'Sin sucursal'}',
                tituloLineas: 2,
                acciones: [
                  if (d != null)
                    MenuPuntos(
                      opciones: const [
                        ('tecnico', Icons.manage_search_rounded, 'Detalle técnico'),
                        ('notas', Icons.sticky_note_2_outlined, 'Notas'),
                      ],
                      onSeleccion: (v) => v == 'tecnico' ? _detalleTecnico(context, d) : _notas(context, d),
                    ),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaPedidoProvider(idPedido).future)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: async.when(
                        loading: () => const [
                          Padding(
                            padding: EdgeInsets.all(60),
                            child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                          ),
                        ],
                        error: (e, _) => [
                          VidrioClaro(
                            child: Column(
                              children: [
                                Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                TextButton(
                                  onPressed: () => ref.invalidate(gerenciaPedidoProvider(idPedido)),
                                  style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                  child: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        data: (d) => _contenido(context, d),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _contenido(BuildContext context, PedidoDetalle d) {
    final activos = d.subpedidos.where((s) => s.estado != 'ANULADO').toList();
    final anulado = d.estado == 'ANULADO';

    // Estado del pedido = el del subpedido menos avanzado (el que lo frena).
    final ordenados = [...activos]
      ..sort((a, b) => (etapaSubpedido(a.estado) ?? 0).compareTo(etapaSubpedido(b.estado) ?? 0));
    final estado = anulado ? 'ANULADO' : (ordenados.isEmpty ? d.estado : ordenados.first.estado);
    final atrasado = !anulado &&
        ordenados.isNotEmpty &&
        (etapaSubpedido(ordenados.first.estado) ?? 0) < 6 &&
        d.eta != null &&
        d.eta!.isBefore(DateTime.now());

    // Móvil y lugar: los del pedido o los de sus subpedidos.
    final moviles = {?d.vehiculoNombre, for (final s in activos) ?s.vehiculo}.toList();
    final lugares = {?d.lugarEntrega, for (final s in activos) ?s.lugarEntrega}.toList();

    return [
      GrillaDatos(
        datos: [
          DatoPrincipal(
            icono: atrasado ? Icons.schedule_rounded : Icons.event_outlined,
            etiqueta: 'ETA',
            valor: d.eta == null ? 'Sin ETA' : fFechaHora(d.eta),
            detalle: atrasado ? 'Atrasado' : null,
            color: atrasado ? rojoAlerta : null,
          ),
          DatoPrincipal(
            icono: Icons.flag_rounded,
            etiqueta: 'Estado',
            valor: etiquetaEstado(estado),
            punto: colorEstado(estado).$2,
            detalle: activos.length > 1 ? '${activos.length} subpedidos' : null,
          ),
          DatoPrincipal(
            icono: Icons.local_shipping_outlined,
            etiqueta: 'Móvil',
            valor: moviles.isEmpty ? 'Sin asignar' : moviles.join(', '),
            color: moviles.isEmpty ? Tinta.suave : null,
          ),
          DatoPrincipal(
            icono: Icons.place_outlined,
            etiqueta: 'Lugar de entrega',
            valor: lugares.isEmpty ? 'Sin definir' : lugares.join(', '),
            detalle: lugares.length == 1 ? d.lugarEntregaDireccion : null,
            color: lugares.isEmpty ? Tinta.suave : null,
          ),
        ],
      ),
      RotuloBeige('Subpedidos', trailing: '${d.subpedidos.length}'),
      if (d.subpedidos.isEmpty) const VacioBeige(Icons.layers_outlined, 'El pedido no tiene subpedidos'),
      for (final s in d.subpedidos) ...[
        _SubpedidoFila(s: s, onTap: () => context.push('/gerencia/pedido/${d.idPedido}/subpedido/${s.id}')),
        const SizedBox(height: 10),
      ],
    ];
  }

  void _notas(BuildContext context, PedidoDetalle d) {
    final obs = d.observaciones?.trim();
    mostrarHojaBeige(
      context,
      titulo: 'Notas',
      subtitulo: '${d.codigo} · ${d.clienteNombre}',
      hijos: [
        if (obs != null && obs.isNotEmpty) ...[
          const RotuloBeige('Observaciones del pedido'),
          VidrioClaro(child: Text(obs, style: const TextStyle(fontSize: 14, height: 1.4, color: Tinta.fuerte))),
        ],
        const RotuloBeige('Notas administrativas'),
        if (d.notas.isEmpty)
          const VacioBeige(Icons.sticky_note_2_outlined, 'Sin notas administrativas')
        else
          for (final n in d.notas) ...[
            VidrioClaro(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.titulo, style: const TextStyle(fontSize: 14, height: 1.4, color: Tinta.fuerte)),
                  const SizedBox(height: 6),
                  Text([fFechaHora(n.fecha), ?n.usuario].join(' · '), style: const TextStyle(fontSize: 11.5, color: Tinta.suave)),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  void _detalleTecnico(BuildContext context, PedidoDetalle d) {
    mostrarHojaBeige(
      context,
      titulo: 'Detalle técnico',
      subtitulo: d.codigo,
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Código', d.codigo),
              FilaTecnica('ID interno', '#${d.idPedido}'),
              FilaTecnica('Estado del pedido', etiquetaEstado(d.estado)),
              FilaTecnica('Creado', [fFechaHora(d.creadoEn), ?d.creadoPor].join(' · ')),
              if (d.almacenNombre != null) FilaTecnica('Almacén', d.almacenNombre!),
              if (d.ubicacionArmado != null) FilaTecnica('Ubicación de armado', d.ubicacionArmado!),
              FilaTecnica('Pedido simplificado', d.esSimplificado ? 'Sí' : 'No'),
              if (d.ocs.isNotEmpty) FilaTecnica('OC del cliente', d.ocs.join(', ')),
            ],
          ),
        ),
        RotuloBeige('Documentos', trailing: '${d.documentos.length}'),
        if (d.documentos.isEmpty)
          const VacioBeige(Icons.description_outlined, 'Sin facturas ni notas de crédito')
        else
          for (final doc in d.documentos) ...[DocumentoVentaCard(doc: doc), const SizedBox(height: 8)],
        RotuloBeige('Historial completo', trailing: '${d.timeline.length} eventos'),
        if (d.timeline.isEmpty)
          const VacioBeige(Icons.timeline_rounded, 'Sin eventos')
        else
          HistorialBeige(eventos: d.timeline, inicial: 25),
      ],
    );
  }
}

/// Fila de subpedido: tipo + estado y su línea de tiempo. Los anulados van
/// compactos (sin línea de tiempo).
class _SubpedidoFila extends StatelessWidget {
  const _SubpedidoFila({required this.s, required this.onTap});

  final SubpedidoDetalle s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final anulado = s.estado == 'ANULADO';
    return Opacity(
      opacity: anulado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
        onTap: onTap,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: s.tipoNombre ?? 'Subpedido', style: const TextStyle(fontWeight: FontWeight.w800)),
                        TextSpan(
                          text: '  #${s.id}',
                          style: const TextStyle(fontWeight: FontWeight.w500, color: Tinta.suave, fontSize: 12.5),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 15.5, color: Tinta.fuerte),
                  ),
                ),
                EstadoChip(s.estado, compacto: true),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
              ],
            ),
            if (!anulado) ...[
              const SizedBox(height: 16),
              Padding(padding: const EdgeInsets.only(right: 6), child: RecorridoSubpedido(hitos: s.hitos)),
            ],
          ],
        ),
      ),
    );
  }
}
