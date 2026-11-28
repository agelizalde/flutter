import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_models.dart';
import 'gerencia_ui.dart';
import 'widgets/beige.dart';
import 'widgets/item_detalle.dart';
import 'widgets/pedido_comun.dart';

/// Gerencia · Subpedido (`/gerencia/pedido/:id/subpedido/:sid`), estilo
/// beige. Sale de la misma radiografía del pedido (`gerenciaPedidoProvider`),
/// no pide nada nuevo al backend.
///   1. Datos: Estado · ETA · Monto; tocando se despliega el resto.
///   2. Estado / facturación: etapa + línea de tiempo y cuánto se facturó.
///   3. Ítems.
/// Menú ⋮: Documentos · Recorrido · Historial · Notas · Datos técnicos.
class GerenciaSubpedidoScreen extends ConsumerWidget {
  const GerenciaSubpedidoScreen({super.key, required this.idPedido, required this.idSubpedido});

  final int idPedido;
  final int idSubpedido;

  SubpedidoDetalle? _buscar(PedidoDetalle d) {
    for (final s in d.subpedidos) {
      if (s.id == idSubpedido) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaPedidoProvider(idPedido));
    final pad = MediaQuery.paddingOf(context);
    final d = async.value;
    final s = d == null ? null : _buscar(d);

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: d == null ? 'Gerencia · Subpedido' : '${d.codigo} · #$idSubpedido',
                titulo: s?.tipoNombre ?? 'Subpedido #$idSubpedido',
                tituloLineas: 2,
                acciones: [
                  if (d != null && s != null)
                    MenuPuntos(
                      opciones: const [
                        ('documentos', Icons.description_outlined, 'Documentos'),
                        ('recorrido', Icons.route_rounded, 'Recorrido'),
                        ('historial', Icons.history_rounded, 'Historial'),
                        ('notas', Icons.sticky_note_2_outlined, 'Notas'),
                        ('tecnico', Icons.manage_search_rounded, 'Datos técnicos'),
                      ],
                      onSeleccion: (v) => switch (v) {
                        'documentos' => _documentos(context, d, s),
                        'recorrido' => _recorrido(context, d, s),
                        'historial' => _historial(context, d, s),
                        'notas' => _notas(context, d),
                        _ => _datosTecnicos(context, d, s),
                      },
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
                        data: (d) {
                          final s = _buscar(d);
                          if (s == null) return const [VacioBeige(Icons.search_off_rounded, 'No se encontró el subpedido')];
                          return _contenido(context, d, s);
                        },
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

  List<Widget> _contenido(BuildContext context, PedidoDetalle d, SubpedidoDetalle s) {
    final items = s.items.where((i) => i.activo).toList();
    return [
      const RotuloBeige('Datos'),
      _SeccionDatos(d: d, s: s),
      const RotuloBeige('Estado / facturación'),
      _SeccionEstado(d: d, s: s),
      RotuloBeige('Ítems', trailing: '${items.length}'),
      if (items.isEmpty)
        const VacioBeige(Icons.inventory_2_outlined, 'Sin ítems')
      else
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (final (i, it) in items.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Tinta.borde),
                // Tocar un ítem abre su historial (pedido → asignado → picking → control → ...).
                InkWell(
                  onTap: () => mostrarHistorialItem(context, it: it, s: s, d: d),
                  child: Row(
                    children: [
                      Expanded(child: ItemSubpedidoFila(it: it, moneda: s.moneda)),
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  // ─────────────── Hojas del menú ⋮ ───────────────

  void _documentos(BuildContext context, PedidoDetalle d, SubpedidoDetalle s) {
    final docs = d.documentos.where((x) => x.idsSubpedidos.contains(s.id)).toList();
    mostrarHojaBeige(
      context,
      titulo: 'Documentos',
      subtitulo: '${d.codigo} · Subpedido #${s.id}',
      hijos: [
        if (docs.isEmpty)
          const VacioBeige(Icons.description_outlined, 'Sin facturas ni notas de crédito')
        else
          for (final doc in docs) ...[DocumentoVentaCard(doc: doc), const SizedBox(height: 8)],
      ],
    );
  }

  void _recorrido(BuildContext context, PedidoDetalle d, SubpedidoDetalle s) {
    mostrarHojaBeige(
      context,
      titulo: 'Recorrido',
      subtitulo: '${d.codigo} · Subpedido #${s.id}',
      hijos: [
        VidrioClaro(padding: const EdgeInsets.fromLTRB(14, 16, 14, 4), child: _RecorridoVertical(hitos: s.hitos)),
      ],
    );
  }

  void _historial(BuildContext context, PedidoDetalle d, SubpedidoDetalle s) {
    final eventos = d.timeline.where((e) => e.idSubpedido == s.id && !e.tecnico).toList();
    mostrarHojaBeige(
      context,
      titulo: 'Historial',
      subtitulo: '${d.codigo} · Subpedido #${s.id}',
      hijos: [
        if (eventos.isEmpty) const VacioBeige(Icons.history_rounded, 'Sin eventos') else HistorialBeige(eventos: eventos, inicial: 25),
      ],
    );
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

  void _datosTecnicos(BuildContext context, PedidoDetalle d, SubpedidoDetalle s) {
    final eventos = d.timeline.where((e) => e.idSubpedido == s.id).toList();
    mostrarHojaBeige(
      context,
      titulo: 'Datos técnicos',
      subtitulo: '${d.codigo} · Subpedido #${s.id}',
      hijos: [
        VidrioClaro(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              FilaTecnica('ID subpedido', '#${s.id}'),
              FilaTecnica('Pedido', '${d.codigo} (#${d.idPedido})'),
              FilaTecnica('Tipo', s.tipoNombre ?? '—'),
              FilaTecnica('Estado', '${etiquetaEstado(s.estado)} (${s.estado})'),
              FilaTecnica('Ítems activos', '${s.items.where((i) => i.activo).length}'),
              FilaTecnica('Ítems dados de baja', '${s.items.where((i) => !i.activo).length}'),
              if (d.almacenNombre != null) FilaTecnica('Almacén', d.almacenNombre!),
              if (d.ubicacionArmado != null) FilaTecnica('Ubicación de armado', d.ubicacionArmado!),
              FilaTecnica('Pedido simplificado', d.esSimplificado ? 'Sí' : 'No'),
            ],
          ),
        ),
        RotuloBeige('Eventos técnicos', trailing: '${eventos.where((e) => e.tecnico).length}'),
        if (eventos.where((e) => e.tecnico).isEmpty)
          const VacioBeige(Icons.manage_search_rounded, 'Sin eventos técnicos')
        else
          HistorialBeige(eventos: eventos.where((e) => e.tecnico).toList(), inicial: 25),
      ],
    );
  }
}

// ───────────────────────── Sección 1: Datos ─────────────────────────

/// Estado · ETA · Monto a la vista; tocando se despliega el resto.
class _SeccionDatos extends StatefulWidget {
  const _SeccionDatos({required this.d, required this.s});

  final PedidoDetalle d;
  final SubpedidoDetalle s;

  @override
  State<_SeccionDatos> createState() => _SeccionDatosState();
}

class _SeccionDatosState extends State<_SeccionDatos> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final s = widget.s;
    final anulado = s.estado == 'ANULADO';
    final eta = s.eta ?? d.eta;
    final atrasado = !anulado && (etapaSubpedido(s.estado) ?? 0) < 6 && eta != null && eta.isBefore(DateTime.now());
    final items = s.items.where((i) => i.activo).toList();
    final movil = s.vehiculo ?? d.vehiculoNombre;
    final lugar = s.lugarEntrega ?? d.lugarEntrega;
    HitoSubpedido? hito(String clave) {
      for (final h in s.hitos) {
        if (h.clave == clave && h.cumplido) return h;
      }
      return null;
    }

    final creado = hito('creado');
    final confirmado = hito('confirmado');

    Widget celda(String etiqueta, String valor, {String? detalle, Color? color, Color? punto}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(etiqueta.toUpperCase(),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: color ?? Tinta.suave)),
              const SizedBox(height: 5),
              Row(
                children: [
                  if (punto != null) ...[
                    Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: punto)),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(valor, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color ?? Tinta.fuerte)),
                    ),
                  ),
                ],
              ),
              if (detalle != null)
                Text(detalle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: color ?? Tinta.media)),
            ],
          ),
        );

    Widget fila(IconData icono, String etiqueta, String valor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, size: 17, color: Tinta.suave),
              const SizedBox(width: 10),
              SizedBox(width: 108, child: Text(etiqueta, style: const TextStyle(fontSize: 12.5, color: Tinta.media))),
              Expanded(
                child: Text(valor,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
              ),
            ],
          ),
        );

    return VidrioClaro(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      onTap: () => setState(() => _abierto = !_abierto),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              celda('Estado', etiquetaEstado(s.estado), punto: colorEstado(s.estado).$2),
              const SizedBox(width: 10),
              celda(
                'ETA',
                eta == null ? 'Sin ETA' : fechaCorta(eta),
                detalle: eta == null
                    ? null
                    : (atrasado
                        ? 'Atrasado'
                        : '${eta.hour.toString().padLeft(2, '0')}:${eta.minute.toString().padLeft(2, '0')} hs'),
                color: atrasado ? rojoAlerta : null,
              ),
              const SizedBox(width: 10),
              celda(
                'Monto',
                s.montoTotal > 0 ? s.moneda.formatear(s.montoTotal) : 'Sin monto',
                detalle: s.montoTotal > 0 ? 'con IVA' : null,
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: !_abierto
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      children: [
                        const Divider(height: 16, color: Tinta.borde),
                        fila(Icons.local_shipping_outlined, 'Móvil', movil ?? 'Sin asignar'),
                        fila(Icons.place_outlined, 'Lugar de entrega', lugar ?? 'Sin definir'),
                        fila(Icons.category_outlined, 'Tipo', s.tipoNombre ?? '—'),
                        fila(Icons.inventory_2_outlined, 'Ítems', '${items.length}'),
                        if (creado != null)
                          fila(Icons.add_circle_outline_rounded, 'Creado', [fFechaHora(creado.fecha), ?creado.usuario].join(' · ')),
                        if (confirmado != null)
                          fila(Icons.task_alt_rounded, 'Confirmado',
                              [fFechaHora(confirmado.fecha), ?confirmado.usuario].join(' · ')),
                        if (eta != null) fila(Icons.event_outlined, 'ETA completa', fFechaHora(eta)),
                      ],
                    ),
                  ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_abierto ? 'Ver menos' : 'Ver más datos',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Tinta.media)),
              AnimatedRotation(
                turns: _abierto ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(Icons.expand_more_rounded, size: 20, color: Tinta.media),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Sección 2: Estado / facturación ─────────────────────────

class _SeccionEstado extends StatelessWidget {
  const _SeccionEstado({required this.d, required this.s});

  final PedidoDetalle d;
  final SubpedidoDetalle s;

  @override
  Widget build(BuildContext context) {
    final anulado = s.estado == 'ANULADO';
    final items = s.items.where((i) => i.activo).toList();
    final facturadoMonto = items.fold<double>(0, (a, i) => a + i.montoFacturado);
    final total = s.montoTotal;
    final pct = total > 0 ? (facturadoMonto / total).clamp(0.0, 1.0) : (s.estado == 'FACTURADO' ? 1.0 : 0.0);
    final facturas = d.documentos
        .where((x) => x.idsSubpedidos.contains(s.id) && x.tipo == 'FACTURA' && x.estado != 'ANULADO' && x.estado != 'BORRADOR')
        .toList();
    HitoSubpedido? hitoFact;
    for (final h in s.hitos) {
      if (h.clave == 'facturado' && h.cumplido) hitoFact = h;
    }
    final completo = pct >= 0.999 || s.estado == 'FACTURADO';
    final colorFact = completo ? verdeOk : (pct > 0 ? const Color(0xFFD97706) : Tinta.suave);

    return VidrioClaro(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Estado: etapa actual + línea de tiempo.
          Row(
            children: [
              const Text('Etapa actual', style: TextStyle(fontSize: 12.5, color: Tinta.media)),
              const Spacer(),
              EstadoChip(s.estado, compacto: true),
            ],
          ),
          if (anulado)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('El subpedido fue anulado.', style: TextStyle(fontSize: 13, color: rojoAlerta, fontWeight: FontWeight.w700)),
            )
          else ...[
            const SizedBox(height: 14),
            RecorridoSubpedido(hitos: s.hitos),
            const Divider(height: 28, color: Tinta.borde),
            // Facturación.
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Facturado', style: TextStyle(fontSize: 12.5, color: Tinta.media)),
                      const SizedBox(height: 2),
                      Text(
                        total > 0 ? s.moneda.formatear(facturadoMonto) : (completo ? 'Facturado' : 'Sin facturar'),
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: completo ? verdeOk : Tinta.fuerte),
                      ),
                      if (total > 0)
                        Text('de ${s.moneda.formatear(total)}', style: const TextStyle(fontSize: 12, color: Tinta.media)),
                    ],
                  ),
                ),
                Text(
                  '${formatNumeroPy(pct * 100, maxDecimales: 0)}%',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: colorFact),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    Container(color: Tinta.borde),
                    FractionallySizedBox(
                      widthFactor: pct <= 0 ? 0 : pct.clamp(0.03, 1.0),
                      child: Container(
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [colorFact.withValues(alpha: 0.6), colorFact])),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (facturas.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in facturas)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: verdeOk.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: verdeOk.withValues(alpha: 0.25)),
                      ),
                      child: Text('Factura ${f.numero ?? ''}'.trim(),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: verdeOk)),
                    ),
                ],
              )
            else
              Text(
                hitoFact != null
                    ? 'Facturado el ${fFechaHora(hitoFact.fecha)}${hitoFact.detalle != null ? ' · ${hitoFact.detalle}' : ''}'
                    : (s.estado == 'PEND_FACTURAR' ? 'Entregado, pendiente de facturar' : 'Todavía sin factura emitida'),
                style: const TextStyle(fontSize: 12, color: Tinta.media),
              ),
          ],
        ],
      ),
    );
  }
}

/// Recorrido vertical: cada paso con su fecha, responsable y detalle; los
/// pendientes en gris ("No aplica" si se salteó porque uno posterior ya se cumplió).
class _RecorridoVertical extends StatelessWidget {
  const _RecorridoVertical({required this.hitos});

  final List<HitoSubpedido> hitos;

  @override
  Widget build(BuildContext context) {
    final facturado = hitos.isNotEmpty && hitos.last.cumplido;
    final colorOk = facturado ? verdeOk : Tinta.fuerte;
    return Column(
      children: [
        for (var i = 0; i < hitos.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 24,
                  child: Column(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hitos[i].cumplido ? colorOk : Tinta.fondoA,
                          border: Border.all(color: hitos[i].cumplido ? colorOk : Tinta.borde, width: 2),
                        ),
                        child: hitos[i].cumplido ? const Icon(Icons.check_rounded, size: 11, color: Colors.white) : null,
                      ),
                      if (i < hitos.length - 1)
                        Expanded(
                          child: Container(width: 2, color: hitos[i + 1].cumplido ? colorOk : Tinta.borde),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hitos[i].etiqueta,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: hitos[i].cumplido ? Tinta.fuerte : Tinta.suave,
                          ),
                        ),
                        if (hitos[i].cumplido)
                          Text(
                            [fFechaHora(hitos[i].fecha), ?hitos[i].usuario, ?hitos[i].detalle].join(' · '),
                            style: const TextStyle(fontSize: 12, color: Tinta.media),
                          )
                        else
                          // Si un paso posterior ya se cumplió, este se salteó
                          // (ej. pedido simplificado sin picking/control/carga).
                          Text(
                            hitos.skip(i + 1).any((h) => h.cumplido) ? 'No aplica' : 'Pendiente',
                            style: const TextStyle(fontSize: 12, color: Tinta.suave),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
