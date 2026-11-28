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
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

const _ambar = Color(0xFFB45309);

/// Gerencia · Proveedor (`/gerencia/proveedor/:id`):
///   1. Datos centrales: identidad, contacto y cifras de compra.
///   2. Opciones: Lista de productos · Lista de OC (Gerencia · Órdenes de
///      compra filtrada por el proveedor) · Condiciones comerciales (hoja).
///   3. OC abiertas pendientes de recepción, con su avance.
class GerenciaProveedorScreen extends ConsumerWidget {
  const GerenciaProveedorScreen({super.key, required this.idProveedor});

  final int idProveedor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaProveedorProvider(idProveedor));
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
                rotulo: 'Gerencia · Proveedor',
                titulo: d?.proveedor.razonSocial ?? 'Proveedor',
                tituloLineas: 2,
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaProveedorProvider(idProveedor).future)),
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
                                  onPressed: () => ref.invalidate(gerenciaProveedorProvider(idProveedor)),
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

  List<Widget> _contenido(BuildContext context, ProveedorDetalle d) {
    final p = d.proveedor;
    final c = d.condiciones;
    final dias = (d.raw['dias_credito'] as num?)?.toInt() ?? 0;
    final pago = d.texto('tipo_pago_compra');
    final cuentas = d.cuentasBancarias.length;
    final masComprado = d.productos.isEmpty ? null : d.productos.first.nombre;

    return [
      // ── 1. Datos centrales ──
      _DatosCentrales(d: d),
      const SizedBox(height: 12),
      GrillaDatos(
        datos: [
          DatoPrincipal(icono: Icons.receipt_long_outlined, etiqueta: 'Órdenes de compra', valor: '${p.cantidadOc}'),
          DatoPrincipal(
            icono: Icons.event_outlined,
            etiqueta: 'Última compra',
            valor: p.ultimaOc == null ? 'Sin compras' : fFecha(p.ultimaOc),
            color: p.ultimaOc == null ? Tinta.suave : null,
          ),
          DatoPrincipal(
            icono: Icons.lock_open_rounded,
            etiqueta: 'Abiertas',
            valor: '${p.abiertas}',
            detalle: 'aprobadas sin cerrar',
            color: p.abiertas > 0 ? azulAvance : Tinta.suave,
          ),
          DatoPrincipal(
            icono: Icons.draw_outlined,
            etiqueta: 'Por firmar',
            valor: '${p.pendientesFirma}',
            color: p.pendientesFirma > 0 ? _ambar : Tinta.suave,
          ),
        ],
      ),

      // ── 2. Opciones ──
      const RotuloBeige('OPCIONES'),
      AccesoBeige(
        icono: Icons.inventory_2_rounded,
        color: const Color(0xFF0F766E),
        titulo: 'Lista de productos',
        detalle: masComprado == null ? 'Todavía no le compramos' : 'Más comprado: $masComprado',
        valor: '${d.productosTotal}',
        valorEtiqueta: d.productosTotal == 1 ? 'producto' : 'productos',
        onTap: () => context.push(
          Uri(path: '/gerencia/proveedor/${p.id}/productos', queryParameters: {'nombre': p.razonSocial}).toString(),
        ),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.receipt_long_rounded,
        color: const Color(0xFFC2410C),
        titulo: 'Lista de OC',
        detalle: '${p.abiertas} abierta${p.abiertas == 1 ? '' : 's'} · ${p.pendientesFirma} por firmar',
        valor: '${p.cantidadOc}',
        valorEtiqueta: 'OC',
        alerta: p.pendientesFirma > 0,
        onTap: () => context.push(
          Uri(
            path: '/gerencia/compras/ordenes',
            queryParameters: {'proveedor': '${p.id}', 'nombre': p.razonSocial},
          ).toString(),
        ),
      ),
      const SizedBox(height: 10),
      AccesoBeige(
        icono: Icons.handshake_rounded,
        color: const Color(0xFF7C3AED),
        titulo: 'Condiciones comerciales',
        detalle: [
          etiquetaEstado(pago ?? '—'),
          '$cuentas cuenta${cuentas == 1 ? '' : 's'} bancaria${cuentas == 1 ? '' : 's'}',
          if (c['retiene_iva'] == true || c['retiene_renta'] == true) 'con retenciones',
        ].join(' · '),
        valor: '$dias',
        valorEtiqueta: 'días crédito',
        onTap: () => _condiciones(context, d),
      ),

      // ── 3. OC abiertas pendientes de recepción ──
      RotuloBeige(
        'POR RECIBIR',
        trailing: d.ocPendientesRecepcion.isEmpty ? null : '${d.ocPendientesRecepcion.length}',
      ),
      if (d.ocPendientesRecepcion.isEmpty)
        const VacioBeige(Icons.inventory_outlined, 'No hay OC abiertas pendientes de recepción')
      else
        for (final oc in d.ocPendientesRecepcion) ...[
          _PendienteRecepcionCard(oc: oc),
          const SizedBox(height: 10),
        ],
    ];
  }

  void _condiciones(BuildContext context, ProveedorDetalle d) {
    final p = d.proveedor;
    final c = d.condiciones;
    final dias = (d.raw['dias_credito'] as num?)?.toInt() ?? 0;
    final limite = parseDouble(c['limite_credito']);
    final moneda = MonedaFmt.desde(c['moneda_simbolo'], c['moneda_decimales']);
    final timbrado = c['timbrado'] is Map<String, dynamic> ? c['timbrado'] as Map<String, dynamic> : null;
    final vence = parseDateOrNull(timbrado?['fecha_vencimiento']);
    final hoy = DateTime.now();
    final timbradoVencido = vence != null && vence.isBefore(DateTime(hoy.year, hoy.month, hoy.day));
    final obs = d.texto('observaciones');

    mostrarHojaBeige(
      context,
      titulo: 'Condiciones comerciales',
      subtitulo: p.razonSocial,
      hijos: [
        GrillaDatos(
          datos: [
            DatoPrincipal(icono: Icons.payments_outlined, etiqueta: 'Pago', valor: etiquetaEstado(d.texto('tipo_pago_compra') ?? '—')),
            DatoPrincipal(
              icono: Icons.event_repeat_rounded,
              etiqueta: 'Crédito',
              valor: dias > 0 ? '$dias días' : 'Sin crédito',
              color: dias > 0 ? null : Tinta.suave,
            ),
            DatoPrincipal(
              icono: Icons.account_balance_wallet_outlined,
              etiqueta: 'Límite de crédito',
              valor: limite > 0 ? moneda.formatear(limite) : 'Sin límite',
              color: limite > 0 ? null : Tinta.suave,
            ),
            DatoPrincipal(icono: Icons.currency_exchange_rounded, etiqueta: 'Moneda', valor: c['moneda_codigo']?.toString() ?? '—'),
          ],
        ),
        const RotuloBeige('Impuestos'),
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('Condición IVA', etiquetaEstado(d.texto('condicion_iva') ?? '—')),
              FilaTecnica('Retiene IVA', c['retiene_iva'] == true ? 'Sí' : 'No'),
              FilaTecnica('Retiene renta', c['retiene_renta'] == true ? 'Sí' : 'No'),
              FilaTecnica(
                'Timbrado',
                timbrado == null
                    ? 'Sin cargar'
                    : '${timbrado['timbrado'] ?? '—'}${timbrado['es_electronico'] == 1 || timbrado['es_electronico'] == true ? ' (electrónico)' : ''}',
              ),
              if (vence != null) FilaTecnica(timbradoVencido ? 'Venció' : 'Vence', fFecha(vence)),
            ],
          ),
        ),
        RotuloBeige('Cuentas bancarias', trailing: d.cuentasBancarias.isEmpty ? null : '${d.cuentasBancarias.length}'),
        if (d.cuentasBancarias.isEmpty)
          const VacioBeige(Icons.account_balance_outlined, 'Sin cuentas bancarias cargadas')
        else
          VidrioClaro(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(
              children: [
                for (final (i, cta) in d.cuentasBancarias.indexed) ...[
                  if (i > 0) const Divider(height: 1, color: Tinta.borde),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        const Icon(Icons.account_balance_outlined, size: 20, color: Tinta.fuerte),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cta['banco']?.toString() ?? 'Banco',
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                              Text(
                                [
                                  etiquetaEstado(cta['tipo_cuenta']?.toString() ?? ''),
                                  cta['numero_cuenta']?.toString() ?? '',
                                  cta['moneda_codigo']?.toString() ?? '',
                                ].where((x) => x.isNotEmpty && x != '—').join(' · '),
                                style: const TextStyle(fontSize: 12, color: Tinta.media),
                              ),
                              if (cta['titular_cuenta'] != null)
                                Text('Titular: ${cta['titular_cuenta']}', style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                            ],
                          ),
                        ),
                        if (cta['es_principal'] == true)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: verdeOk.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text('Principal',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: verdeOk)),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (obs != null) ...[
          const RotuloBeige('Observaciones'),
          VidrioClaro(child: Text(obs, style: const TextStyle(fontSize: 13.5, height: 1.4, color: Tinta.fuerte))),
        ],
      ],
    );
  }
}

/// Identidad del proveedor + cómo contactarlo.
class _DatosCentrales extends StatelessWidget {
  const _DatosCentrales({required this.d});

  final ProveedorDetalle d;

  @override
  Widget build(BuildContext context) {
    final p = d.proveedor;
    final direccion = [?d.texto('direccion'), ?p.ciudad].join(', ');
    final contacto = d.contacto;
    final cargo = contacto?['cargo']?.toString();

    Widget fila(IconData icono, String texto, {Color color = Tinta.fuerte}) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, size: 16, color: Tinta.media),
              const SizedBox(width: 8),
              Expanded(child: Text(texto, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color))),
            ],
          ),
        );

    return VidrioClaro(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarCliente(nombre: p.razonSocial, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.comercialDistinto ?? p.razonSocial,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    Text(p.ruc == null ? 'RUC sin cargar' : 'RUC ${p.ruc}',
                        style: const TextStyle(fontSize: 12.5, color: Tinta.media)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Divider(height: 16, color: Tinta.borde),
          fila(Icons.phone_outlined, p.telefono ?? 'Sin teléfono', color: p.telefono == null ? Tinta.suave : Tinta.fuerte),
          fila(Icons.mail_outline_rounded, p.email ?? 'Sin email', color: p.email == null ? Tinta.suave : Tinta.fuerte),
          fila(Icons.place_outlined, direccion.isEmpty ? 'Sin dirección' : direccion,
              color: direccion.isEmpty ? Tinta.suave : Tinta.fuerte),
          if (d.contactoNombre != null)
            fila(
              Icons.person_outline_rounded,
              [
                d.contactoNombre!,
                if (cargo != null && cargo.isNotEmpty) cargo,
                if (contacto?['telefono'] != null) contacto!['telefono'].toString(),
              ].join(' · '),
            ),
        ],
      ),
    );
  }
}

/// OC abierta con mercadería por recibir: código, entrega, avance y total.
class _PendienteRecepcionCard extends StatelessWidget {
  const _PendienteRecepcionCard({required this.oc});

  final OcResumen oc;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final vencida = oc.fechaEntrega != null && oc.fechaEntrega!.isBefore(DateTime(hoy.year, hoy.month, hoy.day));
    final avance = oc.avanceRecepcion ?? 0;
    final pend = oc.itemsPendientes ?? 0;

    return VidrioClaro(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
      onTap: () => context.push('/gerencia/orden-compra/${oc.idOc}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(oc.codigo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Icon(vencida ? Icons.schedule_rounded : Icons.local_shipping_outlined,
                            size: 14, color: vencida ? rojoAlerta : Tinta.media),
                        const SizedBox(width: 4),
                        Text(
                          oc.fechaEntrega == null
                              ? 'Sin fecha de entrega'
                              : '${vencida ? 'Debía llegar' : 'Llega'} ${fechaPastilla(oc.fechaEntrega!)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: vencida ? FontWeight.w800 : FontWeight.w500,
                            color: vencida ? rojoAlerta : Tinta.media,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Text(oc.moneda.formatear(oc.total),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: avance,
              minHeight: 7,
              backgroundColor: Tinta.borde,
              color: avance > 0 ? const Color(0xFFD97706) : Tinta.suave,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                avance > 0 ? '${formatNumeroPy(avance * 100, maxDecimales: 0)}% recibido' : 'Nada recibido todavía',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Tinta.media),
              ),
              const Spacer(),
              Text('$pend ítem${pend == 1 ? '' : 's'} por recibir',
                  style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Gerencia · Productos del proveedor (`/gerencia/proveedor/:id/productos`):
/// todo lo que se le compró, con buscador; cada uno abre el historial del
/// producto en Compras.
class GerenciaProveedorProductosScreen extends ConsumerStatefulWidget {
  const GerenciaProveedorProductosScreen({super.key, required this.idProveedor, this.nombre});

  final int idProveedor;
  final String? nombre;

  @override
  ConsumerState<GerenciaProveedorProductosScreen> createState() => _GerenciaProveedorProductosScreenState();
}

class _GerenciaProveedorProductosScreenState extends ConsumerState<GerenciaProveedorProductosScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(gerenciaProveedorProductosProvider(widget.idProveedor));
    final pad = MediaQuery.paddingOf(context);
    final q = _q.toLowerCase();

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(rotulo: widget.nombre ?? 'Proveedor', titulo: 'Productos'),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  refrescoInstagram(
                    onRefresh: () => ref.refresh(gerenciaProveedorProductosProvider(widget.idProveedor).future),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: [
                        BuscadorBeige(hint: 'Nombre o código', onChanged: (v) => setState(() => _q = v.trim())),
                        const SizedBox(height: 12),
                        ...async.when(
                          loading: () => const [
                            Padding(
                              padding: EdgeInsets.all(36),
                              child: Center(child: CupertinoActivityIndicator(radius: 12, color: Tinta.media)),
                            ),
                          ],
                          error: (e, _) => [
                            VidrioClaro(
                              child: Column(
                                children: [
                                  Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                  TextButton(
                                    onPressed: () => ref.invalidate(gerenciaProveedorProductosProvider(widget.idProveedor)),
                                    style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                    child: const Text('Reintentar'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          data: (items) {
                            final lista = q.isEmpty
                                ? items
                                : items
                                    .where((p) =>
                                        p.nombre.toLowerCase().contains(q) || (p.codigo ?? '').toLowerCase().contains(q))
                                    .toList();
                            if (lista.isEmpty) {
                              return [
                                VacioBeige(
                                  Icons.inventory_2_outlined,
                                  items.isEmpty ? 'Todavía no le compramos productos' : 'Sin resultados',
                                ),
                              ];
                            }
                            return [
                              RotuloBeige('Más comprados primero', trailing: '${lista.length}'),
                              for (final p in lista) ...[
                                _ProductoProveedorCard(p: p),
                                const SizedBox(height: 10),
                              ],
                            ];
                          },
                        ),
                      ],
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
}

class _ProductoProveedorCard extends StatelessWidget {
  const _ProductoProveedorCard({required this.p});

  final ProveedorProducto p;

  @override
  Widget build(BuildContext context) {
    return VidrioClaro(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => context.push('/gerencia/producto/${p.idProducto}?tab=0'),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: Tinta.fondoB, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.inventory_2_outlined, size: 19, color: Tinta.fuerte),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.nombre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                const SizedBox(height: 2),
                Text(
                  [
                    ?p.codigo,
                    '${p.veces} ${p.veces == 1 ? 'compra' : 'compras'}',
                    if (p.cantidadTotal != null) '${formatNumeroPy(p.cantidadTotal!)} ${p.unidad ?? ''}'.trim(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Tinta.media),
                ),
                if (p.ultimaCompra != null)
                  Text('Última ${fechaPastilla(p.ultimaCompra!)}', style: const TextStyle(fontSize: 11.5, color: Tinta.suave)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (p.ultimoPrecio != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(p.moneda.formatear(p.ultimoPrecio!),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                const Text('último precio', style: TextStyle(fontSize: 10.5, color: Tinta.suave)),
              ],
            ),
          const Icon(Icons.chevron_right_rounded, color: Tinta.suave),
        ],
      ),
    );
  }
}
