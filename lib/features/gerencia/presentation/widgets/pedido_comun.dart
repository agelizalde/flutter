import 'package:flutter/material.dart';

import '../../../../core/utils/parsing.dart';
import '../../domain/gerencia_models.dart';
import '../gerencia_ui.dart';
import 'beige.dart';

/// Piezas compartidas por Gerencia · Pedido y Gerencia · Subpedido (estilo
/// beige): etapas, recorrido, datos en grilla, ítems, documentos, historial,
/// menú ⋮ y hojas inferiores.

int? etapaSubpedido(String estado) => switch (estado) {
      'BORRADOR' => 0,
      'CONFIRMADO' => 1,
      'PICKING' || 'EN_PROCESO' => 2,
      'CONTROLADO' => 3,
      'EXPEDIDO' || 'EN_CARGA' => 4,
      'EN_ENTREGA' => 5,
      'ENTREGADO' || 'PEND_CONTROL_GER' || 'PEND_FACTURAR' => 6,
      'FACTURADO' => 7,
      _ => null,
    };

const verdeOk = Color(0xFF16A34A);
const azulAvance = Color(0xFF2563EB);
const rojoAlerta = Color(0xFFBE123C);

String fechaCorta(DateTime d) {
  final dm = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  return d.year == DateTime.now().year ? dm : '$dm/${(d.year % 100).toString().padLeft(2, '0')}';
}

/// Pasa los códigos de estado de un texto a palabras ("EN_ENTREGA → ENTREGADO"
/// → "En entrega → Entregado").
String textoLegible(String t) => t.replaceAllMapped(RegExp(r'\b[A-Z][A-Z_]{3,}\b'), (m) => etiquetaEstado(m[0]!));

/// Dato de la grilla de "datos principales".
class DatoPrincipal {
  const DatoPrincipal({required this.icono, required this.etiqueta, required this.valor, this.detalle, this.color, this.punto});

  final IconData icono;
  final String etiqueta;
  final String valor;
  final String? detalle;
  final Color? color;

  /// Punto de color antes del valor (ej. estado).
  final Color? punto;
}

/// Grilla 2×N de datos principales dentro de una caja de vidrio.
class GrillaDatos extends StatelessWidget {
  const GrillaDatos({super.key, required this.datos});

  final List<DatoPrincipal> datos;

  @override
  Widget build(BuildContext context) {
    final filas = <List<DatoPrincipal>>[];
    for (var i = 0; i < datos.length; i += 2) {
      filas.add(datos.sublist(i, i + 2 > datos.length ? datos.length : i + 2));
    }
    return VidrioClaro(
      radio: 22,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          for (final (fi, fila) in filas.indexed) ...[
            if (fi > 0) const Divider(height: 1, color: Tinta.borde, indent: 10, endIndent: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (ci, d) in fila.indexed) ...[
                    if (ci > 0) const VerticalDivider(width: 1, color: Tinta.borde, indent: 10, endIndent: 10),
                    Expanded(child: _CeldaDato(d: d)),
                  ],
                  if (fila.length == 1) const Expanded(child: SizedBox()),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CeldaDato extends StatelessWidget {
  const _CeldaDato({required this.d});

  final DatoPrincipal d;

  @override
  Widget build(BuildContext context) {
    final c = d.color ?? Tinta.fuerte;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(d.icono, size: 14, color: d.color ?? Tinta.suave),
              const SizedBox(width: 5),
              Text(d.etiqueta.toUpperCase(),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: d.color ?? Tinta.suave)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (d.punto != null) ...[
                Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: d.punto)),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(d.valor,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w800, color: c)),
              ),
            ],
          ),
          if (d.detalle != null && d.detalle!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(d.detalle!,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
            ),
        ],
      ),
    );
  }
}

/// Recorrido horizontal del subpedido: puntos unidos por una línea; cumplidos
/// en marrón oscuro (verde si llegó a facturado).
class RecorridoSubpedido extends StatelessWidget {
  const RecorridoSubpedido({super.key, required this.hitos});

  final List<HitoSubpedido> hitos;

  @override
  Widget build(BuildContext context) {
    final facturado = hitos.isNotEmpty && hitos.last.cumplido;
    final colorOk = facturado ? verdeOk : Tinta.fuerte;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < hitos.length; i++)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: 18,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 2,
                              color: i == 0 ? Colors.transparent : (hitos[i].cumplido ? colorOk : Tinta.borde),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 2,
                              color: i == hitos.length - 1
                                  ? Colors.transparent
                                  : (hitos[i + 1].cumplido ? colorOk : Tinta.borde),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: hitos[i].cumplido ? 15 : 10,
                        height: hitos[i].cumplido ? 15 : 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hitos[i].cumplido ? colorOk : Tinta.fondoA,
                          border: Border.all(color: hitos[i].cumplido ? colorOk : Tinta.borde, width: 2),
                        ),
                        child: hitos[i].cumplido ? const Icon(Icons.check_rounded, size: 9, color: Colors.white) : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    hitos[i].etiqueta,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: hitos[i].cumplido ? FontWeight.w700 : FontWeight.w500,
                      color: hitos[i].cumplido ? Tinta.fuerte : Tinta.suave,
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

/// Fila de ítem del subpedido.
class ItemSubpedidoFila extends StatelessWidget {
  const ItemSubpedidoFila({super.key, required this.it, required this.moneda});

  final PedidoItemLinea it;
  final MonedaFmt moneda;

  @override
  Widget build(BuildContext context) {
    final u = it.unidad ?? '';
    Widget insignia(String t, Color c) => Container(
          margin: const EdgeInsets.only(right: 5, top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(6)),
          child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.producto, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                if (it.productoCliente != null && it.productoCliente != it.producto)
                  Text('Cliente: ${it.productoCliente}', style: const TextStyle(fontSize: 11, color: Tinta.suave)),
                Text('${formatNumeroPy(it.cantidad)} $u × ${moneda.formatear(it.precioUnitario)}',
                    style: const TextStyle(fontSize: 12, color: Tinta.media)),
                if (it.pickeado > 0 || it.facturado > 0)
                  Wrap(
                    children: [
                      if (it.pickeado > 0) insignia('Pickeado ${formatNumeroPy(it.pickeado)}', azulAvance),
                      if (it.facturado > 0) insignia('Facturado ${formatNumeroPy(it.facturado)}', verdeOk),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(moneda.formatear(it.montoLinea), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
        ],
      ),
    );
  }
}

/// Tarjeta de factura / nota de crédito.
class DocumentoVentaCard extends StatelessWidget {
  const DocumentoVentaCard({super.key, required this.doc});

  final DocumentoVenta doc;

  @override
  Widget build(BuildContext context) {
    final esNc = doc.tipo == 'NOTA_CREDITO';
    final color = esNc ? const Color(0xFFD97706) : verdeOk;
    return VidrioClaro(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Icon(esNc ? Icons.undo_rounded : Icons.receipt_long_rounded, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(esNc ? 'Nota de crédito' : etiquetaEstado(doc.tipo),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                Text([doc.numero ?? 'Sin número', fFecha(doc.fecha)].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Tinta.media)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${doc.moneda ?? ''} ${formatNumeroPy(doc.total, maxDecimales: doc.moneda == 'PYG' ? 0 : 2)}'.trim(),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Tinta.fuerte),
              ),
              const SizedBox(height: 4),
              EstadoChip(doc.estado, compacto: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// Línea de tiempo vertical (historial), dentro de una caja de vidrio.
/// Muestra [inicial] eventos y "Ver N más".
class HistorialBeige extends StatefulWidget {
  const HistorialBeige({super.key, required this.eventos, this.inicial = 15, this.conCaja = true});

  final List<EventoHistoria> eventos;
  final int inicial;
  final bool conCaja;

  @override
  State<HistorialBeige> createState() => _HistorialBeigeState();
}

class _HistorialBeigeState extends State<HistorialBeige> {
  bool _todos = false;

  @override
  Widget build(BuildContext context) {
    final visibles = _todos ? widget.eventos : widget.eventos.take(widget.inicial).toList();
    final cuerpo = Column(
      children: [
        for (var i = 0; i < visibles.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 22,
                  child: Column(
                    children: [
                      const SizedBox(height: 3),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == 0 ? Tinta.fuerte : Tinta.fondoA,
                          border: Border.all(color: i == 0 ? Tinta.fuerte : Tinta.suave, width: 2),
                        ),
                      ),
                      if (i < visibles.length - 1) Expanded(child: Container(width: 2, color: Tinta.borde)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(textoLegible(visibles[i].titulo),
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                        if (visibles[i].detalle != null && visibles[i].detalle!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Text(textoLegible(visibles[i].detalle!),
                                style: const TextStyle(fontSize: 12.5, color: Tinta.media)),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          [fFechaHora(visibles[i].fecha), ?visibles[i].usuario].join(' · '),
                          style: const TextStyle(fontSize: 11.5, color: Tinta.suave),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (widget.eventos.length > visibles.length)
          TextButton(
            onPressed: () => setState(() => _todos = true),
            style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
            child: Text('Ver ${widget.eventos.length - visibles.length} eventos más'),
          ),
      ],
    );
    if (!widget.conCaja) return cuerpo;
    return VidrioClaro(padding: const EdgeInsets.fromLTRB(14, 16, 14, 8), child: cuerpo);
  }
}

class VacioBeige extends StatelessWidget {
  const VacioBeige(this.icono, this.texto, {super.key});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(icono, size: 36, color: Tinta.suave),
          const SizedBox(height: 8),
          Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
        ],
      ),
    );
  }
}

/// Botón ⋮ con menú beige. [opciones]: (valor, ícono, texto).
class MenuPuntos extends StatelessWidget {
  const MenuPuntos({super.key, required this.opciones, required this.onSeleccion});

  final List<(String, IconData, String)> opciones;
  final ValueChanged<String> onSeleccion;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Opciones',
      offset: const Offset(0, 46),
      color: Tinta.fondoA,
      elevation: 3,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Tinta.borde)),
      onSelected: onSeleccion,
      itemBuilder: (_) => [
        for (final (valor, icono, texto) in opciones)
          PopupMenuItem(
            value: valor,
            height: 46,
            child: Row(
              children: [
                Icon(icono, size: 19, color: Tinta.fuerte),
                const SizedBox(width: 12),
                Text(texto, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Tinta.fuerte)),
              ],
            ),
          ),
      ],
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.7),
          border: Border.all(color: Tinta.borde),
        ),
        child: const Icon(Icons.more_vert_rounded, size: 20, color: Tinta.fuerte),
      ),
    );
  }
}

/// Hoja inferior beige alta, desplazable, con título y [hijos].
Future<void> mostrarHojaBeige(BuildContext context, {required String titulo, String? subtitulo, required List<Widget> hijos}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => Container(
        decoration: const BoxDecoration(
          color: Tinta.fondoA,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: ListView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + MediaQuery.paddingOf(ctx).bottom),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: Tinta.borde, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text(titulo, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
            if (subtitulo != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitulo, style: const TextStyle(fontSize: 12.5, color: Tinta.media)),
              ),
            const SizedBox(height: 12),
            ...hijos,
          ],
        ),
      ),
    ),
  );
}

/// Fila "etiqueta / valor" para las hojas de detalle técnico.
class FilaTecnica extends StatelessWidget {
  const FilaTecnica(this.etiqueta, this.valor, {super.key});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text(etiqueta, style: const TextStyle(fontSize: 12.5, color: Tinta.media))),
          Expanded(
            child: Text(valor,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
          ),
        ],
      ),
    );
  }
}
