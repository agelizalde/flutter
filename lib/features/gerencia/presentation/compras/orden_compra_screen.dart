import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/parsing.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_compras_models.dart';
import '../../domain/gerencia_models.dart' show MonedaFmt;
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/pedido_comun.dart';
import 'oc_proceso_hoja.dart';

/// Gerencia · Orden de compra (`/gerencia/orden-compra/:id`), mismo esquema
/// que Gerencia · Presupuesto: cabecera proveedor (código arriba), datos
/// principales, avance de recepción, ítems (cada uno abre su hoja) y totales.
/// ⋮ = Proceso (circuito completo con usuarios y respaldos), Condiciones,
/// Datos técnicos.
class GerenciaOrdenCompraScreen extends ConsumerWidget {
  const GerenciaOrdenCompraScreen({super.key, required this.idOc});

  final int idOc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaOrdenCompraProvider(idOc));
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
                rotulo: d?.oc.codigo ?? 'Gerencia · Compras',
                titulo: d?.oc.proveedor ?? 'Orden de compra',
                tituloLineas: 2,
                acciones: [
                  if (d != null)
                    MenuPuntos(
                      opciones: const [
                        ('proceso', Icons.timeline_rounded, 'Proceso'),
                        ('condiciones', Icons.handshake_outlined, 'Condiciones'),
                        ('tecnico', Icons.manage_search_rounded, 'Datos técnicos'),
                      ],
                      onSeleccion: (v) => switch (v) {
                        'proceso' => mostrarProcesoOc(context, idOc: d.oc.idOc, codigo: d.oc.codigo),
                        'condiciones' => _condiciones(context, d),
                        _ => _tecnico(context, d),
                      },
                    ),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaOrdenCompraProvider(idOc).future)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: async.when(
                        loading: () => const [
                          Padding(
                            padding: EdgeInsets.all(40),
                            child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                          ),
                        ],
                        error: (e, _) => [
                          VidrioClaro(
                            child: Column(
                              children: [
                                Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                TextButton(
                                  onPressed: () => ref.invalidate(gerenciaOrdenCompraProvider(idOc)),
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

  List<Widget> _contenido(BuildContext context, OcDetalle d) {
    final oc = d.oc;
    final pedido = d.items.fold<double>(0, (a, i) => a + i.cantidad);
    final recibido = d.items.fold<double>(0, (a, i) => a + i.recibida.clamp(0, i.cantidad));
    final avance = pedido > 0 ? (recibido / pedido).clamp(0.0, 1.0) : 0.0;
    final hoy = DateTime.now();
    final entregaVencida = oc.estado == 'APROBADO' &&
        oc.fechaEntrega != null &&
        oc.fechaEntrega!.isBefore(DateTime(hoy.year, hoy.month, hoy.day)) &&
        avance < 1;
    final obs = d.texto('observacion');
    final motivo = d.texto('motivo_rechazo') ?? d.texto('motivo_cierre');

    return [
      GrillaDatos(
        datos: [
          DatoPrincipal(
            icono: Icons.flag_outlined,
            etiqueta: 'Estado',
            valor: etiquetaEstado(oc.estado),
            punto: colorEstado(oc.estado).$2,
            detalle: oc.estadoOperativo == null ? null : 'Recepción ${etiquetaEstado(oc.estadoOperativo!).toLowerCase()}',
          ),
          DatoPrincipal(icono: Icons.payments_outlined, etiqueta: 'Total', valor: oc.moneda.formatear(oc.total)),
          DatoPrincipal(
            icono: Icons.event_outlined,
            etiqueta: 'Emisión',
            valor: fFecha(oc.fechaEmision),
            detalle: oc.solicitante == null ? null : 'por ${oc.solicitante}',
          ),
          DatoPrincipal(
            icono: Icons.local_shipping_outlined,
            etiqueta: 'Entrega estimada',
            valor: fFecha(oc.fechaEntrega),
            detalle: entregaVencida ? 'Vencida' : null,
            color: entregaVencida ? rojoAlerta : null,
          ),
        ],
      ),
      if (oc.estado != 'ANULADO' && oc.estado != 'BORRADOR' && pedido > 0) ...[
        const RotuloBeige('Recepción'),
        VidrioClaro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('${formatNumeroPy(avance * 100, maxDecimales: 0)}%',
                      style: TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800, color: avance >= 1 ? verdeOk : Tinta.fuerte)),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('de lo pedido ya recibido', style: TextStyle(fontSize: 12.5, color: Tinta.media))),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: avance,
                  minHeight: 8,
                  backgroundColor: Tinta.borde,
                  color: avance >= 1 ? verdeOk : const Color(0xFFD97706),
                ),
              ),
            ],
          ),
        ),
      ],
      RotuloBeige('Ítems', trailing: '${d.items.length}'),
      if (d.items.isEmpty)
        const VacioBeige(Icons.list_alt_rounded, 'La OC no tiene ítems')
      else
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (final (i, it) in d.items.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _ItemFila(it: it, moneda: oc.moneda, onTap: () => _hojaItem(context, d, it)),
              ],
            ],
          ),
        ),
      const RotuloBeige('Totales'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            FilaTecnica(
              d.raw['impuesto_incluido'] == true ? 'Subtotal (con IVA)' : 'Subtotal',
              oc.moneda.formatear(d.numero('subtotal_importe')),
            ),
            if (d.numero('total_descuento_importe') > 0)
              FilaTecnica('Descuento', '− ${oc.moneda.formatear(d.numero('total_descuento_importe'))}'),
            FilaTecnica(
              d.raw['impuesto_incluido'] == true ? 'IVA (incluido)' : 'IVA',
              oc.moneda.formatear(d.numero('total_impuestos_importe')),
            ),
            const Divider(height: 14, color: Tinta.borde),
            FilaTecnica('Total', oc.moneda.formatear(oc.total)),
          ],
        ),
      ),
      if (motivo != null) ...[
        RotuloBeige(oc.estado == 'ANULADO' ? 'Motivo de anulación' : 'Motivo'),
        VidrioClaro(child: Text(motivo, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
      ],
      if (obs != null) ...[
        const RotuloBeige('Observación'),
        VidrioClaro(child: Text(obs, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
      ],
      const SizedBox(height: 14),
      VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        onTap: () => context.push('/gerencia/proveedor/${oc.idProveedor}'),
        child: Row(
          children: [
            AvatarCliente(nombre: oc.proveedor, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ver proveedor', style: TextStyle(fontSize: 11.5, color: Tinta.media)),
                  Text(oc.proveedor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
          ],
        ),
      ),
    ];
  }

  void _hojaItem(BuildContext context, OcDetalle d, OcItem it) {
    final m = d.oc.moneda;
    final u = it.unidad ?? '';
    String cant(double v) => '${formatNumeroPy(v)} $u'.trim();
    final pendiente = (it.cantidad - it.recibida).clamp(0, double.infinity).toDouble();
    mostrarHojaBeige(
      context,
      titulo: it.producto,
      subtitulo: [?it.codigo, d.oc.codigo].join(' · '),
      hijos: [
        GrillaDatos(
          datos: [
            DatoPrincipal(icono: Icons.shopping_cart_outlined, etiqueta: 'Pedido', valor: cant(it.cantidad)),
            DatoPrincipal(
              icono: Icons.inventory_2_outlined,
              etiqueta: 'Recibido',
              valor: cant(it.recibida),
              color: it.recibida >= it.cantidad && it.cantidad > 0 ? verdeOk : null,
            ),
            DatoPrincipal(
              icono: Icons.hourglass_bottom_rounded,
              etiqueta: 'Pendiente',
              valor: cant(pendiente),
              color: pendiente > 0 ? const Color(0xFFB45309) : Tinta.suave,
            ),
            DatoPrincipal(
              icono: Icons.card_giftcard_outlined,
              etiqueta: 'Cortesía',
              valor: it.cortesia > 0 ? cant(it.cortesia) : 'No',
              color: it.cortesia > 0 ? null : Tinta.suave,
            ),
          ],
        ),
        const RotuloBeige('Precio'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Precio unitario', m.formatear(it.precio)),
              if (it.descuentoPorcentaje > 0) FilaTecnica('Descuento', '${formatNumeroPy(it.descuentoPorcentaje, maxDecimales: 2)}%'),
              FilaTecnica('IVA', it.tasa == null ? '—' : '${formatNumeroPy(it.tasa!, maxDecimales: 1)}%'),
              FilaTecnica('Total de la línea', m.formatear(it.total)),
              if (it.precioFacturado != null && it.precioFacturado! > 0) ...[
                const Divider(height: 14, color: Tinta.borde),
                FilaTecnica('Precio facturado', m.formatear(it.precioFacturado!)),
                if (it.precio > 0)
                  FilaTecnica(
                    'Diferencia vs OC',
                    '${it.precioFacturado! >= it.precio ? '+' : ''}'
                        '${formatNumeroPy((it.precioFacturado! - it.precio) / it.precio * 100, maxDecimales: 1)}%',
                  ),
              ],
            ],
          ),
        ),
        if (it.idProducto != null) ...[
          const SizedBox(height: 14),
          VidrioClaro(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            onTap: () {
              Navigator.of(context).pop();
              context.push('/gerencia/producto/${it.idProducto}?tab=0');
            },
            child: const Row(
              children: [
                Icon(Icons.timeline_rounded, color: Tinta.fuerte),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Historial del producto',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                ),
                Icon(Icons.chevron_right_rounded, color: Tinta.suave),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _condiciones(BuildContext context, OcDetalle d) {
    final plazo = (d.raw['plazo_pago_dias'] as num?)?.toInt() ?? 0;
    mostrarHojaBeige(
      context,
      titulo: 'Condiciones',
      subtitulo: d.oc.codigo,
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Forma de pago', etiquetaEstado(d.texto('forma_pago') ?? '—')),
              if (plazo > 0) FilaTecnica('Plazo', '$plazo días'),
              FilaTecnica('Moneda', d.texto('moneda_codigo') ?? '—'),
              if ((d.raw['moneda_codigo'] ?? 'PYG') != 'PYG')
                FilaTecnica('Tipo de cambio', formatNumeroPy(d.numero('tipo_cambio'), maxDecimales: 2)),
              FilaTecnica('Precios', d.raw['impuesto_incluido'] == true ? 'IVA incluido' : 'IVA aparte'),
              FilaTecnica('Almacén', d.texto('almacen_nombre') ?? '—'),
              FilaTecnica('Solicitante', d.oc.solicitante ?? '—'),
              FilaTecnica('Aprobador', d.texto('aprobador_nombre') ?? '—'),
            ],
          ),
        ),
      ],
    );
  }

  void _tecnico(BuildContext context, OcDetalle d) {
    mostrarHojaBeige(
      context,
      titulo: 'Datos técnicos',
      subtitulo: d.oc.codigo,
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('ID interno', '#${d.oc.idOc}'),
              FilaTecnica('Tipo', etiquetaEstado(d.texto('tipo_oc') ?? '—')),
              FilaTecnica('Origen', etiquetaEstado(d.texto('origen_tipo') ?? '—')),
              FilaTecnica('Estado', d.oc.estado),
              FilaTecnica('Estado operativo', d.oc.estadoOperativo ?? '—'),
              FilaTecnica('Creada', fFechaHora(d.oc.creadoEn)),
              if (d.texto('cerrada_en') != null) FilaTecnica('Cerrada', fFechaHora(parseDateOrNull(d.raw['cerrada_en']))),
              FilaTecnica('RUC proveedor', [?d.texto('proveedor_ruc'), ?d.texto('proveedor_dv')].join('-')),
              FilaTecnica('ID proveedor', '#${d.oc.idProveedor}'),
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemFila extends StatelessWidget {
  const _ItemFila({required this.it, required this.moneda, required this.onTap});

  final OcItem it;
  final MonedaFmt moneda;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final completo = it.cantidad > 0 && it.recibida >= it.cantidad;
    final parcial = !completo && it.recibida > 0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(it.producto,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  const SizedBox(height: 2),
                  Text(
                    '${formatNumeroPy(it.cantidad)} ${it.unidad ?? ''} × ${moneda.formatear(it.precio)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                  ),
                  if (completo || parcial)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        completo ? 'Recibido completo' : 'Recibido ${formatNumeroPy(it.recibida)} de ${formatNumeroPy(it.cantidad)}',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700, color: completo ? verdeOk : const Color(0xFFB45309)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(moneda.formatear(it.total), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave),
            ),
          ],
        ),
      ),
    );
  }
}
