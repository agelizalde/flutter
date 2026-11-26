import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/barcode_scanner_screen.dart';
import '../../auth/application/auth_controller.dart';
import '../application/expedicion_providers.dart';
import '../domain/expedicion_models.dart';
import 'remision_subpedido_screen.dart';
import 'widgets/devolucion_carga_tile.dart';

/// Checklist de carga de un subpedido `EN_CARGA`: en modo ESCANEO, escanear
/// un cajón (o el código de barra de un producto suelto) descuenta stock al
/// toque; en modo CONTEO, cada línea se cuenta a mano con +/- y el stock se
/// descuenta todo junto recién al "Finalizar carga" (ver
/// `subpedido_expedicion_service.py::completar_carga`).
class ExpedicionDetalleScreen extends ConsumerStatefulWidget {
  const ExpedicionDetalleScreen({super.key, required this.idPedidoSubpedido});

  final int idPedidoSubpedido;

  @override
  ConsumerState<ExpedicionDetalleScreen> createState() => _ExpedicionDetalleScreenState();
}

class _ExpedicionDetalleScreenState extends ConsumerState<ExpedicionDetalleScreen> {
  bool _procesando = false;
  String? _error;

  Future<void> _escanear(DetalleCarga detalle) async {
    final codigo = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
    if (codigo == null || !mounted) return;

    final linea = detalle.matchEscaneo(codigo);
    if (linea == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ese código no corresponde a ningún cajón/producto pendiente de este subpedido.')));
      return;
    }
    await _procesar(() => ref.read(expedicionRepositoryProvider).escanearLinea(widget.idPedidoSubpedido, linea.idLinea));
  }

  /// Producto sin cajón en modo escaneo: tocar la línea permite cargarlo a
  /// mano (sin código de barras, código no registrado, o para no escanear N
  /// veces). Pide la cantidad — por defecto todo lo que falta.
  Future<void> _cargarTocando(LineaCarga linea) async {
    final restante = linea.cantidadObjetivo - linea.cantidadCargada;
    final cantidad = await showDialog<double>(
      context: context,
      builder: (_) => _CantidadSueltaDialog(linea: linea, restante: restante),
    );
    if (cantidad == null || !mounted) return;
    await _procesar(
      () => ref
          .read(expedicionRepositoryProvider)
          .cargarLineaSuelta(widget.idPedidoSubpedido, linea.idLinea, cantidad: cantidad >= restante ? null : cantidad),
    );
  }

  Future<void> _contar(LineaCarga linea, int delta) async {
    await _procesar(() => ref.read(expedicionRepositoryProvider).contarLinea(widget.idPedidoSubpedido, linea.idLinea, delta));
  }

  Future<void> _procesar(Future<void> Function() accion) async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await accion();
      ref.invalidate(detalleCargaProvider(widget.idPedidoSubpedido));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _finalizarCarga() async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref.read(expedicionRepositoryProvider).completarCarga(widget.idPedidoSubpedido);
      if (!mounted) return;
      ref.invalidate(subpedidosEnCargaProvider);
      // Carga terminada → remisión (descargar / imprimir). `result` le avisa
      // a quien abrió esta pantalla que el subpedido ya está EN_ENTREGA.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RemisionSubpedidoScreen(idPedidoSubpedido: widget.idPedidoSubpedido, recienCargado: true),
        ),
        result: 'EN_ENTREGA',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  /// Cambia quiénes cargan (permiso de expedir) — se puede en cualquier
  /// momento mientras dure la carga.
  Future<void> _modificarCargadores(DetalleCarga detalle) async {
    final repo = ref.read(expedicionRepositoryProvider);
    final List<ChoferAsignable> disponibles;
    try {
      disponibles = await repo.cargadores();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
      return;
    }
    if (!mounted) return;
    final elegidos = await showDialog<Set<int>>(
      context: context,
      builder: (_) => _CargadoresDialog(
        disponibles: disponibles,
        iniciales: detalle.cargadores.map((c) => c.idUsuario).toSet(),
      ),
    );
    if (elegidos == null || !mounted) return;
    await _procesar(() => repo.actualizarCargadores(widget.idPedidoSubpedido, elegidos.toList()));
    ref.invalidate(subpedidosEnCargaProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(detalleCargaProvider(widget.idPedidoSubpedido));
    final puedeExpedir =
        ref.watch(authControllerProvider).value?.tienePermiso('pedidos_subpedidos.expedir') ?? false;
    final devoluciones = ref.watch(devolucionesCargaProvider(widget.idPedidoSubpedido)).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Carga de camión')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(describeError(e), style: const TextStyle(color: AppColors.erTx)),
        ),
        data: (detalle) {
          final resumen = detalle.resumen;
          final esEscaneo = detalle.carga.modoCarga == 'ESCANEO';
          // Solo los cargadores asignados pueden cargar (el servidor lo exige).
          final puedoCargar = detalle.asignadoAMi;

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      detalle.subpedido.tituloDisplay,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.text),
                    ),
                    if (detalle.subpedido.codigoPedido != null) ...[
                      const SizedBox(height: 4),
                      Text(detalle.subpedido.codigoPedido!, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                    ],
                    const SizedBox(height: 12),
                    _CargadoresCard(
                      cargadores: detalle.cargadores,
                      asignadoAMi: puedoCargar,
                      onModificar: puedeExpedir && !_procesando ? () => _modificarCargadores(detalle) : null,
                    ),
                    const SizedBox(height: 16),
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: AppColors.erBg, borderRadius: BorderRadius.circular(12)),
                        child: Text(_error!, style: const TextStyle(color: AppColors.erTx, fontSize: 13)),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: resumen.total > 0 ? resumen.cargados / resumen.total : 0,
                              minHeight: 8,
                              backgroundColor: AppColors.soft,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${resumen.pendientes} pend.',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted),
                        ),
                      ],
                    ),
                    if (devoluciones.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'DEVOLUCIONES PENDIENTES',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ventas modificó el pedido — retirá esto del camión y confirmá.',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      const SizedBox(height: 8),
                      ...devoluciones.map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: DevolucionCargaTile(idPedidoSubpedido: widget.idPedidoSubpedido, devolucion: d),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            esEscaneo ? 'CAJONES / PRODUCTOS (ESCANEO)' : 'CAJONES / PRODUCTOS (CONTEO)',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
                          ),
                        ),
                        if (esEscaneo && puedoCargar)
                          TextButton.icon(
                            onPressed: _procesando ? null : () => _escanear(detalle),
                            icon: const Icon(Icons.qr_code_scanner, size: 18),
                            label: const Text('Escanear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ...detalle.lineas.map(
                      (l) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LineaCargaTile(
                          linea: l,
                          modoConteo: !esEscaneo && puedoCargar,
                          procesando: _procesando,
                          onIncrementar: () => _contar(l, 1),
                          onDecrementar: () => _contar(l, -1),
                          onTocar: puedoCargar && esEscaneo && !l.esCajon && !l.completa ? () => _cargarTocando(l) : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: ElevatedButton(
                  onPressed: (_procesando || resumen.pendientes > 0 || !puedoCargar) ? null : _finalizarCarga,
                  child: _procesando
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          !puedoCargar
                              ? 'Solo los cargadores asignados pueden cargar'
                              : resumen.pendientes > 0
                              ? 'Faltan ${resumen.pendientes} línea(s) por cargar'
                              : 'Finalizar carga',
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LineaCargaTile extends StatelessWidget {
  const _LineaCargaTile({
    required this.linea,
    required this.modoConteo,
    required this.procesando,
    required this.onIncrementar,
    required this.onDecrementar,
    this.onTocar,
  });

  final LineaCarga linea;
  final bool modoConteo;
  final bool procesando;
  final VoidCallback onIncrementar;
  final VoidCallback onDecrementar;

  /// Solo en modo ESCANEO para productos sin cajón (carga manual).
  final VoidCallback? onTocar;

  @override
  Widget build(BuildContext context) {
    final listo = linea.completa;
    final tocable = onTocar != null;

    return Material(
      color: listo ? AppColors.okBg : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tocable && !procesando ? onTocar : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle, color: listo ? const Color(0xFF22C55E) : AppColors.accentSoft),
                child: Icon(
                  linea.esCajon ? Icons.all_inbox_outlined : Icons.inventory_2_outlined,
                  size: 18,
                  color: listo ? Colors.white : AppColors.accentDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      linea.etiqueta,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.text),
                    ),
                    if (!linea.esCajon) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${linea.cantidadCargada.toStringAsFixed(0)}/${linea.cantidadObjetivo.toStringAsFixed(0)} ${linea.unidadSimbolo ?? ''}',
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                    if (tocable) ...[
                      const SizedBox(height: 2),
                      Text(
                        linea.cargaManual ? 'Sin código de barras — tocá para cargar' : 'Escaneá o tocá para cargar a mano',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.accentDark),
                      ),
                    ],
                  ],
                ),
              ),
              if (modoConteo && !listo) ...[
                IconButton(
                  onPressed: procesando || linea.cantidadCargada <= 0 ? null : onDecrementar,
                  icon: const Icon(Icons.remove_circle_outline),
                  iconSize: 22,
                ),
                IconButton(onPressed: procesando ? null : onIncrementar, icon: const Icon(Icons.add_circle_outline), iconSize: 22),
              ] else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: listo ? AppColors.okBg : AppColors.waBg, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    listo ? 'Listo' : (tocable ? 'Tocar' : 'Pendiente'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: listo ? AppColors.okTx : AppColors.waTx),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CantidadSueltaDialog extends StatefulWidget {
  const _CantidadSueltaDialog({required this.linea, required this.restante});

  final LineaCarga linea;
  final double restante;

  @override
  State<_CantidadSueltaDialog> createState() => _CantidadSueltaDialogState();
}

class _CantidadSueltaDialogState extends State<_CantidadSueltaDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _fmt(widget.restante));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    final v = double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) {
      setState(() => _error = 'Ingresá una cantidad mayor a 0');
      return;
    }
    if (v > widget.restante) {
      setState(() => _error = 'Máximo ${_fmt(widget.restante)}');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final unidad = widget.linea.unidadSimbolo ?? '';
    return AlertDialog(
      title: Text(widget.linea.etiqueta),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Faltan ${_fmt(widget.restante)} $unidad', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Cantidad a cargar', suffixText: unidad, errorText: _error),
            onSubmitted: (_) => _confirmar(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(onPressed: _confirmar, child: const Text('Cargar')),
      ],
    );
  }
}

/// "Quiénes cargan" + botón Modificar (solo con permiso de expedir).
class _CargadoresCard extends StatelessWidget {
  const _CargadoresCard({required this.cargadores, required this.asignadoAMi, this.onModificar});

  final List<CargadorAsignado> cargadores;
  final bool asignadoAMi;
  final VoidCallback? onModificar;

  @override
  Widget build(BuildContext context) {
    final nombres = cargadores.map((c) => c.nombre).join(', ');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: asignadoAMi ? AppColors.accentSoft : AppColors.waBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.groups_outlined, size: 20, color: asignadoAMi ? AppColors.accentDark : AppColors.waTx),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombres.isEmpty ? 'Cargan: sin asignar' : 'Cargan: $nombres',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                if (!asignadoAMi)
                  const Text(
                    'No estás asignado: solo ellos pueden cargar este camión.',
                    style: TextStyle(fontSize: 12, color: AppColors.waTx),
                  ),
              ],
            ),
          ),
          if (onModificar != null) TextButton(onPressed: onModificar, child: const Text('Modificar')),
        ],
      ),
    );
  }
}

class _CargadoresDialog extends StatefulWidget {
  const _CargadoresDialog({required this.disponibles, required this.iniciales});

  final List<ChoferAsignable> disponibles;
  final Set<int> iniciales;

  @override
  State<_CargadoresDialog> createState() => _CargadoresDialogState();
}

class _CargadoresDialogState extends State<_CargadoresDialog> {
  late final Set<int> _sel = {...widget.iniciales};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Quiénes cargan'),
      content: widget.disponibles.isEmpty
          ? const Text('Nadie tiene el permiso "Cargar camiones" (Ajustes → Permisos).')
          : SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final u in widget.disponibles)
                    FilterChip(
                      label: Text(u.libre || widget.iniciales.contains(u.idUsuario) ? u.nombre : '${u.nombre} · ocupado'),
                      selected: _sel.contains(u.idUsuario),
                      onSelected: (v) => setState(() => v ? _sel.add(u.idUsuario) : _sel.remove(u.idUsuario)),
                    ),
                ],
              ),
            ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ElevatedButton(
          onPressed: _sel.isEmpty ? null : () => Navigator.of(context).pop(_sel),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
