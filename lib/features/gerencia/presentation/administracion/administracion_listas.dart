import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/descarga/guardar_archivo.dart';
import '../../../../core/utils/parsing.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_administracion_models.dart';
import '../../domain/gerencia_models.dart' show MonedaFmt;
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/lista_paginada_beige.dart';
import '../widgets/pedido_comun.dart';

const _ambar = Color(0xFFB45309);

Widget _dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 15, color: color),
        const SizedBox(width: 5),
        Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
      ],
    );

Widget _chip(String texto, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(999)),
      child: Text(texto, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );

Widget _cargandoHoja() => const Padding(
      padding: EdgeInsets.all(28),
      child: Center(child: CupertinoActivityIndicator(radius: 11, color: Tinta.media)),
    );

Widget _accesoHoja(BuildContext context, IconData icono, String texto, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icono, color: Tinta.fuerte),
            const SizedBox(width: 10),
            Expanded(child: Text(texto, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte))),
            const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
          ],
        ),
      ),
    );

// ═════════════════════════ F. COMPRAS ═════════════════════════

/// Gerencia · F. Compras (`/gerencia/administracion/compras`): facturas,
/// notas de crédito y gastos de compra. Filtros Tipo · Estado (incluye
/// "Pendiente de pago") · Fecha.
class AdmComprasScreen extends ConsumerStatefulWidget {
  const AdmComprasScreen({super.key});

  @override
  ConsumerState<AdmComprasScreen> createState() => _AdmComprasScreenState();
}

class _AdmComprasScreenState extends ConsumerState<AdmComprasScreen> {
  String? _tipo;
  String? _estado;
  DateTimeRange? _rango;

  @override
  Widget build(BuildContext context) {
    return ListaPaginadaBeige<DocCompra>(
      rotulo: 'Gerencia · Administración',
      titulo: 'F. Compras',
      hint: 'Proveedor o número',
      claveFiltros: (_tipo, _estado, _rango),
      cargar: (q, offset) async => (await ref
              .read(gerenciaApiProvider)
              .admCompras(q: q, tipo: _tipo, estado: _estado, desde: _rango?.start, hasta: _rango?.end, offset: offset))
          .items,
      vacio: (Icons.receipt_long_outlined, 'No hay documentos de compra con ese filtro'),
      filtros: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PastillaOpcion(
            icono: Icons.description_outlined,
            etiqueta: 'Tipo',
            opciones: const [('FACTURA', 'Facturas'), ('NC', 'Notas de crédito'), ('GASTO', 'Gastos')],
            valor: _tipo,
            onCambio: (v) => setState(() => _tipo = v),
          ),
          PastillaOpcion(
            icono: Icons.flag_rounded,
            etiqueta: 'Estado',
            opciones: const [
              ('PENDIENTE_PAGO', 'Pendiente de pago'),
              ('BORRADOR', 'Borrador'),
              ('CONFIRMADA', 'Confirmado'),
              ('ANULADA', 'Anulado'),
            ],
            valor: _estado,
            todas: 'Todos menos anulados',
            onCambio: (v) => setState(() => _estado = v),
          ),
          PastillaFechas(rango: _rango, titulo: 'Documentos entre', onCambio: (r) => setState(() => _rango = r)),
        ],
      ),
      item: (context, d) => _DocCompraCard(d: d),
    );
  }
}

class _DocCompraCard extends StatelessWidget {
  const _DocCompraCard({required this.d});

  final DocCompra d;

  @override
  Widget build(BuildContext context) {
    final apagado = d.estado.startsWith('ANULAD');
    final hoy = DateTime.now();
    final vencida = d.pendientePago && d.vencimiento != null && d.vencimiento!.isBefore(DateTime(hoy.year, hoy.month, hoy.day));
    final (colorTipo, iconoTipo) = switch (d.tipo) {
      'NC' => (const Color(0xFF7C3AED), Icons.assignment_return_outlined),
      'GASTO' => (const Color(0xFF0369A1), Icons.shopping_bag_outlined),
      _ => (const Color(0xFFC2410C), Icons.receipt_long_outlined),
    };
    return Opacity(
      opacity: apagado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => mostrarDocCompra(context, d),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: colorTipo.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                  child: Icon(iconoTipo, size: 20, color: colorTipo),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.proveedor ?? 'Sin proveedor',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      Text(
                        [d.tipoLabel, ?d.numero, if (d.fecha != null) fechaPastilla(d.fecha!)].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EstadoChip(d.estado, compacto: true),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Tinta.borde),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (d.tipo == 'FACTURA' && d.estado == 'CONFIRMADA')
                        d.estadoPago == 'PAGADA'
                            ? _dato(Icons.check_circle_outline_rounded, 'Pagada', color: verdeOk, peso: FontWeight.w800)
                            : vencida
                                ? _dato(Icons.schedule_rounded, 'Vencida ${fechaPastilla(d.vencimiento!)}', color: rojoAlerta, peso: FontWeight.w800)
                                : _dato(Icons.hourglass_bottom_rounded,
                                    d.vencimiento == null ? 'Por pagar' : 'Vence ${fechaPastilla(d.vencimiento!)}',
                                    color: _ambar, peso: FontWeight.w800),
                      if (d.tieneArchivo) _dato(Icons.attach_file_rounded, 'Archivo'),
                      if (d.cuenta != null) _dato(Icons.account_tree_outlined, d.cuenta!),
                    ],
                  ),
                ),
                Text(
                  '${d.tipo == 'NC' ? '−' : ''}${d.moneda.formatear(d.total)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: apagado ? Tinta.suave : Tinta.fuerte,
                    decoration: apagado ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> mostrarDocCompra(BuildContext context, DocCompra d) {
  final saldo = d.pagado == null ? null : (d.total - d.pagado!).clamp(0, double.infinity).toDouble();
  return mostrarHojaBeige(
    context,
    titulo: d.proveedor ?? d.tipoLabel,
    subtitulo: [d.tipoLabel, ?d.numero].join(' · '),
    hijos: [
      GrillaDatos(
        datos: [
          DatoPrincipal(icono: Icons.flag_outlined, etiqueta: 'Estado', valor: etiquetaEstado(d.estado), punto: colorEstado(d.estado).$2),
          DatoPrincipal(icono: Icons.payments_outlined, etiqueta: 'Total', valor: d.moneda.formatear(d.total)),
          DatoPrincipal(
            icono: Icons.event_outlined,
            etiqueta: 'Fecha',
            valor: fFecha(d.fecha),
            detalle: d.vencimiento == null ? null : 'vence ${fFecha(d.vencimiento)}',
          ),
          if (d.tipo == 'FACTURA')
            DatoPrincipal(
              icono: Icons.account_balance_wallet_outlined,
              etiqueta: 'Pago',
              valor: d.estadoPago == 'PAGADA' ? 'Pagada' : (saldo == null ? '—' : 'Saldo ${d.moneda.formatear(saldo)}'),
              color: d.estadoPago == 'PAGADA' ? verdeOk : _ambar,
            )
          else
            DatoPrincipal(icono: Icons.person_outline_rounded, etiqueta: 'Cargado por', valor: d.usuario ?? '—'),
        ],
      ),
      const RotuloBeige('Datos'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            FilaTecnica('Número', d.numero ?? '—'),
            FilaTecnica('Timbrado', d.timbrado ?? '—'),
            if (d.condicion != null) FilaTecnica('Condición', etiquetaEstado(d.condicion!)),
            if (d.cuenta != null) FilaTecnica('Cuenta', d.cuenta!),
            if (d.tipo == 'FACTURA') FilaTecnica('Cargado por', d.usuario ?? '—'),
          ],
        ),
      ),
      if (d.tieneArchivo) _ArchivoCompra(d: d),
      _DocCompraDetalle(d: d),
    ],
  );
}

class _ArchivoCompra extends ConsumerStatefulWidget {
  const _ArchivoCompra({required this.d});

  final DocCompra d;

  @override
  ConsumerState<_ArchivoCompra> createState() => _ArchivoCompraState();
}

class _ArchivoCompraState extends ConsumerState<_ArchivoCompra> {
  bool _bajando = false;

  Future<void> _abrir() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _bajando = true);
    try {
      final (bytes, mime) = await ref.read(gerenciaApiProvider).admCompraArchivo(widget.d.tipo, widget.d.id);
      final ext = switch (mime) {
        'application/pdf' => 'pdf',
        'image/png' => 'png',
        'image/webp' => 'webp',
        _ => 'jpg',
      };
      final msg = await guardarYAbrirArchivo(
        bytes,
        nombre: '${widget.d.tipo.toLowerCase()}_${widget.d.id}.$ext',
        mime: mime,
        subcarpeta: 'documentos_compra',
      );
      messenger?.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _bajando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        onTap: _bajando ? null : _abrir,
        child: Row(
          children: [
            const Icon(Icons.attach_file_rounded, color: azulAvance),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Ver documento escaneado', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
            ),
            _bajando
                ? const CupertinoActivityIndicator(radius: 9, color: Tinta.media)
                : const Icon(Icons.download_rounded, color: azulAvance),
          ],
        ),
      ),
    );
  }
}

class _DocCompraDetalle extends ConsumerWidget {
  const _DocCompraDetalle({required this.d});

  final DocCompra d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAdmCompraProvider((d.tipo, d.id)));
    return async.when(
      loading: _cargandoHoja,
      error: (e, _) => Padding(padding: const EdgeInsets.only(top: 12), child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
      data: (det) {
        final idOc = det.items.map((i) => (i['id_oc'] as num?)?.toInt()).whereType<int>().toSet();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (det.items.isNotEmpty) ...[
              RotuloBeige('Líneas', trailing: '${det.items.length}'),
              VidrioClaro(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: Column(
                  children: [
                    for (final (i, it) in det.items.indexed) ...[
                      if (i > 0) const Divider(height: 1, color: Tinta.borde),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${it['descripcion'] ?? 'Ítem'}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                                  Text(
                                    [
                                      '${formatNumeroPy(parseDouble(it['cantidad']))} × ${d.moneda.formatear(parseDouble(it['precio_unitario']))}',
                                      if (it['oc_codigo'] != null) '${it['oc_codigo']}',
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                                  ),
                                ],
                              ),
                            ),
                            Text(d.moneda.formatear(parseDouble(it['total_linea'])),
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            RotuloBeige('Órdenes de pago', trailing: det.ordenesPago.isEmpty ? null : '${det.ordenesPago.length}'),
            if (det.ordenesPago.isEmpty)
              const VacioBeige(Icons.payments_outlined, 'Todavía no está en ninguna orden de pago')
            else
              VidrioClaro(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    for (final op in det.ordenesPago)
                      FilaTecnica(
                        '${op['codigo'] ?? 'OP #${op['id_orden_pago']}'}',
                        '${d.moneda.formatear(parseDouble(op['monto_aplicado']))} · ${etiquetaEstado('${op['estado']}')}',
                      ),
                  ],
                ),
              ),
            for (final id in idOc)
              _accesoHoja(context, Icons.receipt_long_rounded, 'Ver orden de compra', () {
                Navigator.of(context).pop();
                context.push('/gerencia/orden-compra/$id');
              }),
          ],
        );
      },
    );
  }
}

// ═════════════════════════ FACTURACIÓN ═════════════════════════

const _coloresCobro = {
  'COBRADA': verdeOk,
  'PENDIENTE': _ambar,
  'VENCIDA': rojoAlerta,
  'ANULADA': Tinta.suave,
};

/// Gerencia · Facturación (`/gerencia/administracion/facturacion`): facturas y
/// notas de crédito emitidas, con su estado de cobro. Filtros Cobro · Tipo ·
/// Fecha.
class AdmFacturacionScreen extends ConsumerStatefulWidget {
  const AdmFacturacionScreen({super.key});

  @override
  ConsumerState<AdmFacturacionScreen> createState() => _AdmFacturacionScreenState();
}

class _AdmFacturacionScreenState extends ConsumerState<AdmFacturacionScreen> {
  String? _cobro;
  String? _tipo;
  DateTimeRange? _rango;

  @override
  Widget build(BuildContext context) {
    return ListaPaginadaBeige<DocVentaGerencia>(
      rotulo: 'Gerencia · Administración',
      titulo: 'Facturación',
      hint: 'Número, cliente o RUC',
      claveFiltros: (_cobro, _tipo, _rango),
      cargar: (q, offset) => ref
          .read(gerenciaApiProvider)
          .admFacturacion(q: q, cobro: _cobro, tipo: _tipo, desde: _rango?.start, hasta: _rango?.end, offset: offset),
      vacio: (Icons.request_page_outlined, 'No hay documentos emitidos con ese filtro'),
      filtros: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PastillaOpcion(
            icono: Icons.savings_outlined,
            etiqueta: 'Cobro',
            opciones: const [('PENDIENTE', 'Sin cobrar'), ('VENCIDA', 'Vencidas'), ('COBRADA', 'Cobradas')],
            valor: _cobro,
            onCambio: (v) => setState(() => _cobro = v),
          ),
          PastillaOpcion(
            icono: Icons.description_outlined,
            etiqueta: 'Tipo',
            opciones: const [('FACTURA', 'Facturas'), ('NOTA_CREDITO', 'Notas de crédito')],
            valor: _tipo,
            onCambio: (v) => setState(() => _tipo = v),
          ),
          PastillaFechas(rango: _rango, titulo: 'Emitidas entre', onCambio: (r) => setState(() => _rango = r)),
        ],
      ),
      item: (context, d) => _DocVentaCard(d: d),
    );
  }
}

class _DocVentaCard extends StatelessWidget {
  const _DocVentaCard({required this.d});

  final DocVentaGerencia d;

  @override
  Widget build(BuildContext context) {
    final apagado = d.estado == 'ANULADO';
    final colorCobro = _coloresCobro[d.estadoCobro] ?? Tinta.media;
    final etiquetaCobro = switch (d.estadoCobro) {
      'COBRADA' => 'Cobrada',
      'PENDIENTE' => d.vencimiento == null ? 'Sin cobrar' : 'Vence ${fechaPastilla(d.vencimiento!)}',
      'VENCIDA' => 'Vencida ${fechaPastilla(d.vencimiento!)}',
      'ANULADA' => 'Anulada',
      _ => null,
    };
    return Opacity(
      opacity: apagado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => mostrarDocVenta(context, d),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarCliente(nombre: d.cliente ?? '—'),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.cliente ?? 'Sin cliente',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      Text(
                        [if (d.tipo != 'FACTURA') d.tipoLabel, ?d.numero, if (d.fecha != null) fechaPastilla(d.fecha!)].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                if (etiquetaCobro != null) ...[const SizedBox(width: 8), _chip(etiquetaCobro, colorCobro)],
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Tinta.borde),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (d.condicion != null) _dato(Icons.handshake_outlined, etiquetaEstado(d.condicion!)),
                      if (d.aplicado > 0 && d.estadoCobro != 'COBRADA')
                        _dato(Icons.savings_outlined, 'Cobrado ${d.moneda.formatear(d.aplicado)}', color: verdeOk),
                    ],
                  ),
                ),
                Text(
                  '${d.tipo == 'NOTA_CREDITO' ? '−' : ''}${d.moneda.formatear(d.total)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: apagado ? Tinta.suave : Tinta.fuerte,
                    decoration: apagado ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> mostrarDocVenta(BuildContext context, DocVentaGerencia d) {
  final saldo = (d.total - d.aplicado).clamp(0, double.infinity).toDouble();
  return mostrarHojaBeige(
    context,
    titulo: d.cliente ?? d.tipoLabel,
    subtitulo: [d.tipoLabel, ?d.numero].join(' · '),
    hijos: [
      GrillaDatos(
        datos: [
          DatoPrincipal(
            icono: Icons.savings_outlined,
            etiqueta: 'Cobro',
            valor: switch (d.estadoCobro) {
              'COBRADA' => 'Cobrada',
              'VENCIDA' => 'Vencida',
              'PENDIENTE' => 'Sin cobrar',
              'ANULADA' => 'Anulada',
              _ => etiquetaEstado(d.estado),
            },
            color: _coloresCobro[d.estadoCobro],
            detalle: d.estadoCobro == 'PENDIENTE' || d.estadoCobro == 'VENCIDA' ? 'saldo ${d.moneda.formatear(saldo)}' : null,
          ),
          DatoPrincipal(icono: Icons.payments_outlined, etiqueta: 'Total', valor: d.moneda.formatear(d.total)),
          DatoPrincipal(icono: Icons.event_outlined, etiqueta: 'Emisión', valor: fFecha(d.fecha), detalle: d.usuario),
          DatoPrincipal(
            icono: Icons.event_busy_outlined,
            etiqueta: 'Vencimiento',
            valor: d.vencimiento == null ? (d.condicion == 'CONTADO' ? 'Contado' : '—') : fFecha(d.vencimiento),
            color: d.estadoCobro == 'VENCIDA' ? rojoAlerta : null,
          ),
        ],
      ),
      const RotuloBeige('Cliente'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            FilaTecnica('Razón social', d.cliente ?? '—'),
            FilaTecnica('RUC / CI', d.ruc ?? '—'),
            FilaTecnica('Condición', d.condicion == null ? '—' : etiquetaEstado(d.condicion!)),
          ],
        ),
      ),
      if (d.cobradoEn != null) ...[
        const RotuloBeige('Cobro'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Cobrada', fFechaHora(d.cobradoEn)),
              FilaTecnica('Marcó', d.usuarioCobro ?? '—'),
              FilaTecnica('Con recibo', d.idRecibo == null ? 'No (marca manual)' : 'Recibo #${d.idRecibo}'),
              if (d.observacionCobro != null) FilaTecnica('Observación', d.observacionCobro!),
            ],
          ),
        ),
      ],
      if (d.motivoAnulacion != null) ...[
        const RotuloBeige('Motivo de anulación'),
        VidrioClaro(child: Text(d.motivoAnulacion!, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
      ],
      _DocVentaDetalle(d: d),
    ],
  );
}

class _DocVentaDetalle extends ConsumerWidget {
  const _DocVentaDetalle({required this.d});

  final DocVentaGerencia d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAdmFacturaProvider(d.id));
    return async.when(
      loading: _cargandoHoja,
      error: (e, _) => Padding(padding: const EdgeInsets.only(top: 12), child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
      data: (det) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (det.items.isNotEmpty) ...[
            RotuloBeige('Líneas', trailing: '${det.items.length}'),
            VidrioClaro(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(
                children: [
                  for (final (i, it) in det.items.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: Tinta.borde),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${it['descripcion'] ?? 'Ítem'}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                                Text(
                                  '${formatNumeroPy(parseDouble(it['cantidad']))} ${it['unidad_nombre'] ?? ''} × '
                                  '${d.moneda.formatear(parseDouble(it['precio_unitario']))} · IVA ${formatNumeroPy(parseDouble(it['tasa_iva']))}%',
                                  style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                                ),
                              ],
                            ),
                          ),
                          Text(d.moneda.formatear(parseDouble(it['total_linea'])),
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (det.recibos.isNotEmpty) ...[
            const RotuloBeige('Recibos'),
            VidrioClaro(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final r in det.recibos)
                    FilaTecnica(
                      'Recibo ${r['numero'] ?? '#${r['id_recibo']}'}',
                      '${d.moneda.formatear(parseDouble(r['monto_aplicado']))}'
                          '${parseDouble(r['retencion_total']) > 0 ? ' · ret. ${d.moneda.formatear(parseDouble(r['retencion_total']))}' : ''}',
                    ),
                ],
              ),
            ),
          ],
          for (final s in det.subpedidos)
            _accesoHoja(context, Icons.receipt_long_rounded, 'Ver pedido ${s['pedido_codigo'] ?? ''}', () {
              Navigator.of(context).pop();
              context.push('/gerencia/pedido/${s['id_pedido']}');
            }),
        ],
      ),
    );
  }
}

// ═════════════════════════ PAGOS ═════════════════════════

/// Gerencia · Pagos (`/gerencia/administracion/pagos`): órdenes de pago,
/// por defecto las pendientes (todo lo no pagado ni anulado). Filtros Estado
/// (Pendientes / Pagadas / estado exacto / Todas) · Fecha.
class AdmPagosScreen extends ConsumerStatefulWidget {
  const AdmPagosScreen({super.key});

  @override
  ConsumerState<AdmPagosScreen> createState() => _AdmPagosScreenState();
}

class _AdmPagosScreenState extends ConsumerState<AdmPagosScreen> {
  String _estado = 'PENDIENTES';
  DateTimeRange? _rango;

  @override
  Widget build(BuildContext context) {
    return ListaPaginadaBeige<OrdenPagoGerencia>(
      rotulo: 'Gerencia · Administración',
      titulo: 'Pagos',
      hint: 'Código de OP o proveedor',
      claveFiltros: (_estado, _rango),
      cargar: (q, offset) async => (await ref
              .read(gerenciaApiProvider)
              .admPagos(q: q, estado: _estado, desde: _rango?.start, hasta: _rango?.end, offset: offset))
          .items,
      vacio: (Icons.payments_outlined, 'No hay órdenes de pago con ese filtro'),
      filtros: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PastillaOpcion(
            icono: Icons.flag_rounded,
            etiqueta: 'Estado',
            opciones: const [
              ('PENDIENTES', 'Pendientes'),
              ('PAGADAS', 'Pagadas'),
              ('PENDIENTE_FIRMA', 'Pendiente de firma'),
              ('APROBADA', 'Aprobada (lista para pagar)'),
              ('CONFIRMADA', 'Confirmada'),
              ('BORRADOR', 'Borrador'),
              ('ANULADA', 'Anulada'),
            ],
            valor: _estado == 'TODAS' ? null : _estado,
            todas: 'Todas',
            onCambio: (v) => setState(() => _estado = v ?? 'TODAS'),
          ),
          PastillaFechas(rango: _rango, titulo: 'Pagos entre', onCambio: (r) => setState(() => _rango = r)),
        ],
      ),
      item: (context, op) => _PagoCard(op: op),
    );
  }
}

class _PagoCard extends StatelessWidget {
  const _PagoCard({required this.op});

  final OrdenPagoGerencia op;

  @override
  Widget build(BuildContext context) {
    final apagado = op.estado == 'ANULADA';
    return Opacity(
      opacity: apagado ? 0.6 : 1,
      child: VidrioClaro(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
        onTap: () => mostrarPago(context, op),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarCliente(nombre: op.proveedor ?? op.titulo),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(op.proveedor ?? 'Sin proveedor',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                      Text(
                        [
                          op.titulo,
                          if (op.tipo == 'ANTICIPO') 'Anticipo',
                          if ((op.fechaPago ?? op.fechaEmision) != null) fechaPastilla(op.fechaPago ?? op.fechaEmision!),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Tinta.media),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EstadoChip(op.estado, compacto: true),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Tinta.borde),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (op.facturas > 0) _dato(Icons.receipt_long_outlined, '${op.facturas} factura${op.facturas == 1 ? '' : 's'}'),
                      if (op.gastos > 0) _dato(Icons.shopping_bag_outlined, '${op.gastos} gasto${op.gastos == 1 ? '' : 's'}'),
                      if (op.pagada && op.metodo != null) _dato(Icons.account_balance_outlined, etiquetaEstado(op.metodo!), color: verdeOk),
                    ],
                  ),
                ),
                Text(
                  op.moneda.formatear(op.monto),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: apagado ? Tinta.suave : Tinta.fuerte,
                    decoration: apagado ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> mostrarPago(BuildContext context, OrdenPagoGerencia op) {
  return mostrarHojaBeige(
    context,
    titulo: op.proveedor ?? op.titulo,
    subtitulo: [op.titulo, if (op.tipo == 'ANTICIPO') 'Anticipo'].join(' · '),
    hijos: [
      GrillaDatos(
        datos: [
          DatoPrincipal(icono: Icons.flag_outlined, etiqueta: 'Estado', valor: etiquetaEstado(op.estado), punto: colorEstado(op.estado).$2),
          DatoPrincipal(icono: Icons.payments_outlined, etiqueta: 'Monto', valor: op.moneda.formatear(op.monto)),
          DatoPrincipal(
            icono: op.pagada ? Icons.check_circle_outline_rounded : Icons.event_outlined,
            etiqueta: op.pagada ? 'Pagada' : 'Emisión',
            valor: fFecha(op.fechaPago ?? op.fechaEmision),
            color: op.pagada ? verdeOk : null,
          ),
          DatoPrincipal(
            icono: Icons.verified_user_outlined,
            etiqueta: 'Aprobó',
            valor: op.aprobador ?? '—',
            detalle: op.usuario == null ? null : 'creó ${op.usuario}',
          ),
        ],
      ),
      if (op.pagada) ...[
        const RotuloBeige('Comprobante de pago'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Método', op.metodo == null ? '—' : etiquetaEstado(op.metodo!)),
              FilaTecnica('Comprobante', op.comprobante ?? '—'),
              if (op.transferencia != null) FilaTecnica('Transferencia', op.transferencia!),
              if (op.reciboProveedor != null) FilaTecnica('Recibo del proveedor', op.reciboProveedor!),
              if (op.referencia != null) FilaTecnica('Referencia', op.referencia!),
            ],
          ),
        ),
      ],
      if (op.observacion != null) ...[
        const RotuloBeige('Observación'),
        VidrioClaro(child: Text(op.observacion!, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
      ],
      _PagoDetalle(op: op),
      if (op.idOc != null)
        _accesoHoja(context, Icons.receipt_long_rounded, 'Ver orden de compra ${op.ocCodigo ?? ''}', () {
          Navigator.of(context).pop();
          context.push('/gerencia/orden-compra/${op.idOc}');
        }),
    ],
  );
}

class _PagoDetalle extends ConsumerWidget {
  const _PagoDetalle({required this.op});

  final OrdenPagoGerencia op;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAdmPagoProvider(op.id));
    return async.when(
      loading: _cargandoHoja,
      error: (e, _) => Padding(padding: const EdgeInsets.only(top: 12), child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
      data: (det) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (det.documentos.isNotEmpty) ...[
            RotuloBeige('Qué paga', trailing: '${det.documentos.length}'),
            VidrioClaro(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final doc in det.documentos)
                    FilaTecnica(
                      '${switch ('${doc['tipo']}') {
                        'NC' => 'NC',
                        'GASTO' => 'Gasto',
                        _ => 'Factura',
                      }} ${doc['numero'] ?? ''}',
                      op.moneda.formatear(parseDouble(doc['monto_aplicado'])),
                    ),
                ],
              ),
            ),
          ],
          if (det.historial.isNotEmpty) ...[
            const RotuloBeige('Recorrido'),
            VidrioClaro(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (final (i, h) in det.historial.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: Tinta.borde),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(etiquetaEstado('${h['evento']}'),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                                Text(
                                  [if (h['usuario'] != null) '${h['usuario']}', fFechaHora(parseDateOrNull(h['creado_en']))].join(' · '),
                                  style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ═════════════════════════ COBROS ═════════════════════════

/// Gerencia · Cobros (`/gerencia/administracion/cobros`): cobros recibidos
/// (recibos y facturas marcadas cobradas a mano), por defecto los últimos 90
/// días; total del período arriba.
class AdmCobrosScreen extends ConsumerStatefulWidget {
  const AdmCobrosScreen({super.key});

  @override
  ConsumerState<AdmCobrosScreen> createState() => _AdmCobrosScreenState();
}

class _AdmCobrosScreenState extends ConsumerState<AdmCobrosScreen> {
  DateTimeRange? _rango;
  CobrosPagina? _ultima;

  @override
  Widget build(BuildContext context) {
    final u = _ultima;
    return ListaPaginadaBeige<CobroGerencia>(
      rotulo: 'Gerencia · Administración',
      titulo: 'Cobros',
      hint: 'Cliente, recibo o factura',
      claveFiltros: _rango,
      pagina: 100000, // el backend devuelve el período completo
      agrupado: true,
      encabezado: u == null
          ? null
          : GrillaDatos(
              datos: [
                DatoPrincipal(
                  icono: Icons.savings_outlined,
                  etiqueta: 'Cobrado',
                  valor: MonedaFmt.gs.formatear(u.totalGs),
                  color: u.totalGs > 0 ? verdeOk : Tinta.suave,
                  detalle: 'en guaraníes',
                ),
                DatoPrincipal(
                  icono: Icons.receipt_outlined,
                  etiqueta: 'Cobros',
                  valor: '${u.items.length}',
                  detalle: _rango == null ? 'últimos 90 días' : '${fechaPastilla(_rango!.start)} - ${fechaPastilla(_rango!.end)}',
                ),
              ],
            ),
      cargar: (q, offset) async {
        if (offset > 0) return const [];
        final p = await ref.read(gerenciaApiProvider).admCobros(q: q, desde: _rango?.start, hasta: _rango?.end);
        if (mounted) setState(() => _ultima = p);
        return p.items;
      },
      vacio: (Icons.savings_outlined, 'Sin cobros en el período'),
      filtros: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [PastillaFechas(rango: _rango, titulo: 'Cobros entre', onCambio: (r) => setState(() => _rango = r))],
      ),
      item: (context, c) => _CobroFila(c: c),
    );
  }
}

class _CobroFila extends StatelessWidget {
  const _CobroFila({required this.c});

  final CobroGerencia c;

  @override
  Widget build(BuildContext context) {
    final recibo = c.tipo == 'RECIBO';
    return InkWell(
      onTap: () => mostrarCobro(context, c),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: verdeOk.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: Icon(recibo ? Icons.receipt_outlined : Icons.check_circle_outline_rounded, size: 18, color: verdeOk),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.cliente ?? 'Sin cliente',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                  Text(
                    [
                      recibo ? 'Recibo ${c.numero ?? '#${c.id}'}' : 'Cobro directo',
                      if (c.fecha != null) fechaPastilla(c.fecha!),
                      if (c.formaPago != null) etiquetaEstado(c.formaPago!),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('+${c.moneda.formatear(c.monto)}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: verdeOk)),
            const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave)),
          ],
        ),
      ),
    );
  }
}

Future<void> mostrarCobro(BuildContext context, CobroGerencia c) {
  final recibo = c.tipo == 'RECIBO';
  return mostrarHojaBeige(
    context,
    titulo: c.cliente ?? 'Cobro',
    subtitulo: recibo ? 'Recibo ${c.numero ?? '#${c.id}'}' : 'Cobro directo (factura marcada cobrada)',
    hijos: [
      GrillaDatos(
        datos: [
          DatoPrincipal(icono: Icons.savings_outlined, etiqueta: 'Monto', valor: c.moneda.formatear(c.monto), color: verdeOk),
          DatoPrincipal(icono: Icons.event_outlined, etiqueta: 'Fecha', valor: fFecha(c.fecha)),
          DatoPrincipal(
            icono: Icons.account_balance_wallet_outlined,
            etiqueta: 'Forma de pago',
            valor: c.formaPago == null ? '—' : etiquetaEstado(c.formaPago!),
          ),
          DatoPrincipal(
            icono: Icons.content_cut_rounded,
            etiqueta: 'Retenido',
            valor: c.retenido > 0 ? c.moneda.formatear(c.retenido) : 'Sin retención',
            color: c.retenido > 0 ? null : Tinta.suave,
          ),
        ],
      ),
      const RotuloBeige('Detalle'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            FilaTecnica('Documentos', c.documentos ?? '—'),
            if (c.banco != null) FilaTecnica('Banco', c.banco!),
            if (c.referencia != null) FilaTecnica('Referencia', c.referencia!),
            FilaTecnica(recibo ? 'Cargó' : 'Marcó', c.usuario ?? '—'),
          ],
        ),
      ),
      if (c.observacion != null) ...[
        const RotuloBeige('Observación'),
        VidrioClaro(child: Text(c.observacion!, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
      ],
    ],
  );
}
