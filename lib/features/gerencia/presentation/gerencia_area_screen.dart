import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../application/gerencia_providers.dart';
import '../domain/gerencia_areas_models.dart';
import '../domain/gerencia_models.dart';
import 'gerencia_inicio_screen.dart';
import 'gerencia_ui.dart';

/// Portada de un área de Gerencia (`/gerencia/{area}`): cabecera con el
/// color del área, sus KPIs y el gráfico en grande; abajo, accesos y listas
/// propias del área.
class GerenciaAreaScreen extends ConsumerWidget {
  const GerenciaAreaScreen({super.key, required this.area});

  final GerenciaArea area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaAreaProvider(area));
    return Scaffold(
      backgroundColor: GColors.page,
      body: RefreshIndicator(
        color: area.colores.$2,
        onRefresh: () => ref.refresh(gerenciaAreaProvider(area).future),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            GHeader(
              subtitulo: 'Gerencia',
              titulo: area.titulo,
              colores: area.colores,
              acciones: [Icon(area.icono, color: Colors.white.withValues(alpha: 0.6), size: 26)],
              abajo: async.when(
                loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: Colors.white))),
                error: (_, _) => const SizedBox.shrink(),
                data: (d) => _CabeceraDatos(area: area, t: d.tarjeta),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: async.when(
                loading: () => const SizedBox.shrink(),
                error: (e, _) => GError(mensaje: describeError(e), onRetry: () => ref.invalidate(gerenciaAreaProvider(area))),
                data: (d) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: switch (area) {
                    GerenciaArea.ventas => _ventas(context, d),
                    GerenciaArea.compras => _compras(context, d),
                    GerenciaArea.rrhh => _rrhh(d),
                    GerenciaArea.deposito => _deposito(context, d),
                    GerenciaArea.mantenimiento => _mantenimiento(d),
                    // Tiene pantalla propia (GerenciaAdministracionScreen); no llega acá.
                    GerenciaArea.administracion => const <Widget>[],
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────── Ventas ───────────────
  List<Widget> _ventas(BuildContext context, AreaDetalle d) {
    final r = d.resumenVentas;
    return [
      const GSeccion('Consultar'),
      _Acceso(
        icono: Icons.request_quote_outlined,
        titulo: 'Presupuestos',
        subtitulo: 'Por estado, cliente y margen',
        color: area.colores.$2,
        onTap: () => context.push('/gerencia/ventas/presupuestos'),
      ),
      const SizedBox(height: 8),
      _Acceso(
        icono: Icons.receipt_long_outlined,
        titulo: 'Historial de pedidos',
        subtitulo: 'Recorrido, ítems y facturas de cada pedido',
        color: area.colores.$2,
        onTap: () => context.push('/gerencia/ventas/pedidos'),
      ),
      if (r != null) ...[
        const GSeccion('Pedidos en curso por etapa'),
        GCard(
          child: Row(
            children: [
              for (final (etiqueta, n) in r.etapas)
                Expanded(
                  child: Column(
                    children: [
                      Text('$n',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: n > 0 ? area.colores.$2 : AppColors.faint)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(etiqueta, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        GSeccion(
          'Requieren atención',
          trailing: r.atrasadosTotal > r.atrasados.length
              ? Text('+${r.atrasadosTotal - r.atrasados.length} más', style: const TextStyle(fontSize: 12, color: AppColors.muted))
              : null,
        ),
        if (r.atrasados.isEmpty)
          const _Vacio('Todo al día, sin pedidos atrasados', Icons.task_alt)
        else
          for (final a in r.atrasados)
            _Fila(
              franja: GPaleta.alerta.$1,
              titulo: a.cliente,
              subtitulo: '${a.codigoPedido} · SP #${a.idSubpedido}',
              derechaArriba: _diasAtraso(a.eta),
              derechaColor: GPaleta.alerta.$2,
              chip: a.estado,
              onTap: () => context.push('/gerencia/pedido/${a.idPedido}'),
            ),
        const GSeccion('Últimos presupuestos'),
        if (r.ultimosPresupuestos.isEmpty)
          const _Vacio('Todavía no hay presupuestos', Icons.request_quote_outlined)
        else
          for (final p in r.ultimosPresupuestos.take(3))
            _Fila(
              titulo: p.clienteNombre,
              subtitulo: p.numero,
              derechaArriba: p.moneda.formatear(p.totalMonto),
              chip: p.estado,
              onTap: () => context.push('/gerencia/presupuesto/${p.idPresupuesto}'),
            ),
      ],
    ];
  }

  // ─────────────── Compras ───────────────
  List<Widget> _compras(BuildContext context, AreaDetalle d) {
    final ocs = d.lista('ultimas_oc');
    return [
      const GSeccion('Consultar'),
      _Acceso(
        icono: Icons.price_change_outlined,
        titulo: 'Historial de compras por producto',
        subtitulo: 'Precios por proveedor, evolución y OC',
        color: area.colores.$2,
        onTap: () => context.push('/gerencia/productos?tab=0'),
      ),
      const GSeccion('Últimas órdenes de compra'),
      if (ocs.isEmpty)
        const _Vacio('Sin órdenes de compra', Icons.shopping_cart_outlined)
      else
        for (final o in ocs)
          _Fila(
            titulo: o['proveedor_nombre']?.toString() ?? '',
            subtitulo: '${o['codigo'] ?? '#${o['id_oc']}'} · ${fFecha(parseDateOrNull(o['fecha_emision']))}',
            derechaArriba: MonedaFmt.desde(o['moneda_simbolo'], o['moneda_decimales']).formatear(parseDouble(o['total_neto_importe'])),
            chip: o['estado']?.toString() ?? '',
          ),
    ];
  }

  // ─────────────── Personal ───────────────
  List<Widget> _rrhh(AreaDetalle d) {
    final vac = d.lista('vacaciones_hoy');
    final nov = d.lista('novedades_recientes');
    return [
      const GSeccion('De vacaciones hoy'),
      if (vac.isEmpty)
        const _Vacio('Nadie de vacaciones hoy', Icons.beach_access_outlined)
      else
        for (final v in vac)
          _Fila(
            franja: area.colores.$1,
            titulo: v['trabajador_nombre']?.toString() ?? '',
            subtitulo: 'Del ${fFecha(parseDateOrNull(v['fecha_desde']))} al ${fFecha(parseDateOrNull(v['fecha_hasta']))}',
          ),
      const GSeccion('Novedades recientes'),
      if (nov.isEmpty)
        const _Vacio('Sin novedades', Icons.event_note_outlined)
      else
        for (final n in nov)
          _Fila(
            titulo: n['trabajador_nombre']?.toString() ?? '',
            subtitulo: '${etiquetaEstado(n['tipo']?.toString() ?? '')} · ${fFecha(parseDateOrNull(n['fecha_desde']))}',
            chip: n['estado']?.toString() ?? '',
          ),
    ];
  }

  // ─────────────── Depósito ───────────────
  List<Widget> _deposito(BuildContext context, AreaDetalle d) {
    final lotes = d.lista('lotes_por_vencer');
    final hoy = DateTime.now();
    return [
      const GSeccion('Consultar'),
      _Acceso(
        icono: Icons.inventory_2_outlined,
        titulo: 'Historial de producto',
        subtitulo: 'Stock por ubicación y movimientos',
        color: area.colores.$2,
        onTap: () => context.push('/gerencia/productos?tab=1'),
      ),
      const GSeccion('Lotes vencidos o por vencer (30 días)'),
      if (lotes.isEmpty)
        const _Vacio('Ningún lote por vencer', Icons.verified_outlined)
      else
        for (final l in lotes)
          () {
            final vence = parseDateOrNull(l['fecha_vencimiento']);
            final vencido = vence != null && vence.isBefore(DateTime(hoy.year, hoy.month, hoy.day));
            return _Fila(
              franja: vencido ? GPaleta.alerta.$1 : GPaleta.facturar.$1,
              titulo: l['producto_nombre']?.toString() ?? '',
              subtitulo: 'Lote ${l['lote_interno'] ?? '—'} · ${vencido ? 'venció' : 'vence'} ${fFecha(vence)}',
              derechaArriba:
                  '${formatCantidad(parseDouble(l['cantidad']), pesable: l['unidad_pesable'] == true)} ${l['unidad_simbolo'] ?? ''}',
              derechaColor: vencido ? GPaleta.alerta.$2 : AppColors.text,
              onTap: () => context.push('/gerencia/producto/${l['id_producto']}?tab=1'),
            );
          }(),
    ];
  }

  // ─────────────── Mantenimiento ───────────────
  List<Widget> _mantenimiento(AreaDetalle d) {
    final docs = d.lista('documentos_por_vencer');
    final ult = d.lista('ultimos_mantenimientos');
    final hoy = DateTime.now();
    return [
      const GSeccion('Documentos de vehículos por vencer'),
      if (docs.isEmpty)
        const _Vacio('Documentación al día', Icons.verified_outlined)
      else
        for (final doc in docs)
          () {
            final vence = parseDateOrNull(doc['fecha_vencimiento']);
            final vencido = vence != null && vence.isBefore(hoy);
            return _Fila(
              franja: vencido ? GPaleta.alerta.$1 : GPaleta.facturar.$1,
              titulo: doc['nombre']?.toString() ?? '',
              subtitulo: [doc['vehiculo_nombre'], doc['patente']].where((x) => x != null).join(' · '),
              derechaArriba: fFecha(vence),
              derechaColor: vencido ? GPaleta.alerta.$2 : AppColors.text,
            );
          }(),
      const GSeccion('Últimos mantenimientos'),
      if (ult.isEmpty)
        const _Vacio('Sin mantenimientos registrados', Icons.build_outlined)
      else
        for (final m in ult)
          _Fila(
            titulo: m['titulo']?.toString() ?? '',
            subtitulo: '${m['objeto_nombre'] ?? ''} · ${fFecha(parseDateOrNull(m['fecha_realizado']))}',
            derechaArriba: parseDouble(m['costo']) > 0 ? MonedaFmt.gs.formatear(parseDouble(m['costo'])) : null,
          ),
    ];
  }
}

String _diasAtraso(DateTime? eta) {
  if (eta == null) return '—';
  final dias = DateTime.now().difference(eta).inDays;
  return dias == 0 ? 'Hoy' : '$dias ${dias == 1 ? 'día' : 'días'}';
}

/// KPIs + gráfico grande dentro de la cabecera de color.
class _CabeceraDatos extends StatelessWidget {
  const _CabeceraDatos({required this.area, required this.t});

  final GerenciaArea area;
  final AreaTarjeta t;

  @override
  Widget build(BuildContext context) {
    final filas = <List<AreaKpi>>[];
    for (var i = 0; i < t.kpis.length; i += 2) {
      filas.add(t.kpis.sublist(i, i + 2 > t.kpis.length ? t.kpis.length : i + 2));
    }
    final s = t.serie;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final fila in filas) ...[
          Row(
            children: [
              for (final (i, k) in fila.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(k.texto, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
                        Text(k.etiqueta, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ],
                    ),
                  ),
                ),
              ],
              if (fila.length == 1) ...[const SizedBox(width: 10), const Expanded(child: SizedBox())],
            ],
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        Text(s.titulo, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        const SizedBox(height: 10),
        area.graficoLinea ? GMiniLinea(valores: s.valores, alto: 80) : GMiniBarras(valores: s.valores, resaltados: s.facturados, alto: 80),
        if (s.etiquetas.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Text(s.etiquetas.first, style: const TextStyle(fontSize: 10.5, color: Colors.white60)),
              const Spacer(),
              Text(s.etiquetas.last, style: const TextStyle(fontSize: 10.5, color: Colors.white60)),
            ],
          ),
        ],
      ],
    );
  }
}

class _Acceso extends StatelessWidget {
  const _Acceso({required this.icono, required this.titulo, required this.subtitulo, required this.color, required this.onTap});

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
            child: Icon(icono, color: color, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, maxLines: 2, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.text)),
                Text(subtitulo, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.faint, size: 20),
        ],
      ),
    );
  }
}

/// Fila de lista estándar de las portadas: franja de color opcional,
/// título/subtítulo y a la derecha un valor y/o chip de estado.
class _Fila extends StatelessWidget {
  const _Fila({
    required this.titulo,
    required this.subtitulo,
    this.franja,
    this.derechaArriba,
    this.derechaColor = AppColors.text,
    this.chip,
    this.onTap,
  });

  final String titulo;
  final String subtitulo;
  final Color? franja;
  final String? derechaArriba;
  final Color derechaColor;
  final String? chip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        onTap: onTap,
        child: Row(
          children: [
            if (franja != null) ...[
              Container(width: 4, height: 36, decoration: BoxDecoration(color: franja, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text)),
                  Text(subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ],
              ),
            ),
            if (derechaArriba != null || (chip != null && chip!.isNotEmpty)) const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (derechaArriba != null)
                  Text(derechaArriba!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: derechaColor)),
                if (derechaArriba != null && chip != null && chip!.isNotEmpty) const SizedBox(height: 3),
                if (chip != null && chip!.isNotEmpty) EstadoChip(chip!, compacto: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio(this.texto, this.icono);

  final String texto;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return GCard(
      child: Row(
        children: [
          Icon(icono, color: AppColors.faint),
          const SizedBox(width: 10),
          Expanded(child: Text(texto, style: const TextStyle(fontSize: 13, color: AppColors.muted))),
        ],
      ),
    );
  }
}
