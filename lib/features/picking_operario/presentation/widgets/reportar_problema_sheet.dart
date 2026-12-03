import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../application/picking_providers.dart';
import '../../data/picking_api.dart';
import '../../domain/picking_models.dart';
import 'cantidad_formatter.dart';
import 'picking_popup.dart';

/// "Reportar problema" de una tarea de picking: el picker llegó a la
/// ubicación y no había nada, había menos, o lo que había está dañado /
/// vencido. Se abre desde el sheet de completar tarea y devuelve el
/// [CompletarTareaResultado] (con `incidencia`) para que quien lo abrió
/// muestre el resumen.
///
/// Del lado del servidor (`reportar_problema_tarea`): se pickea lo que haya
/// en buen estado, se pide un control de stock de la ubicación al
/// responsable del almacén (la existencia queda bloqueada hasta que lo
/// cuenten) y se busca el resto en otras ubicaciones — si aparece, se le
/// crean tareas nuevas a este mismo picker; si no, queda como faltante.
class ReportarProblemaSheet extends ConsumerStatefulWidget {
  const ReportarProblemaSheet({
    super.key,
    required this.tarea,
    required this.idSesion,
    required this.config,
    this.codigoVerificado,
    this.cantidadInicial,
    this.observacionInicial,
  });

  final TareaPicking tarea;
  final int idSesion;
  final PickingConfig? config;

  /// Código ya escaneado en el sheet de completar (si lo hubo) — hace falta
  /// para pickear algo cuando el escaneo de producto es obligatorio.
  final String? codigoVerificado;

  /// Viene de "Confirmar picking" con una cantidad menor a la asignada: el
  /// picker eligió que es por un problema, se precarga lo que ya había tipeado.
  final double? cantidadInicial;
  final String? observacionInicial;

  @override
  ConsumerState<ReportarProblemaSheet> createState() => _ReportarProblemaSheetState();
}

class _ReportarProblemaSheetState extends ConsumerState<ReportarProblemaSheet> {
  MotivoIncidencia? _motivo;
  late final _cantidadController = TextEditingController(
    text: widget.cantidadInicial != null ? fmtCantidad(widget.cantidadInicial!) : '0',
  );
  late final _observacionController = TextEditingController(text: widget.observacionInicial ?? '');
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _cantidadController.dispose();
    _observacionController.dispose();
    super.dispose();
  }

  bool get _pideCantidad => _motivo != null && _motivo != MotivoIncidencia.sinStock;

  bool get _escaneoPendiente =>
      (widget.config?.escaneoProductoObligatorio ?? false) &&
      widget.tarea.codigosBarra.isNotEmpty &&
      widget.codigoVerificado == null;

  Future<void> _enviar() async {
    final tarea = widget.tarea;
    final motivo = _motivo;
    if (motivo == null) {
      setState(() => _error = 'Elegí qué pasó');
      return;
    }
    var cantidad = 0.0;
    if (_pideCantidad) {
      final txt = _cantidadController.text.trim().replaceAll(',', '.');
      final c = txt.isEmpty ? 0.0 : double.tryParse(txt);
      if (c == null || c < 0) {
        setState(() => _error = 'Ingresá una cantidad válida (0 si no pudiste pickear nada)');
        return;
      }
      if (!tarea.unidadPermiteDecimales && c != c.truncateToDouble()) {
        setState(() => _error = 'La unidad ${tarea.unidadNombre} no acepta decimales — ingresá un número entero.');
        return;
      }
      if (c >= tarea.cantidad) {
        setState(
          () => _error = 'Si pudiste pickear todo (${fmtCantidad(tarea.cantidad)}), confirmá el picking normal.',
        );
        return;
      }
      if (c > 0 && _escaneoPendiente) {
        setState(
          () => _error =
              'Este almacén exige escanear el producto para pickearlo. '
              'Volvé, escanealo y reportá de nuevo (o poné 0 si no vas a pickear nada).',
        );
        return;
      }
      cantidad = c;
    }

    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final resultado = await ref
          .read(pickingRepositoryProvider)
          .reportarProblema(
            idStockReservaDetalle: tarea.idStockReservaDetalle,
            payload: ReportarProblemaIn(
              idSesion: widget.idSesion,
              motivo: motivo,
              cantidadEncontrada: cantidad,
              observacion: _observacionController.text,
              codigoBarra: widget.codigoVerificado,
            ),
          );
      ref.invalidate(misTareasProvider);
      if (!mounted) return;
      Navigator.of(context).pop(resultado);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = describeError(e);
        _enviando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tarea = widget.tarea;
    final habilitado = widget.config?.tieneResponsableIncidencias ?? true;

    return PickingPopup(
      titulo: 'Reportar problema',
      ubicacion: tarea.ubicacionCodigo,
      subtitulo: '${tarea.productoNombre} · asignado: ${fmtCantidad(tarea.cantidad)} ${tarea.unidadSimbolo}',
      colorEncabezado: AppColors.erBg,
      colorAcento: AppColors.erTx,
      icono: Icons.report_problem_outlined,
      onCerrar: _enviando ? null : () => Navigator.of(context).pop(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '¿Qué pasó?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sub),
          ),
          const SizedBox(height: 8),
          for (final m in MotivoIncidencia.values) ...[
            _MotivoOpcion(
              motivo: m,
              seleccionado: _motivo == m,
              onTap: _enviando
                  ? null
                  : () => setState(() {
                      _motivo = m;
                      _error = null;
                      if (m == MotivoIncidencia.sinStock) {
                        _cantidadController.text = '0';
                      } else if (_cantidadController.text == '0' && widget.cantidadInicial != null) {
                        _cantidadController.text = fmtCantidad(widget.cantidadInicial!);
                      }
                    }),
            ),
            const SizedBox(height: 8),
          ],
          if (_pideCantidad) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _cantidadController,
              keyboardType: TextInputType.numberWithOptions(decimal: tarea.unidadPermiteDecimales),
              inputFormatters: [CantidadInputFormatter(permiteDecimales: tarea.unidadPermiteDecimales)],
              decoration: InputDecoration(
                labelText: 'Cantidad en buen estado que pickeaste (${tarea.unidadSimbolo})',
                helperText:
                    '0 si no pudiste pickear nada'
                    '${tarea.unidadPermiteDecimales ? '' : ' · solo números enteros'}',
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _observacionController,
            maxLength: 500,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Observación (opcional)'),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
            child: const Text(
              'Se va a pedir un control de stock de esta ubicación y el sistema va a buscar '
              'lo que falta en otra ubicación. Si lo encuentra, te aparece como tarea nueva.',
              style: TextStyle(fontSize: 12, color: AppColors.sub),
            ),
          ),
          if (!habilitado) ...[
            const SizedBox(height: 10),
            const Text(
              'Este almacén no tiene un responsable de incidencias configurado '
              '(Ajustes → Operaciones → Picking). Avisale a tu supervisor.',
              style: TextStyle(fontSize: 13, color: AppColors.erTx),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(fontSize: 13, color: AppColors.erTx)),
          ],
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.erTx),
            onPressed: (_enviando || !habilitado || _motivo == null) ? null : _enviar,
            child: _enviando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Enviar reporte'),
          ),
        ],
      ),
    );
  }
}

class _MotivoOpcion extends StatelessWidget {
  const _MotivoOpcion({required this.motivo, required this.seleccionado, required this.onTap});

  final MotivoIncidencia motivo;
  final bool seleccionado;
  final VoidCallback? onTap;

  IconData get _icono => switch (motivo) {
    MotivoIncidencia.sinStock => Icons.inventory_2_outlined,
    MotivoIncidencia.stockInsuficiente => Icons.remove_circle_outline,
    MotivoIncidencia.danado => Icons.broken_image_outlined,
    MotivoIncidencia.vencido => Icons.event_busy_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionado ? AppColors.erBg : AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: seleccionado ? AppColors.erTx : AppColors.border),
          ),
          child: Row(
            children: [
              Icon(_icono, size: 20, color: seleccionado ? AppColors.erTx : AppColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      motivo.titulo,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
                    ),
                    Text(motivo.descripcion, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              if (seleccionado) const Icon(Icons.check_circle, size: 18, color: AppColors.erTx),
            ],
          ),
        ),
      ),
    );
  }
}
