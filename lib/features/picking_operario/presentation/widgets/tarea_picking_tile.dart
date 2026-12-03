import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/widgets/barcode_scanner_screen.dart';
import '../../application/picking_providers.dart';
import '../../domain/picking_models.dart';
import 'cantidad_formatter.dart';
import 'devolver_item_sheet.dart';
import 'modificar_cantidad_sheet.dart';
import 'picking_colores.dart';
import 'picking_popup.dart';
import 'reportar_problema_sheet.dart';

String _fmtCantidad(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// Tile de una tarea de picking. Las pendientes son tocables y abren el
/// popup de completar (`PickingPopup`, ventana centrada — antes era un
/// bottom sheet; se cambió a pedido del usuario para que sea más claro).
///
/// El menú de tres puntos con "Modificar cantidad"/"Cancelar tarea" (acciones
/// de supervisor) que vivía acá se sacó de esta pantalla a pedido explícito
/// (2026-09-12) — "Modificar cantidad" sigue siendo alcanzable desde dentro
/// de `_CompletarTareaSheet` cuando la cantidad ingresada supera lo
/// reservado (`_abrirModificarCantidad`, más abajo), pero "Cancelar tarea"
/// (`CancelarTareaSheet`) quedó sin ningún punto de entrada en la app — la
/// config `permite_cancelar_tarea`/`cancelar_requiere_supervisor` de Ajustes
/// -> Operaciones -> Picking no tiene efecto hasta que se le busque un lugar
/// nuevo.
class TareaPickingTile extends ConsumerWidget {
  const TareaPickingTile({
    super.key,
    required this.tarea,
    required this.idSesion,
    required this.idPedidoSubpedido,
    this.destacada = false,
  });

  final TareaPicking tarea;
  final int idSesion;
  final int idPedidoSubpedido;

  /// Primera pendiente de la lista: se marca "SIGUIENTE" con borde de color
  /// para que el operario sepa a dónde ir sin leer toda la lista.
  final bool destacada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = tarea.completada;
    final cancelled = tarea.cancelada;
    final config = ref.watch(pickingConfigProvider(idPedidoSubpedido)).value;
    // No depende de que el almacén pickee con contenedor: se resuelve
    // directo del `id_picking_item` de la tarea (ver `puede_devolver` en
    // `get_mis_tareas`, backend), así que también funciona con
    // `usa_contenedor=false`.
    final puedeDevolverAhora = done &&
        tarea.idPickingItem != null &&
        tarea.puedeDevolver &&
        (config?.permiteDevolverItem ?? true);
    final u = tarea.unidadSimbolo;

    // Pensado para depósito: tarjetas altas, ubicación y cantidad grandes
    // (se leen a un brazo de distancia), toda la tarjeta es tocable.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: done
            ? PickingColores.pastel
            : cancelled
                ? AppColors.erBg
                : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: destacada ? PickingColores.fuerte : Colors.transparent,
          width: 2,
        ),
        boxShadow: done
            ? null
            : [BoxShadow(color: PickingColores.fuerte.withValues(alpha: 0.10), blurRadius: 14, offset: const Offset(0, 5))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: (done || cancelled) ? null : () => _abrirCompletar(context, config),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (destacada) ...[
                  const Text(
                    'SIGUIENTE',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: PickingColores.fuerte,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _Tilde(hecha: done, cancelada: cancelled),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _PildoraUbicacion(codigo: tarea.ubicacionCodigo, apagada: done || cancelled),
                          const SizedBox(height: 6),
                          Text(
                            tarea.productoNombre,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              height: 1.2,
                              color: done ? PickingColores.oscuro : AppColors.ink,
                            ),
                          ),
                          if (tarea.pickingPorPeso) ...[
                            const SizedBox(height: 2),
                            const Text('⚖ Pesable', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _CajaCantidad(
                      cantidad: done && tarea.cantidadPickeada != null ? tarea.cantidadPickeada! : tarea.cantidad,
                      unidad: u,
                      hecha: done,
                    ),
                  ],
                ),
                if (done) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.check_circle, size: 16, color: PickingColores.oscuro),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Pickeado'
                          '${tarea.cantidadPickeada != null && tarea.cantidadPickeada! < tarea.cantidad ? ' ${_fmtCantidad(tarea.cantidadPickeada!)} de ${_fmtCantidad(tarea.cantidad)} $u' : ''}'
                          '${tarea.contenedorIdentificador != null ? ' · cajón ${tarea.contenedorIdentificador}' : ''}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: PickingColores.oscuro),
                        ),
                      ),
                      if (puedeDevolverAhora)
                        OutlinedButton.icon(
                          onPressed: () => _devolver(context, ref),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PickingColores.oscuro,
                            side: const BorderSide(color: PickingColores.fuerte),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: const Size(0, 40),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.undo, size: 18),
                          label: const Text('Devolver', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                    ],
                  ),
                  if ((tarea.observacion ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(Icons.sticky_note_2_outlined, size: 15, color: AppColors.muted),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            tarea.observacion!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: AppColors.sub),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _devolver(BuildContext context, WidgetRef ref) async {
    final resultado = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DevolverItemSheet(
        idPickingItem: tarea.idPickingItem!,
        productoNombre: tarea.productoNombre,
        cantidadPickeada: tarea.cantidadPickeada!,
        unidadSimbolo: tarea.unidadSimbolo,
      ),
    );
    if (resultado == true) {
      ref.invalidate(misTareasProvider);
    }
  }

  Future<void> _abrirCompletar(BuildContext context, PickingConfig? config) async {
    final resultado = await PickingPopup.mostrar<CompletarTareaResultado>(
      context,
      (context) => _CompletarTareaSheet(tarea: tarea, idSesion: idSesion, config: config),
    );
    if (resultado?.incidencia != null && context.mounted) {
      await _mostrarResumenIncidencia(context, resultado!.incidencia!);
      return;
    }
    final ajusteDiferencia = resultado?.ajusteStockDiferencia;
    if (ajusteDiferencia != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '⚖ Se ajustó el stock automáticamente (+${_fmtCantidad(ajusteDiferencia)}) '
            'por la diferencia de peso.',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  Future<void> _mostrarResumenIncidencia(BuildContext context, IncidenciaPicking inc) {
    final u = tarea.unidadSimbolo;
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reporte enviado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (inc.cantidadEncontrada > 0)
              _LineaResumen(
                icono: Icons.check_circle_outline,
                color: AppColors.okTx,
                texto: 'Pickeaste ${fmtCantidad(inc.cantidadEncontrada)} $u.',
              ),
            if (inc.tareasNuevas.isNotEmpty)
              _LineaResumen(
                icono: Icons.alt_route,
                color: AppColors.accentDark,
                texto: 'Se encontró ${fmtCantidad(inc.cantidadReasignada)} $u en otra ubicación — '
                    'tenés ${inc.tareasNuevas.length == 1 ? 'una tarea nueva' : '${inc.tareasNuevas.length} tareas nuevas'}:\n'
                    '${inc.tareasNuevas.map((t) => '• ${t.ubicacionCodigo}${t.zonaNombre != null ? ' (${t.zonaNombre})' : ''}: ${fmtCantidad(t.cantidad)} $u').join('\n')}',
              ),
            if (inc.cantidadFaltante > 0)
              _LineaResumen(
                icono: Icons.warning_amber_rounded,
                color: AppColors.waTx,
                texto: 'Faltan ${fmtCantidad(inc.cantidadFaltante)} $u: no hay stock en otra ubicación. '
                    'Queda como faltante del pedido.',
              ),
            _LineaResumen(
              icono: Icons.fact_check_outlined,
              color: AppColors.muted,
              texto: 'Se pidió un control de stock de ${inc.ubicacionCodigo ?? 'la ubicación'} '
                  '(#${inc.idSolicitudAjuste}).',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Entendido')),
        ],
      ),
    );
  }
}

class _LineaResumen extends StatelessWidget {
  const _LineaResumen({required this.icono, required this.color, required this.texto});

  final IconData icono;
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(fontSize: 13.5, color: AppColors.text))),
        ],
      ),
    );
  }
}

class _CompletarTareaSheet extends ConsumerStatefulWidget {
  const _CompletarTareaSheet({required this.tarea, required this.idSesion, required this.config});

  final TareaPicking tarea;
  final int idSesion;

  /// `null` mientras `pickingConfigProvider` todavía no resolvió — en ese
  /// caso se asumen los defaults (pickeo parcial permitido, sin tope de
  /// pesaje) y el backend sigue validando igual si algo no encaja.
  final PickingConfig? config;

  @override
  ConsumerState<_CompletarTareaSheet> createState() => _CompletarTareaSheetState();
}

class _CompletarTareaSheetState extends ConsumerState<_CompletarTareaSheet> {
  late final _cantidadController = TextEditingController(text: _fmtCantidad(widget.tarea.cantidad));
  final _observacionController = TextEditingController();

  /// El campo de observación arranca oculto — se despliega con el botoncito
  /// "Agregar observación" solo si el picker quiere dejar una nota.
  bool _mostrarObservacion = false;
  bool _confirmando = false;
  String? _error;

  /// Código de barras que matcheó contra `tarea.codigosBarra` — una vez
  /// seteado, recién ahí se muestra el paso de cantidad (ver
  /// `_mostrarPasoEscaneo` en `build`). `null` también significa "no
  /// escaneó todavía" mientras el paso de escaneo sigue en pantalla.
  String? _codigoVerificado;
  String? _errorEscaneo;

  /// El operario tocó "Continuar sin escanear" — solo posible si
  /// `escaneoProductoObligatorio` está apagado (el botón ni se muestra si
  /// está prendido).
  bool _saltarEscaneo = false;

  @override
  void dispose() {
    _cantidadController.dispose();
    _observacionController.dispose();
    super.dispose();
  }

  Future<void> _escanear() async {
    final codigo = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (codigo == null || !mounted) return;
    final normalizado = codigo.trim();
    if (widget.tarea.codigosBarra.contains(normalizado)) {
      setState(() {
        _codigoVerificado = normalizado;
        _errorEscaneo = null;
      });
    } else {
      setState(() => _errorEscaneo = 'Ese código no corresponde a "${widget.tarea.productoNombre}" — probá de nuevo.');
    }
  }

  Future<void> _abrirModificarCantidad() async {
    final config = widget.config;
    if (config == null) return;
    final cambio = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ModificarCantidadSheet(tarea: widget.tarea, config: config),
    );
    if (cambio == true && mounted) {
      // La tarea que este sheet tiene en memoria quedó con la cantidad
      // vieja — se cierra para que el operario la vuelva a abrir con el
      // valor ya actualizado desde `misTareasProvider` (invalidado por
      // `ModificarCantidadSheet`), en vez de arrastrar acá un segundo
      // estado desincronizado.
      Navigator.of(context).pop();
    }
  }

  Future<void> _reportarProblema({double? cantidadInicial}) async {
    final resultado = await PickingPopup.mostrar<CompletarTareaResultado>(
      context,
      (context) => ReportarProblemaSheet(
        tarea: widget.tarea,
        idSesion: widget.idSesion,
        config: widget.config,
        codigoVerificado: _codigoVerificado,
        cantidadInicial: cantidadInicial,
        observacionInicial: _mostrarObservacion ? _observacionController.text : null,
      ),
    );
    if (resultado != null && mounted) {
      Navigator.of(context).pop(resultado);
    }
  }

  Future<void> _confirmar() async {
    final cantidad = double.tryParse(_cantidadController.text.replaceAll(',', '.'));
    if (cantidad == 0 && !widget.tarea.pickingPorPeso) {
      // No pickeó nada: no es un pickeo, es un problema — directo al reporte.
      await _reportarProblema(cantidadInicial: 0);
      return;
    }
    if (cantidad == null || cantidad <= 0) {
      setState(() => _error = 'Ingresá una cantidad válida');
      return;
    }
    if (!widget.tarea.unidadPermiteDecimales && cantidad != cantidad.truncateToDouble()) {
      setState(() => _error = 'La unidad ${widget.tarea.unidadNombre} no acepta decimales — ingresá un número entero.');
      return;
    }
    if (!widget.tarea.pickingPorPeso && cantidad > widget.tarea.cantidad) {
      setState(() => _error = 'Supera lo reservado (${_fmtCantidad(widget.tarea.cantidad)}) — pedile a un '
          'supervisor que modifique la cantidad primero');
      return;
    }
    if (!widget.tarea.pickingPorPeso && cantidad < widget.tarea.cantidad) {
      // Pickea menos de lo asignado sin haber reportado un problema: se
      // pregunta por qué. Los pesables no entran acá (el peso real siempre
      // varía un poco y no es un faltante).
      final motivo = await _preguntarMotivoMenos(cantidad);
      if (!mounted || motivo == null) return;
      if (motivo == _MotivoMenos.problema) {
        await _reportarProblema(cantidadInicial: cantidad);
        return;
      }
      // _MotivoMenos.despues: pickeo parcial común — el resto queda como
      // tarea en la misma ubicación (solo si el almacén lo permite).
    }

    setState(() {
      _confirmando = true;
      _error = null;
    });
    try {
      final resultado = await ref.read(pickingRepositoryProvider).completarTarea(
        idStockReservaDetalle: widget.tarea.idStockReservaDetalle,
        idSesion: widget.idSesion,
        cantidadPickeada: cantidad,
        codigoBarra: _codigoVerificado,
        observacion: _mostrarObservacion ? _observacionController.text : null,
      );
      ref.invalidate(misTareasProvider);
      if (!mounted) return;
      Navigator.of(context).pop(resultado);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = describeError(e);
        _confirmando = false;
      });
    }
  }

  Future<_MotivoMenos?> _preguntarMotivoMenos(double cantidad) {
    final tarea = widget.tarea;
    final u = tarea.unidadSimbolo;
    final permiteParcial = widget.config?.permitePickeoParcial != false;
    final falta = tarea.cantidad - cantidad;
    return showDialog<_MotivoMenos>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Estás pickeando menos'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Vas a pickear ${_fmtCantidad(cantidad)} de ${_fmtCantidad(tarea.cantidad)} $u '
              '(faltan ${_fmtCantidad(falta)} $u). ¿Por qué?',
            ),
            const SizedBox(height: 14),
            _OpcionMenos(
              icono: Icons.report_problem_outlined,
              color: AppColors.erTx,
              titulo: 'No hay suficiente, o está dañado / vencido',
              subtitulo: 'Se reporta el problema y se busca el resto en otra ubicación.',
              onTap: () => Navigator.of(context).pop(_MotivoMenos.problema),
            ),
            const SizedBox(height: 8),
            _OpcionMenos(
              icono: Icons.replay,
              color: AppColors.accentDark,
              titulo: 'Hay stock, traigo el resto después',
              subtitulo: permiteParcial
                  ? 'El resto (${_fmtCantidad(falta)} $u) queda como tarea en esta misma ubicación.'
                  : 'Este almacén no permite pickeo parcial: pickeá todo junto.',
              onTap: permiteParcial ? () => Navigator.of(context).pop(_MotivoMenos.despues) : null,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Volver a la cantidad'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tarea = widget.tarea;
    final cantidadIngresada = double.tryParse(_cantidadController.text.replaceAll(',', '.'));
    final esParcial = cantidadIngresada != null && cantidadIngresada > 0 && cantidadIngresada < tarea.cantidad;
    final excedeReservado =
        !tarea.pickingPorPeso && cantidadIngresada != null && cantidadIngresada > tarea.cantidad;
    final puedeModificarDesdeAca = excedeReservado && (widget.config?.permiteModificarCantidad ?? false);

    // "Escaneo de producto" (Ajustes -> Operaciones -> Picking -> APP -
    // Picking): solo aplica si el producto tiene algún código activo
    // cargado — si no tiene ninguno, no hay nada que escanear y el sheet se
    // comporta exactamente igual que si la config estuviera apagada.
    final ofreceEscaneo = (widget.config?.escaneoProductoHabilitado ?? false) && tarea.codigosBarra.isNotEmpty;
    final escaneoObligatorio = widget.config?.escaneoProductoObligatorio ?? false;
    final mostrarPasoEscaneo = ofreceEscaneo && _codigoVerificado == null && !_saltarEscaneo;

    final u = tarea.unidadSimbolo;

    return PickingPopup(
      titulo: tarea.productoNombre,
      ubicacion: tarea.ubicacionCodigo,
      subtitulo: tarea.productoCodigo.isNotEmpty ? 'Código ${tarea.productoCodigo}' : null,
      onCerrar: _confirmando ? null : () => Navigator.of(context).pop(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Lo que hay que llevar, bien grande ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Text(
                  'TENÉS QUE LLEVAR',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.muted, letterSpacing: 1),
                ),
                const Spacer(),
                Text(
                  _fmtCantidad(tarea.cantidad),
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.text),
                ),
                const SizedBox(width: 6),
                Text(u, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.sub)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (mostrarPasoEscaneo) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  const Icon(Icons.qr_code_scanner, size: 40, color: AppColors.accent),
                  const SizedBox(height: 10),
                  const Text(
                    'Escaneá el producto',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Confirmá que es el producto correcto antes de cargar la cantidad.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: AppColors.sub),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _escanear,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Escanear código de barras'),
                    ),
                  ),
                ],
              ),
            ),
            if (_errorEscaneo != null) ...[
              const SizedBox(height: 10),
              Text(_errorEscaneo!, style: const TextStyle(fontSize: 13, color: AppColors.erTx)),
            ],
            if (!escaneoObligatorio) ...[
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _saltarEscaneo = true),
                  child: const Text('Continuar sin escanear'),
                ),
              ),
            ],
          ] else ...[
            if (_codigoVerificado != null) ...[
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(999)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 14, color: AppColors.okTx),
                      SizedBox(width: 4),
                      Text('Producto verificado',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.okTx)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              tarea.pickingPorPeso ? '¿Cuánto pesó? ($u)' : '¿Cuánto pickeaste? ($u)',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sub),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _BotonPaso(icono: Icons.remove, onTap: _confirmando ? null : () => _sumar(-1)),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _cantidadController,
                    autofocus: tarea.pickingPorPeso,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.numberWithOptions(decimal: tarea.unidadPermiteDecimales),
                    inputFormatters: [CantidadInputFormatter(permiteDecimales: tarea.unidadPermiteDecimales)],
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.text),
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _BotonPaso(icono: Icons.add, onTap: _confirmando ? null : () => _sumar(1)),
              ],
            ),
            if (!tarea.unidadPermiteDecimales) ...[
              const SizedBox(height: 4),
              const Text(
                'Solo números enteros',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ],
            if (tarea.pickingPorPeso) ...[
              const SizedBox(height: 8),
              Text(
                widget.config?.ajusteAutomaticoPesoHabilitado == false
                    ? '⚖ Producto pesable: no puede superar el stock registrado en el sistema para este almacén.'
                    : '⚖ Producto pesable: podés ingresar cualquier peso real, puede diferir de lo pedido.',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
            if (esParcial && widget.config?.permitePickeoParcial != false) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: AppColors.waBg, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  'Es menos de lo que tenés que llevar: faltan '
                  '${_fmtCantidad(tarea.cantidad - cantidadIngresada)} $u.',
                  style: const TextStyle(fontSize: 12, color: AppColors.waTx, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (!_mostrarObservacion)
              Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _mostrarObservacion = true),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  icon: const Icon(Icons.add_comment_outlined, size: 16),
                  label: const Text('Agregar observación'),
                ),
              )
            else
              TextField(
                controller: _observacionController,
                autofocus: true,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Observación (opcional)',
                  suffixIcon: IconButton(
                    tooltip: 'Quitar observación',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _observacionController.clear();
                      _mostrarObservacion = false;
                    }),
                  ),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.erBg, borderRadius: BorderRadius.circular(10)),
                child: Text(_error!, style: const TextStyle(fontSize: 13, color: AppColors.erTx)),
              ),
              if (puedeModificarDesdeAca) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _abrirModificarCantidad,
                  child: const Text('Pedir modificación de cantidad'),
                ),
              ],
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _confirmando ? null : _confirmar,
                icon: _confirmando
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _confirmando ? 'Confirmando…' : 'Confirmar picking',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              onPressed: _confirmando ? null : _reportarProblema,
              style: TextButton.styleFrom(foregroundColor: AppColors.erTx),
              icon: const Icon(Icons.report_problem_outlined, size: 18),
              label: const Text('No pude pickear todo · Reportar problema'),
            ),
          ),
        ],
      ),
    );
  }

  /// Botones − / + : suman o restan 1 (sin bajar de 0).
  void _sumar(int delta) {
    final actual = double.tryParse(_cantidadController.text.replaceAll(',', '.')) ?? 0;
    final nuevo = (actual + delta).clamp(0, double.infinity).toDouble();
    setState(() {
      _cantidadController.text = _fmtCantidad(nuevo);
      _error = null;
    });
  }
}

class _BotonPaso extends StatelessWidget {
  const _BotonPaso({required this.icono, required this.onTap});

  final IconData icono;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PickingColores.pastel,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(icono, color: PickingColores.oscuro, size: 26),
        ),
      ),
    );
  }
}

enum _MotivoMenos { problema, despues }

class _OpcionMenos extends StatelessWidget {
  const _OpcionMenos({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
  });

  final IconData icono;
  final Color color;
  final String titulo;
  final String subtitulo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap != null ? 1 : 0.5,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icono, size: 20, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text)),
                      const SizedBox(height: 2),
                      Text(subtitulo, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Círculo de estado: vacío mientras está pendiente, tilde (con rebote)
/// cuando queda pickeada — igual que en la ayuda "?".
class _Tilde extends StatelessWidget {
  const _Tilde({required this.hecha, required this.cancelada});

  final bool hecha;
  final bool cancelada;

  @override
  Widget build(BuildContext context) {
    final color = cancelada ? AppColors.erTx : PickingColores.fuerte;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 550),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
        child: child,
      ),
      child: Container(
        key: ValueKey('$hecha$cancelada'),
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hecha || cancelada ? color : Colors.transparent,
          border: Border.all(color: hecha || cancelada ? color : AppColors.borderStrong, width: 2.5),
        ),
        child: hecha
            ? const Icon(Icons.check, size: 20, color: Colors.white)
            : cancelada
                ? const Icon(Icons.close, size: 18, color: Colors.white)
                : null,
      ),
    );
  }
}

/// Código de ubicación bien visible: es lo primero que busca el operario.
class _PildoraUbicacion extends StatelessWidget {
  const _PildoraUbicacion({required this.codigo, required this.apagada});

  final String codigo;
  final bool apagada;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: apagada ? Colors.white : PickingColores.oscuro,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on, size: 15, color: apagada ? PickingColores.oscuro : Colors.white),
          const SizedBox(width: 3),
          Text(
            codigo,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
              color: apagada ? PickingColores.oscuro : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cantidad a llevar (o pickeada), grande a la derecha de la tarjeta.
class _CajaCantidad extends StatelessWidget {
  const _CajaCantidad({required this.cantidad, required this.unidad, required this.hecha});

  final double cantidad;
  final String unidad;
  final bool hecha;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      constraints: const BoxConstraints(minWidth: 64),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: hecha ? PickingColores.fuerte : PickingColores.pastel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _fmtCantidad(cantidad),
            style: TextStyle(
              fontSize: 24,
              height: 1.0,
              fontWeight: FontWeight.w900,
              color: hecha ? Colors.white : PickingColores.oscuro,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            unidad,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: hecha ? Colors.white : PickingColores.oscuro,
            ),
          ),
        ],
      ),
    );
  }
}
