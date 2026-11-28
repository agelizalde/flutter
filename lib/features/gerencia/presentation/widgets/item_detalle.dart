import 'package:flutter/material.dart';

import '../../../../core/utils/parsing.dart';
import '../../domain/gerencia_models.dart';
import '../gerencia_ui.dart';
import 'beige.dart';
import 'pedido_comun.dart';

/// Modal del ítem (Gerencia · Subpedido → tocar un ítem), en este orden:
///   1. Cómo lo pidió el cliente: producto, marca, unidad, observación.
///   2. Cantidad pedida → qué productos se pickearon → cuánto se entregó.
///   3. Quién participó en cada etapa: Picking · Control · Carga · Entrega.
///   4. En qué contenedor(es) se guardó.
///   5. Costo y precio: costo del lote pickeado y, si ya se facturó, a qué
///      precio.
/// Todo sale del ítem de la radiografía del pedido (`PedidoItemLinea.raw`)
/// y de los hitos del subpedido.
Future<void> mostrarHistorialItem(
  BuildContext context, {
  required PedidoItemLinea it,
  required SubpedidoDetalle s,
  required PedidoDetalle d,
}) {
  final r = it.raw;
  final unidad = it.unidad ?? '';
  final resumen = _map(r['resumen']);
  final picks = _lista(r['picks']).where((p) => p['vigente'] != false).toList();
  final control = _lista(r['control']).where((c) => c['activo'] != false).toList();
  final carga = _lista(r['carga']);
  final facturado = _lista(r['facturado']);
  String cant(double v) => '${formatNumeroPy(v)} $unidad'.trim();

  // ── 1. Cómo lo pidió el cliente ──
  final cliProducto = _txt(r['cliente_producto']) ?? _txt(r['nombre_producto_cliente']);
  final cliUnidad = _txt(r['cliente_unidad']) ?? _txt(r['nombre_unidad_cliente']);
  final cliMarca = _txt(r['cliente_marca']);
  final obs = [_txt(r['observacion']), _txt(r['cliente_observacion'])].whereType<String>().toSet().join(' · ');

  // ── 2. Cantidades ──
  final pickeado = parseDouble(resumen['pickeado']);
  final cargado = parseDouble(resumen['cargado']);
  final rechazado = parseDouble(resumen['rechazado_devuelto']);
  HitoSubpedido? hito(String clave) {
    for (final h in s.hitos) {
      if (h.clave == clave && h.cumplido) return h;
    }
    return null;
  }

  final hEntrega = hito('entrega');
  final baseEntrega = cargado > 0 ? cargado : (pickeado > 0 ? pickeado : it.cantidad);
  final entregado = hEntrega == null ? null : (baseEntrega - rechazado).clamp(0, double.infinity).toDouble();
  // Productos pickeados agrupados (puede ser otro producto si hubo reemplazo).
  final porProducto = <String, double>{};
  for (final p in picks) {
    final nombre = _txt(p['producto']) ?? it.producto;
    porProducto[nombre] = (porProducto[nombre] ?? 0) + parseDouble(p['cantidad']);
  }

  // ── 3. Participantes ──
  List<String> nombres(Iterable<dynamic> usuarios) =>
      usuarios.map((u) => u is Map ? u['nombre']?.toString() : null).whereType<String>().toSet().toList();
  final hPicking = hito('picking');
  final hControl = hito('control');
  final hCarga = hito('carga');
  final pickers = nombres(picks.map((p) => p['picker']));
  final controladores = nombres(control.map((c) => c['controlador']));
  final cargadores = nombres(carga.map((c) => c['usuario']));
  // El detalle del hito de entrega trae los responsables de expedición.
  final entregadores = <String>{
    ?hEntrega?.usuario,
    ...?hEntrega?.detalle?.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty),
  }.toList();
  final resultadoControl = control.isEmpty ? null : control.last['resultado']?.toString();

  // ── 4. Contenedores ──
  final cajones = <String, String?>{};
  for (final p in picks) {
    final c = _txt(p['cajon']);
    if (c != null) cajones[c] = _txt(p['cajon_tipo']);
  }

  // ── 5. Costo / precio ──
  // Costo 0 = lote sin costo cargado (ej. carga inicial): no cuenta.
  final conCosto = picks.where((p) => parseDouble(p['costo_unitario']) > 0).toList();
  final cantConCosto = conCosto.fold<double>(0, (a, p) => a + parseDouble(p['cantidad']));
  final costoTotal = conCosto.fold<double>(0, (a, p) => a + parseDouble(p['cantidad']) * parseDouble(p['costo_unitario']));
  final costoUnit = cantConCosto > 0 ? costoTotal / cantConCosto : null;
  final factCant = facturado.fold<double>(0, (a, f) => a + parseDouble(f['cantidad']));
  final factTotal = facturado.fold<double>(0, (a, f) => a + parseDouble(f['total_linea']));
  final precioFact = factCant > 0 ? factTotal / factCant : null;
  final numerosFactura = facturado.map((f) => _txt(f['numero'])).whereType<String>().toSet().toList();
  final precioVenta = precioFact ?? it.precioUnitario;
  final margen = costoUnit != null && costoUnit > 0 && precioVenta > 0 ? (precioVenta - costoUnit) / precioVenta * 100 : null;

  return mostrarHojaBeige(
    context,
    titulo: it.producto,
    subtitulo: [?it.codigo, '${s.tipoNombre ?? 'Subpedido'} #${s.id}'].join(' · '),
    hijos: [
      if (r['activo'] == false || r['compra_externa'] == true) ...[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (r['activo'] == false) const _Etiqueta('Ítem dado de baja', rojoAlerta),
            if (r['compra_externa'] == true) const _Etiqueta('Compra externa', Color(0xFFD97706)),
          ],
        ),
        const SizedBox(height: 10),
      ],

      // 1. Cómo lo pidió el cliente.
      const RotuloBeige('Pedido del cliente'),
      VidrioClaro(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cliProducto ?? it.producto,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Tinta.fuerte, height: 1.2)),
            if (cliProducto != null && cliProducto != it.producto)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('Nuestro producto: ${it.producto}', style: const TextStyle(fontSize: 12, color: Tinta.media)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                _MiniDato(etiqueta: 'Marca', valor: cliMarca ?? '—'),
                const SizedBox(width: 8),
                _MiniDato(etiqueta: 'U. de medida', valor: cliUnidad ?? (unidad.isEmpty ? '—' : unidad)),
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
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.sticky_note_2_outlined, size: 16, color: Color(0xFFB45309)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(obs, style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFF78350F)))),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),

      // 2. Cantidad → pickeado → entregado.
      const RotuloBeige('Cantidades'),
      VidrioClaro(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Cifra(etiqueta: 'Pedido', valor: cant(it.cantidad)),
                const _Flecha(),
                _Cifra(
                  etiqueta: 'Pickeado',
                  valor: cant(pickeado),
                  color: pickeado <= 0 ? Tinta.suave : (pickeado + 0.0001 >= it.cantidad ? verdeOk : const Color(0xFFD97706)),
                ),
                const _Flecha(),
                _Cifra(
                  etiqueta: 'Entregado',
                  valor: entregado == null ? 'Pendiente' : cant(entregado),
                  color: entregado == null ? Tinta.suave : (entregado + 0.0001 >= it.cantidad ? verdeOk : const Color(0xFFD97706)),
                ),
              ],
            ),
            if (rechazado > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Rechazado / devuelto: ${cant(rechazado)}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: rojoAlerta)),
              ),
            if (porProducto.isNotEmpty) ...[
              const Divider(height: 22, color: Tinta.borde),
              const Text('PRODUCTOS PICKEADOS',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Tinta.suave)),
              const SizedBox(height: 6),
              for (final e in porProducto.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Icon(
                        e.key == it.producto ? Icons.check_circle_rounded : Icons.swap_horiz_rounded,
                        size: 16,
                        color: e.key == it.producto ? verdeOk : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                              if (e.key != it.producto)
                                const TextSpan(text: '  reemplazo', style: TextStyle(fontSize: 11, color: Color(0xFFB45309))),
                            ],
                          ),
                          style: const TextStyle(fontSize: 13, color: Tinta.fuerte),
                        ),
                      ),
                      Text(cant(e.value), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),

      // 3. Quién participó en cada etapa.
      const RotuloBeige('Quién participó'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(
          children: [
            _Participante(
              icono: Icons.shopping_basket_outlined,
              etapa: 'Picking',
              personas: pickers.isNotEmpty ? pickers : [?hPicking?.usuario],
              fecha: picks.isNotEmpty ? parseDateOrNull(picks.last['fecha']?.toString()) : hPicking?.fecha,
            ),
            const Divider(height: 1, color: Tinta.borde),
            _Participante(
              icono: Icons.fact_check_outlined,
              etapa: 'Control',
              personas: controladores.isNotEmpty ? controladores : [?hControl?.usuario],
              fecha: control.isNotEmpty ? parseDateOrNull(control.last['fecha']?.toString()) : hControl?.fecha,
              chip: resultadoControl,
            ),
            const Divider(height: 1, color: Tinta.borde),
            _Participante(
              icono: Icons.local_shipping_outlined,
              etapa: 'Carga',
              personas: cargadores.isNotEmpty ? cargadores : [?hCarga?.usuario],
              fecha: carga.isNotEmpty && carga.last['completado_en'] != null
                  ? parseDateOrNull(carga.last['completado_en']?.toString())
                  : hCarga?.fecha,
            ),
            const Divider(height: 1, color: Tinta.borde),
            _Participante(
              icono: Icons.assignment_turned_in_outlined,
              etapa: 'Entrega',
              personas: entregadores,
              fecha: hEntrega?.fecha,
            ),
          ],
        ),
      ),

      // 4. Contenedores.
      const RotuloBeige('Contenedor'),
      if (cajones.isEmpty)
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 4),
          child: Text('No se guardó en un contenedor (suelto o sin pickear)', style: TextStyle(fontSize: 12.5, color: Tinta.suave)),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in cajones.entries)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Tinta.borde),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.inventory_2_outlined, size: 18, color: Tinta.fuerte),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.key, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                        if (c.value != null) Text(c.value!, style: const TextStyle(fontSize: 11, color: Tinta.media)),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),

      // 5. Costo y precio.
      const RotuloBeige('Costo y precio'),
      VidrioClaro(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            _FilaPrecio(
              'Costo del producto',
              costoUnit == null ? 'Sin costo' : s.moneda.formatear(costoUnit),
              detalle: costoUnit == null
                  ? (picks.isEmpty ? 'Se conoce al pickear (costo del lote)' : 'El lote no tiene costo cargado')
                  : 'por $unidad · costo del lote, con IVA',
              apagado: costoUnit == null,
            ),
            const Divider(height: 1, color: Tinta.borde),
            _FilaPrecio('Precio del pedido', s.moneda.formatear(it.precioUnitario), detalle: 'por $unidad · lista de precios'),
            const Divider(height: 1, color: Tinta.borde),
            _FilaPrecio(
              'Precio facturado',
              precioFact == null ? 'Sin facturar' : s.moneda.formatear(precioFact),
              detalle: precioFact == null
                  ? null
                  : [
                      'por $unidad',
                      if (numerosFactura.isNotEmpty) 'Factura ${numerosFactura.join(', ')}',
                    ].join(' · '),
              apagado: precioFact == null,
              color: precioFact == null ? null : verdeOk,
            ),
            if (margen != null) ...[
              const Divider(height: 1, color: Tinta.borde),
              _FilaPrecio(
                'Margen estimado',
                '${formatNumeroPy(margen, maxDecimales: 1)}%',
                detalle: precioFact != null ? 'sobre el precio facturado' : 'sobre el precio del pedido',
                color: margen >= 0 ? verdeOk : rojoAlerta,
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

// ───────────────────────── Helpers ─────────────────────────

Map<String, dynamic> _map(dynamic v) => v is Map<String, dynamic> ? v : const {};

List<Map<String, dynamic>> _lista(dynamic v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

String? _txt(dynamic v) {
  final t = v?.toString().trim();
  return t == null || t.isEmpty ? null : t;
}

// ───────────────────────── Widgets ─────────────────────────

class _MiniDato extends StatelessWidget {
  const _MiniDato({required this.etiqueta, required this.valor});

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

class _Cifra extends StatelessWidget {
  const _Cifra({required this.etiqueta, required this.valor, this.color});

  final String etiqueta;
  final String valor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(etiqueta.toUpperCase(),
              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Tinta.suave)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(valor, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color ?? Tinta.fuerte)),
          ),
        ],
      ),
    );
  }
}

class _Flecha extends StatelessWidget {
  const _Flecha();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 12),
      child: Icon(Icons.arrow_forward_rounded, size: 16, color: Tinta.suave),
    );
  }
}

class _Participante extends StatelessWidget {
  const _Participante({required this.icono, required this.etapa, required this.personas, this.fecha, this.chip});

  final IconData icono;
  final String etapa;
  final List<String> personas;
  final DateTime? fecha;
  final String? chip;

  @override
  Widget build(BuildContext context) {
    final hay = personas.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: hay ? Tinta.fuerte : Tinta.fondoB,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icono, size: 17, color: hay ? Colors.white : Tinta.suave),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etapa.toUpperCase(),
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Tinta.suave)),
                const SizedBox(height: 2),
                if (!hay)
                  const Text('Todavía no', style: TextStyle(fontSize: 13.5, color: Tinta.suave))
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final p in personas)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AvatarCliente(nombre: p, size: 20),
                            const SizedBox(width: 5),
                            Text(p, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                          ],
                        ),
                    ],
                  ),
                if (hay && fecha != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(fFechaHora(fecha), style: const TextStyle(fontSize: 11.5, color: Tinta.suave)),
                  ),
              ],
            ),
          ),
          if (chip != null) EstadoChip(chip!, compacto: true),
        ],
      ),
    );
  }
}

class _FilaPrecio extends StatelessWidget {
  const _FilaPrecio(this.etiqueta, this.valor, {this.detalle, this.apagado = false, this.color});

  final String etiqueta;
  final String valor;
  final String? detalle;
  final bool apagado;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etiqueta, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                if (detalle != null) Text(detalle!, style: const TextStyle(fontSize: 11.5, color: Tinta.suave)),
              ],
            ),
          ),
          Text(
            valor,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: apagado ? Tinta.suave : (color ?? Tinta.fuerte),
            ),
          ),
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, this.color);

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
      child: Text(texto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}
