import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/descarga/guardar_archivo.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_compras_models.dart';
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/pedido_comun.dart';

/// Hoja "Proceso" de Gerencia · Orden de compra (⋮ → Proceso): las 6 etapas
/// del circuito (Solicitado → Firmado → Recibido → Factura cargada →
/// Asignado a OP → Pagado) en una línea de tiempo vertical. Cada etapa dice
/// quién la hizo y cuándo, y lista lo que la respalda (documento, firma,
/// recepción, factura con su archivo, OP, comprobante de pago). El archivo de
/// la factura se descarga y abre con el visor del sistema.
Future<void> mostrarProcesoOc(BuildContext context, {required int idOc, required String codigo}) {
  return mostrarHojaBeige(context, titulo: 'Proceso', subtitulo: codigo, hijos: [ProcesoOc(idOc: idOc)]);
}

class ProcesoOc extends ConsumerWidget {
  const ProcesoOc({super.key, required this.idOc});

  final int idOc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaOcProcesoProvider(idOc));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
      ),
      error: (e, _) => VidrioClaro(
        child: Column(
          children: [
            Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
            TextButton(
              onPressed: () => ref.invalidate(gerenciaOcProcesoProvider(idOc)),
              style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
      data: (p) {
        final hechas = p.etapas.where((e) => e.estado == 'COMPLETO').length;
        final aplican = p.etapas.where((e) => e.estado != 'NO_APLICA').length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Resumen(hechas: hechas, total: aplican),
            const SizedBox(height: 16),
            for (final (i, e) in p.etapas.indexed)
              _EtapaFila(idOc: idOc, etapa: e, numero: i + 1, ultima: i == p.etapas.length - 1),
          ],
        );
      },
    );
  }
}

// ───────────────────────── Estilo por estado ─────────────────────────

const _ambar = Color(0xFFD97706);

/// Fecha con hora, o solo la fecha si no trae hora (ej. fecha de pago).
String _fecha(DateTime d) => d.hour == 0 && d.minute == 0 && d.second == 0 ? fFecha(d) : fFechaHora(d);

(Color, IconData, String) _estilo(String estado) => switch (estado) {
      'COMPLETO' => (verdeOk, Icons.check_rounded, 'Hecho'),
      'PARCIAL' => (_ambar, Icons.timelapse_rounded, 'Parcial'),
      'NO_APLICA' => (Tinta.suave, Icons.remove_rounded, 'No aplica'),
      _ => (Tinta.suave, Icons.circle_outlined, 'Pendiente'),
    };

class _Resumen extends StatelessWidget {
  const _Resumen({required this.hechas, required this.total});

  final int hechas;
  final int total;

  @override
  Widget build(BuildContext context) {
    final avance = total == 0 ? 0.0 : hechas / total;
    return VidrioClaro(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('$hechas de $total',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: avance >= 1 ? verdeOk : Tinta.fuerte)),
              const SizedBox(width: 8),
              const Expanded(child: Text('etapas completas', style: TextStyle(fontSize: 12.5, color: Tinta.media))),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: avance,
              minHeight: 8,
              backgroundColor: Tinta.borde,
              color: avance >= 1 ? verdeOk : _ambar,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Etapa ─────────────────────────

class _EtapaFila extends StatelessWidget {
  const _EtapaFila({required this.idOc, required this.etapa, required this.numero, required this.ultima});

  final int idOc;
  final OcEtapa etapa;
  final int numero;
  final bool ultima;

  @override
  Widget build(BuildContext context) {
    final (color, icono, etiqueta) = _estilo(etapa.estado);
    final hecho = etapa.estado == 'COMPLETO' || etapa.estado == 'PARCIAL';
    final apagada = etapa.estado == 'PENDIENTE' || etapa.estado == 'NO_APLICA';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Riel: círculo de la etapa + línea hasta la siguiente.
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hecho ? color : Colors.white.withValues(alpha: 0.7),
                    border: Border.all(color: hecho ? color : Tinta.borde, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: etapa.estado == 'PENDIENTE'
                      ? Text('$numero', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Tinta.suave))
                      : Icon(icono, size: 17, color: hecho ? Colors.white : Tinta.suave),
                ),
                if (!ultima)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: etapa.estado == 'COMPLETO' ? verdeOk.withValues(alpha: 0.45) : Tinta.borde,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: ultima ? 0 : 14),
              child: Opacity(
                opacity: apagada ? 0.7 : 1,
                child: VidrioClaro(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(etapa.titulo,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: apagada ? 0.10 : 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(etiqueta, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
                          ),
                        ],
                      ),
                      if (etapa.usuario != null || etapa.fecha != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.person_outline_rounded, size: 15, color: Tinta.media),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                [etapa.usuario ?? 'Usuario no registrado', if (etapa.fecha != null) _fecha(etapa.fecha!)]
                                    .join(' · '),
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Tinta.fuerte),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (etapa.detalle != null) ...[
                        const SizedBox(height: 3),
                        Text(etapa.detalle!, style: const TextStyle(fontSize: 12, color: Tinta.media)),
                      ],
                      if (etapa.respaldos.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        for (final r in etapa.respaldos) ...[
                          _RespaldoTile(idOc: idOc, r: r),
                          const SizedBox(height: 6),
                        ],
                      ] else if (etapa.estado == 'COMPLETO' || etapa.estado == 'PARCIAL') ...[
                        const SizedBox(height: 8),
                        const Text('Sin respaldo cargado', style: TextStyle(fontSize: 11.5, color: _ambar)),
                      ],
                      if (etapa.eventos.length > 1) _Eventos(eventos: etapa.eventos),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Respaldo ─────────────────────────

class _RespaldoTile extends ConsumerStatefulWidget {
  const _RespaldoTile({required this.idOc, required this.r});

  final int idOc;
  final OcRespaldo r;

  @override
  ConsumerState<_RespaldoTile> createState() => _RespaldoTileState();
}

class _RespaldoTileState extends ConsumerState<_RespaldoTile> {
  bool _bajando = false;

  IconData get _icono => switch (widget.r.tipo) {
        'FIRMA' => Icons.draw_outlined,
        'ARCHIVO' => Icons.attach_file_rounded,
        'NOTA' => Icons.sticky_note_2_outlined,
        'LINK' => Icons.link_rounded,
        'COMPROBANTE' => Icons.receipt_outlined,
        _ => Icons.description_outlined,
      };

  Future<void> _tocar() async {
    final r = widget.r;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (r.descargable) {
      setState(() => _bajando = true);
      try {
        final (bytes, mime) = await ref.read(gerenciaApiProvider).facturaArchivo(widget.idOc, r.idFactura!);
        final nombre = r.archivoNombre ?? 'factura_${r.idFactura}';
        final msg = await guardarYAbrirArchivo(bytes, nombre: nombre, mime: mime, subcarpeta: 'facturas_compra');
        messenger?.showSnackBar(SnackBar(content: Text(msg)));
      } catch (e) {
        messenger?.showSnackBar(SnackBar(content: Text(describeError(e))));
      } finally {
        if (mounted) setState(() => _bajando = false);
      }
    } else if (r.url != null) {
      await Clipboard.setData(ClipboardData(text: r.url!));
      messenger?.showSnackBar(const SnackBar(content: Text('Link copiado')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final accionable = r.descargable || r.url != null;
    return Material(
      color: Tinta.fondoB.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: accionable && !_bajando ? _tocar : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              Icon(_icono, size: 17, color: r.descargable ? azulAvance : Tinta.fuerte),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                    if (r.detalle != null)
                      Text(r.detalle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                    if (r.url != null)
                      Text(r.url!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: azulAvance)),
                  ],
                ),
              ),
              if (r.monto != null) ...[
                const SizedBox(width: 6),
                Text(r.moneda.formatear(r.monto!),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
              ],
              if (r.descargable) ...[
                const SizedBox(width: 6),
                _bajando
                    ? const SizedBox(width: 18, height: 18, child: CupertinoActivityIndicator(radius: 8, color: Tinta.media))
                    : const Icon(Icons.download_rounded, size: 18, color: azulAvance),
              ] else if (r.url != null) ...[
                const SizedBox(width: 6),
                const Icon(Icons.copy_rounded, size: 16, color: Tinta.suave),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Movimientos de la etapa ─────────────────────────

class _Eventos extends StatefulWidget {
  const _Eventos({required this.eventos});

  final List<OcEventoProceso> eventos;

  @override
  State<_Eventos> createState() => _EventosState();
}

class _EventosState extends State<_Eventos> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        InkWell(
          onTap: () => setState(() => _abierto = !_abierto),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_abierto ? 'Ocultar movimientos' : 'Ver ${widget.eventos.length} movimientos',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: azulAvance)),
                Icon(_abierto ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: azulAvance),
              ],
            ),
          ),
        ),
        if (_abierto)
          for (final e in widget.eventos)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 6, right: 8),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Tinta.suave),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.titulo, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                        Text([?e.usuario, if (e.fecha != null) _fecha(e.fecha!)].join(' · '),
                            style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                        if (e.detalle != null)
                          Text(e.detalle!, style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: Tinta.media)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
