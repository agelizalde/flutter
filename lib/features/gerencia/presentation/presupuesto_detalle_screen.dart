import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_models.dart';
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/pedido_comun.dart';

/// Gerencia · Presupuesto (`/gerencia/presupuesto/:id`), estilo beige (mismo
/// esquema que Gerencia · Pedido):
///   1. Cabecera: cliente (número del presupuesto arriba, chico).
///   2. Datos: Estado · Monto · Validez · Vendedor · Forma de pago · Margen.
///   3. Pedido generado (si lo hay) y la lista de ítems; tocar un ítem abre
///      su detalle (cómo lo pidió el cliente, precio, costo, margen).
/// Menú ⋮: Historial · Notas · Datos técnicos.
class GerenciaPresupuestoScreen extends ConsumerWidget {
  const GerenciaPresupuestoScreen({super.key, required this.idPresupuesto});

  final int idPresupuesto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaPresupuestoProvider(idPresupuesto));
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
                rotulo: d?.resumen.numero ?? 'Gerencia · Presupuesto',
                titulo: d?.resumen.clienteNombre ?? 'Presupuesto',
                tituloLineas: 2,
                acciones: [
                  if (d != null)
                    MenuPuntos(
                      opciones: const [
                        ('historial', Icons.history_rounded, 'Historial'),
                        ('notas', Icons.sticky_note_2_outlined, 'Notas'),
                        ('tecnico', Icons.manage_search_rounded, 'Datos técnicos'),
                      ],
                      onSeleccion: (v) => switch (v) {
                        'historial' => _historial(context, d),
                        'notas' => _notas(context, d),
                        _ => _datosTecnicos(context, d),
                      },
                    ),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaPresupuestoProvider(idPresupuesto).future)),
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
                                  onPressed: () => ref.invalidate(gerenciaPresupuestoProvider(idPresupuesto)),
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

  List<Widget> _contenido(BuildContext context, PresupuestoDetalle d) {
    final r = d.resumen;
    final hoy = DateTime.now();
    final abierto = r.estado == 'ENVIADA' || r.estado == 'BORRADOR';
    final vencido = abierto && r.fechaValidezFin != null && r.fechaValidezFin!.isBefore(hoy);
    final porVencer = abierto && !vencido && r.fechaValidezFin != null && r.fechaValidezFin!.difference(hoy).inDays <= 7;
    final compra = d.totalCompra;
    final margen = compra == null || r.totalMonto <= 0 ? null : (r.totalMonto - compra) / r.totalMonto * 100;
    final formaPago = d.formaPago == null
        ? 'Sin definir'
        : [etiquetaEstado(d.formaPago!), if ((d.diasCredito ?? 0) > 0) '${d.diasCredito} días'].join(' · ');

    return [
      GrillaDatos(
        datos: [
          DatoPrincipal(
            icono: Icons.flag_rounded,
            etiqueta: 'Estado',
            valor: etiquetaEstado(r.estado),
            punto: colorEstado(r.estado).$2,
          ),
          DatoPrincipal(
            icono: Icons.payments_outlined,
            etiqueta: 'Monto',
            valor: r.moneda.formatear(r.totalMonto),
            detalle: d.precioIncluyeIva ? 'IVA incluido' : 'IVA aparte',
          ),
          DatoPrincipal(
            icono: vencido ? Icons.schedule_rounded : Icons.event_outlined,
            etiqueta: 'Validez',
            valor: r.fechaValidezFin == null ? 'Sin fecha' : fFecha(r.fechaValidezFin),
            detalle: vencido ? 'Vencida' : (porVencer ? 'Vence pronto' : null),
            color: vencido ? rojoAlerta : (porVencer ? const Color(0xFFB45309) : null),
          ),
          DatoPrincipal(
            icono: Icons.person_outline_rounded,
            etiqueta: 'Vendedor',
            valor: r.vendedorNombre ?? '—',
          ),
          DatoPrincipal(icono: Icons.account_balance_wallet_outlined, etiqueta: 'Forma de pago', valor: formaPago),
          DatoPrincipal(
            icono: Icons.trending_up_rounded,
            etiqueta: 'Margen estimado',
            valor: margen == null ? 'Sin costo' : '${formatNumeroPy(margen, maxDecimales: 1)}%',
            detalle: margen == null ? 'faltan precios de compra' : 'sobre precio de compra',
            color: margen == null ? Tinta.suave : (margen >= 0 ? verdeOk : rojoAlerta),
          ),
        ],
      ),
      if (d.idPedidoCreado != null) ...[
        const SizedBox(height: 12),
        VidrioClaro(
          onTap: () => context.push('/gerencia/pedido/${d.idPedidoCreado}'),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: verdeOk.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: verdeOk.withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.receipt_long_rounded, color: verdeOk, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pedido generado', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    Text('Este presupuesto ya se convirtió en pedido', style: TextStyle(fontSize: 12, color: Tinta.media)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
            ],
          ),
        ),
      ],
      RotuloBeige('Ítems', trailing: '${d.items.length}'),
      if (d.items.isEmpty)
        const VacioBeige(Icons.list_alt_rounded, 'Sin ítems')
      else
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (final (i, it) in d.items.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                _ItemFila(it: it, moneda: r.moneda, onTap: () => _detalleItem(context, d, it)),
              ],
            ],
          ),
        ),
    ];
  }

  // ─────────────── Hojas ───────────────

  void _historial(BuildContext context, PresupuestoDetalle d) {
    mostrarHojaBeige(
      context,
      titulo: 'Historial',
      subtitulo: '${d.resumen.numero} · ${d.resumen.clienteNombre}',
      hijos: [
        if (d.historia.isEmpty) const VacioBeige(Icons.history_rounded, 'Sin eventos') else HistorialBeige(eventos: d.historia, inicial: 25),
      ],
    );
  }

  void _notas(BuildContext context, PresupuestoDetalle d) {
    final obs = d.observacion?.trim();
    final conObs = d.items.where((i) => (i.observacion ?? '').trim().isNotEmpty || _txt(i.raw['observacion_interna']) != null).toList();
    mostrarHojaBeige(
      context,
      titulo: 'Notas',
      subtitulo: '${d.resumen.numero} · ${d.resumen.clienteNombre}',
      hijos: [
        const RotuloBeige('Observación del presupuesto'),
        if (obs == null || obs.isEmpty)
          const VacioBeige(Icons.sticky_note_2_outlined, 'Sin observación')
        else
          VidrioClaro(child: Text(obs, style: const TextStyle(fontSize: 14, height: 1.4, color: Tinta.fuerte))),
        if (conObs.isNotEmpty) ...[
          RotuloBeige('Observaciones de ítems', trailing: '${conObs.length}'),
          for (final it in conObs) ...[
            VidrioClaro(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(it.descripcion, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                  if ((it.observacion ?? '').trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(it.observacion!.trim(), style: const TextStyle(fontSize: 13, color: Tinta.fuerte)),
                    ),
                  if (_txt(it.raw['observacion_interna']) != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Interna: ${_txt(it.raw['observacion_interna'])}',
                          style: const TextStyle(fontSize: 12.5, color: Tinta.media)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }

  void _datosTecnicos(BuildContext context, PresupuestoDetalle d) {
    final h = d.raw;
    final r = d.resumen;
    mostrarHojaBeige(
      context,
      titulo: 'Datos técnicos',
      subtitulo: r.numero,
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Número', r.numero),
              FilaTecnica('ID interno', '#${r.idPresupuesto}'),
              if (r.codigo != null && r.codigo!.isNotEmpty) FilaTecnica('Referencia', r.codigo!),
              FilaTecnica('Estado', '${etiquetaEstado(r.estado)} (${r.estado})'),
              FilaTecnica('Emisión', fFechaHora(r.fechaEmision)),
              FilaTecnica('Validez', '${fFecha(parseDateOrNull(h['fecha_validez_inicio']))} al ${fFecha(r.fechaValidezFin)}'),
              FilaTecnica('Moneda', [h['moneda_nombre'], h['moneda_codigo']].whereType<Object>().join(' · ')),
              FilaTecnica('Precios', d.precioIncluyeIva ? 'Con IVA incluido' : 'IVA aparte'),
              FilaTecnica('Impuestos', r.moneda.formatear(d.totalImpuestos)),
              if (d.totalDescuento > 0) FilaTecnica('Descuentos', r.moneda.formatear(d.totalDescuento)),
              if (d.totalCompra != null) FilaTecnica('Total a precio de compra', r.moneda.formatear(d.totalCompra!)),
              if (_txt(h['origen_numero_presupuesto']) != null) FilaTecnica('Duplicado de', _txt(h['origen_numero_presupuesto'])!),
              if (h['id_lista_precio'] != null) FilaTecnica('Lista de precio', '#${h['id_lista_precio']}'),
              FilaTecnica('Diccionarios cargados', h['diccionarios_cargados'] == true ? 'Sí' : 'No'),
              if (h['edicion_solicitada'] == 1 || h['edicion_solicitada'] == true)
                FilaTecnica('Edición solicitada', fFechaHora(parseDateOrNull(h['edicion_solicitada_en']))),
              FilaTecnica('Creado', fFechaHora(parseDateOrNull(h['creado_en']))),
              FilaTecnica('Última modificación', fFechaHora(parseDateOrNull(h['actualizado_en']))),
            ],
          ),
        ),
      ],
    );
  }

  void _detalleItem(BuildContext context, PresupuestoDetalle d, PresupuestoItem it) {
    final r = it.raw;
    final moneda = d.resumen.moneda;
    final cliProducto = _txt(it.productoCliente);
    final costo = it.precioCompra;
    final margen = costo != null && costo > 0 && it.precioUnitario > 0 ? (it.precioUnitario - costo) / it.precioUnitario * 100 : null;
    final descuento = parseDouble(r['total_descuento']);
    final obs = [_txt(it.observacion), _txt(r['observacion_interna'])].whereType<String>().join(' · ');

    mostrarHojaBeige(
      context,
      titulo: it.descripcion,
      subtitulo: [?it.codigo, ?_txt(r['producto_marca_nombre'])].join(' · '),
      hijos: [
        const RotuloBeige('Pedido del cliente'),
        VidrioClaro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cliProducto != null && cliProducto != '-' ? cliProducto : it.descripcion,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Tinta.fuerte, height: 1.2)),
              if (cliProducto != null && cliProducto != '-' && cliProducto != it.descripcion)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Nuestro producto: ${it.descripcion}', style: const TextStyle(fontSize: 12, color: Tinta.media)),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _MiniDato('Marca', _txt(r['marca_cliente']) ?? '—'),
                  const SizedBox(width: 8),
                  _MiniDato('U. de medida', _limpio(r['unidad_cliente']) ?? it.unidad ?? '—'),
                ],
              ),
              if (obs.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDF3E1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF3DDB3)),
                  ),
                  child: Text(obs, style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFF78350F))),
                ),
              ],
            ],
          ),
        ),
        const RotuloBeige('Precio y costo'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Cantidad', '${formatNumeroPy(it.cantidad)} ${it.unidad ?? ''}'.trim()),
              FilaTecnica('Precio unitario', moneda.formatear(it.precioUnitario)),
              if (descuento > 0) FilaTecnica('Descuento', moneda.formatear(descuento)),
              if (_txt(r['impuesto_nombre']) != null) FilaTecnica('IVA', _txt(r['impuesto_nombre'])!),
              FilaTecnica('Total', moneda.formatear(it.totalMonto)),
              const Divider(height: 14, color: Tinta.borde),
              FilaTecnica('Precio de compra', costo == null || costo <= 0 ? 'Sin cargar' : moneda.formatear(costo)),
              if (_txt(r['observacion_compra']) != null) FilaTecnica('Obs. de compra', _txt(r['observacion_compra'])!),
              FilaTecnica('Margen', margen == null ? '—' : '${formatNumeroPy(margen, maxDecimales: 1)}%'),
            ],
          ),
        ),
      ],
    );
  }
}

String? _txt(dynamic v) {
  final t = v?.toString().trim();
  return t == null || t.isEmpty ? null : t;
}

/// Igual que [_txt] pero trata "-" como vacío (el presupuesto usa "-" cuando
/// el cliente no especificó).
String? _limpio(dynamic v) {
  final t = _txt(v);
  return t == '-' ? null : t;
}

class _ItemFila extends StatelessWidget {
  const _ItemFila({required this.it, required this.moneda, required this.onTap});

  final PresupuestoItem it;
  final MonedaFmt moneda;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final costo = it.precioCompra;
    final margen = costo != null && costo > 0 && it.precioUnitario > 0 ? (it.precioUnitario - costo) / it.precioUnitario * 100 : null;
    final cli = _limpio(it.productoCliente);
    final colorMargen = margen == null ? Tinta.suave : (margen < 0 ? rojoAlerta : (margen < 10 ? const Color(0xFFB45309) : verdeOk));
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
                  Text(it.descripcion, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  if (cli != null && cli != it.descripcion)
                    Text('Cliente: $cli', style: const TextStyle(fontSize: 11, color: Tinta.suave)),
                  Text('${formatNumeroPy(it.cantidad)} ${it.unidad ?? ''} × ${moneda.formatear(it.precioUnitario)}',
                      style: const TextStyle(fontSize: 12, color: Tinta.media)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(moneda.formatear(it.totalMonto),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                if (margen != null) ...[
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: colorMargen.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
                    child: Text('${margen > 0 ? '+' : ''}${formatNumeroPy(margen, maxDecimales: 1)}%',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: colorMargen)),
                  ),
                ],
              ],
            ),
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

class _MiniDato extends StatelessWidget {
  const _MiniDato(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Tinta.fondoB.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Tinta.borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etiqueta.toUpperCase(),
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Tinta.suave)),
            const SizedBox(height: 2),
            Text(valor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: valor == '—' ? Tinta.suave : Tinta.fuerte)),
          ],
        ),
      ),
    );
  }
}
