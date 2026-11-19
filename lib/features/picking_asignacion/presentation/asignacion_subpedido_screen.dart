import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart';
import '../../../core/widgets/selector_sheet.dart';
import '../../auth/application/auth_controller.dart';
import '../application/asignacion_providers.dart';
import '../domain/asignacion_models.dart';
import 'asignacion_ayuda.dart';
import 'asignacion_home_screen.dart' show permisoAsignarPickers;

/// Cómo se reparte el trabajo — los dos modos del backend:
/// - equipo  -> AUTOMATICO: zonas con encargado fijo van a su encargado, el
///   resto se reparte (round-robin por zona) entre el equipo elegido.
/// - porZona -> MANUAL: un picker elegido a mano para cada zona.
enum _Modo { equipo, porZona }

/// Pasos 2 y 3 de "Asignar pickers" para un subpedido: elegir el lugar de
/// armado y después quiénes lo arman. Mismo comportamiento que la pestaña
/// "Asignar picking" de la web (`AsignarPickingPanel.jsx`), contra los
/// mismos endpoints.
class AsignacionSubpedidoScreen extends ConsumerStatefulWidget {
  const AsignacionSubpedidoScreen({super.key, required this.idPedidoSubpedido});

  final int idPedidoSubpedido;

  @override
  ConsumerState<AsignacionSubpedidoScreen> createState() => _AsignacionSubpedidoScreenState();
}

class _AsignacionSubpedidoScreenState extends ConsumerState<AsignacionSubpedidoScreen> {
  bool _inicializado = false;
  _Modo _modo = _Modo.equipo;

  /// Modo "Equipo": operarios elegidos para las zonas sin encargado fijo.
  List<PickerDisponible> _equipo = [];

  /// Modo "Por zona": id_zona -> (id_usuario, nombre a mostrar).
  final Map<int, (int, String)> _porZona = {};

  bool _guardando = false;
  String? _error;

  /// Subpedido ya asignado: arranca en modo lectura (quiénes arman, qué zona,
  /// cuántos ítems) y "Editar" pasa al formulario de asignación.
  bool _editando = false;

  int get _id => widget.idPedidoSubpedido;

  void _inicializarDesde(DetalleAsignacion d) {
    if (_inicializado) return;
    _inicializado = true;
    _modo = d.modoAsignacion == 'MANUAL' ? _Modo.porZona : _Modo.equipo;
    // Equipo actual = quienes tienen zonas sin encargado fijo (las de
    // encargado fijo el modo automático las da solo a su encargado).
    final equipo = <int, String>{};
    for (final z in d.zonas) {
      final p = z.pickerVigente;
      if (!z.tieneResponsable && p != null && !z.terminada) equipo[p.$1] = p.$2;
    }
    _equipo = [
      for (final e in equipo.entries) PickerDisponible(idUsuario: e.key, username: e.value, nombreMostrar: null, online: false),
    ];
    _porZona.clear();
    for (final z in d.zonas) {
      final p = z.pickerVigente;
      if (p != null) {
        _porZona[z.idZona] = p;
      } else if (z.tieneResponsable && z.idResponsable != null) {
        _porZona[z.idZona] = (z.idResponsable!, z.usernameResponsable ?? 'Usuario #${z.idResponsable}');
      }
    }
  }

  Future<void> _recargar() async {
    _inicializado = false;
    ref.invalidate(detalleAsignacionProvider(_id));
    ref.invalidate(subpedidosAsignablesProvider);
    await ref.read(detalleAsignacionProvider(_id).future);
  }

  // ── Paso 2: lugar de armado ────────────────────────────────────────────
  Future<void> _elegirUbicacion(DetalleAsignacion d) async {
    final res = await showModalBottomSheet<(int, bool)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _UbicacionSheet(
        cargar: () => ref.read(asignacionPickingApiProvider).ubicacionesArmado(_id),
        actual: d.ubicacionArmado,
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref.read(asignacionPickingApiProvider).setUbicacionArmado(_id, idUbicacion: res.$1, aplicarAPedido: res.$2);
      await _recargar();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  // ── Paso 3: quiénes lo arman ───────────────────────────────────────────
  Future<List<PickerDisponible>> _buscarPickers(String q) async {
    final todos = await ref.read(pickersDisponiblesProvider.future);
    final t = q.toLowerCase();
    if (t.isEmpty) return todos;
    return todos
        .where((p) => p.display.toLowerCase().contains(t) || (p.username ?? '').toLowerCase().contains(t))
        .toList();
  }

  Future<void> _elegirEquipo() async {
    final res = await showModalBottomSheet<List<PickerDisponible>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EquipoSheet(
        cargar: () => ref.read(pickersDisponiblesProvider.future),
        seleccionados: _equipo.map((p) => p.idUsuario).toSet(),
      ),
    );
    if (res != null && mounted) setState(() => _equipo = res);
  }

  Future<void> _elegirPickerZona(ZonaAsignacion z) async {
    final actual = _porZona[z.idZona];
    final elegido = await showSelectorSheet<PickerDisponible>(
      context,
      titulo: 'Picker para ${z.zonaNombre}',
      cargar: _buscarPickers,
      etiqueta: (p) => p.display,
      subtitulo: (p) => p.online ? 'Conectado' : null,
      esIgual: (p) => p.idUsuario == actual?.$1,
      seleccionado: actual == null
          ? null
          : PickerDisponible(idUsuario: actual.$1, username: null, nombreMostrar: actual.$2, online: false),
    );
    if (elegido != null && mounted) {
      setState(() => _porZona[z.idZona] = (elegido.idUsuario, elegido.display));
    }
  }

  Future<void> _guardarAsignacion(DetalleAsignacion d) async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    final api = ref.read(asignacionPickingApiProvider);
    final eraEdicion = d.tieneAsignacion;
    try {
      if (_modo == _Modo.equipo) {
        await api.asignarAutomatico(
          _id,
          idOperarios: _equipo.map((p) => p.idUsuario).toList(),
          reasignar: d.tieneAsignacion,
        );
      } else {
        await api.asignarManual(
          _id,
          pickerPorZona: {for (final z in d.zonas) z.idZona: _porZona[z.idZona]!.$1},
          reasignar: d.tieneAsignacion,
        );
      }
      _editando = false;
      await _recargar();
      final nuevo = await ref.read(detalleAsignacionProvider(_id).future);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !nuevo.asignacionCompleta
                ? 'Asignación guardada (quedan zonas sin picker)'
                : eraEdicion
                    ? 'Asignación actualizada'
                    : 'Pickers asignados',
          ),
        ),
      );
      // Primera asignación completa -> vuelve a la lista; una edición se
      // queda mostrando cómo quedó.
      if (nuevo.asignacionCompleta && !eraEdicion) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Reemplazo rápido de una persona (se tuvo que ir, etc.): todo lo que le
  /// quedaba pendiente pasa al elegido; no cambia el modo ni a los demás.
  Future<void> _reemplazar(int idActual, String nombreActual) async {
    final elegido = await showSelectorSheet<PickerDisponible>(
      context,
      titulo: 'Reemplazar a $nombreActual',
      cargar: (q) async => (await _buscarPickers(q)).where((p) => p.idUsuario != idActual).toList(),
      etiqueta: (p) => p.display,
      subtitulo: (p) => p.online ? 'Conectado' : null,
    );
    if (elegido == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reemplazar picker'),
        content: Text(
          'Lo que le falta pickear a $nombreActual pasa a ${elegido.display}. '
          'Lo que ya pickeó queda como está.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Reemplazar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(asignacionPickingApiProvider)
          .reemplazarPicker(_id, idUsuarioActual: idActual, idUsuarioNuevo: elegido.idUsuario);
      await _recargar();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${elegido.display} sigue con lo de $nombreActual')),
      );
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Subpedido CONFIRMADO: con lugar de armado y equipo ya elegidos, lo pasa
  /// a PICKING (mismo flujo que `PasarAPickingCard` de la web) y enseguida
  /// asigna en modo automático con el equipo — las zonas recién existen
  /// después de pasar a picking, por eso acá no hay modo "Por zona".
  Future<void> _pasarYAsignar() async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    final api = ref.read(asignacionPickingApiProvider);
    var yaPasoAPicking = false;
    try {
      // 1) Ítems sin stock completo -> decisión antes de pasar.
      final disp = await api.disponibilidad(_id);
      final conFaltante = disp.where((i) => i.requiereDecision).toList();
      if (conFaltante.isNotEmpty) {
        if (!mounted) return;
        final decision = await showDialog<String>(
          context: context,
          builder: (_) => _FaltantesDialog(items: conFaltante),
        );
        if (decision == null) return;
        await api.aplicarDecisiones(_id, {for (final i in conFaltante) i.idItem: decision});
      }

      // 2) CONFIRMADO -> PICKING (genera las reservas y las zonas).
      await api.pasarAPicking(_id);
      yaPasoAPicking = true;

      // 3) Asignar con el equipo sobre las zonas recién generadas.
      final d = await api.detalle(_id);
      if (d.zonas.isEmpty) {
        await _recargar();
        if (!mounted) return;
        setState(() => _error = 'El pedido pasó a picking, pero no quedó nada para retirar del depósito.');
        return;
      }
      await api.asignarAutomatico(
        _id,
        idOperarios: _equipo.map((p) => p.idUsuario).toList(),
        reasignar: d.tieneAsignacion,
      );
      await _recargar();
      final nuevo = await ref.read(detalleAsignacionProvider(_id).future);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nuevo.asignacionCompleta
                ? 'Pasó a picking y se asignaron los pickers'
                : 'Pasó a picking (quedan zonas sin picker)',
          ),
        ),
      );
      if (nuevo.asignacionCompleta) Navigator.of(context).pop();
    } catch (e) {
      if (yaPasoAPicking) await _recargar().catchError((_) {});
      if (mounted) {
        setState(() => _error = yaPasoAPicking
            ? 'El pedido pasó a picking, pero no se pudo asignar: ${describeError(e)}'
            : describeError(e));
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).value;
    final puedeAsignar = usuario?.tienePermiso(permisoAsignarPickers) ?? false;
    final async = ref.watch(detalleAsignacionProvider(_id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asignar pickers'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '¿Cómo funciona?',
            onPressed: () => abrirAyudaAsignacion(context),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.erTx)),
          ),
        ),
        data: (d) {
          _inicializarDesde(d);
          // Pasar a picking pide además `pedidos_subpedidos.picking` (y
          // `pedidos.editar` solo si hay ítems con faltante — eso lo
          // valida el backend en el momento).
          final puedePasar = usuario?.tienePermiso('pedidos_subpedidos.picking') ?? false;
          return _contenido(d, puedeAsignar && (!d.esConfirmado || puedePasar), puedePasar);
        },
      ),
    );
  }

  Widget _contenido(DetalleAsignacion d, bool puedeAsignar, bool puedePasar) {
    final tieneUbicacion = d.ubicacionArmado != null;
    final confirmado = d.esConfirmado;
    final sinZonas = d.zonas.isEmpty && !confirmado;
    final requiereEquipo = confirmado || d.zonasSinResponsable.isNotEmpty;
    final listoParaGuardar = confirmado || _modo == _Modo.equipo
        ? (!requiereEquipo || _equipo.isNotEmpty)
        : d.zonas.every((z) => _porZona.containsKey(z.idZona));
    // Ya asignado y sin "Editar": solo se muestra cómo quedó.
    final soloVista = d.tieneAsignacion && !confirmado && !_editando;
    // Con picking empezado se puede editar igual: el backend solo mueve lo
    // pendiente; lo ya pickeado queda a nombre de quien lo pickeó.
    final hayIniciadas = d.zonas.any((z) => z.rowsCompletadas > 0);

    Widget? accionPaso2;
    if (soloVista && puedeAsignar && tieneUbicacion) {
      accionPaso2 = TextButton.icon(
        onPressed: _guardando ? null : () => setState(() => _editando = true),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Editar'),
      );
    } else if (_editando) {
      accionPaso2 = TextButton(
        onPressed: _guardando
            ? null
            : () => setState(() {
                  _editando = false;
                  _error = null;
                  _inicializado = false; // descarta lo tocado
                }),
        child: const Text('Cancelar'),
      );
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _recargar,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                _Encabezado(detalle: d),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  _Aviso(texto: _error!, bg: AppColors.erBg, fg: AppColors.erTx),
                  const SizedBox(height: 14),
                ],
                if (!puedeAsignar) ...[
                  _Aviso(
                    texto: confirmado && !puedePasar
                        ? 'Solo lectura: no tenés permiso para pasar pedidos a picking.'
                        : 'Solo lectura: no tenés permiso para asignar pickers.',
                    bg: AppColors.waBg,
                    fg: AppColors.waTx,
                  ),
                  const SizedBox(height: 14),
                ] else if (confirmado) ...[
                  const _Aviso(
                    texto: 'Pedido confirmado: al terminar, pasa a picking y se reparten las zonas entre el equipo.',
                    bg: AppColors.inBg,
                    fg: AppColors.inTx,
                  ),
                  const SizedBox(height: 14),
                ],
                if (sinZonas)
                  const _Aviso(
                    texto: 'Este subpedido todavía no tiene productos para retirar. '
                        'Verificá que se haya generado la reserva de stock.',
                    bg: AppColors.soft,
                    fg: AppColors.sub,
                  )
                else ...[
                  _Paso(
                    numero: 1,
                    titulo: 'Lugar de armado',
                    completo: tieneUbicacion,
                    child: _LugarArmado(
                      ubicacion: d.ubicacionArmado,
                      habilitado: puedeAsignar && !_guardando,
                      onElegir: () => _elegirUbicacion(d),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Paso(
                    numero: 2,
                    titulo: 'Quiénes lo arman',
                    completo: d.asignacionCompleta,
                    habilitado: tieneUbicacion,
                    accion: accionPaso2,
                    child: !tieneUbicacion
                        ? const Text(
                            'Primero elegí el lugar de armado.',
                            style: TextStyle(fontSize: 13, color: AppColors.muted),
                          )
                        : soloVista
                            ? _AsignacionActual(
                                detalle: d,
                                hayPickeado: hayIniciadas,
                                onReemplazar: puedeAsignar && !_guardando ? _reemplazar : null,
                              )
                            : _quienes(d, puedeAsignar),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (!sinZonas && tieneUbicacion && puedeAsignar && !soloVista)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _guardando || !listoParaGuardar
                      ? null
                      : confirmado
                          ? _pasarYAsignar
                          : () => _guardarAsignacion(d),
                  icon: _guardando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check),
                  label: Text(
                    _guardando
                        ? 'Guardando…'
                        : confirmado
                            ? 'Pasar a picking y asignar'
                            : _editando
                            ? 'Guardar cambios'
                            : _modo == _Modo.equipo
                            ? 'Asignar automáticamente'
                            : 'Guardar asignación',
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _quienes(DetalleAsignacion d, bool puedeAsignar) {
    final habilitado = puedeAsignar && !_guardando;
    // Confirmado: todavía no hay zonas -> solo "Equipo" (automático).
    if (d.esConfirmado) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _seccionEquipo(d, habilitado),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<_Modo>(
          segments: const [
            ButtonSegment(value: _Modo.equipo, label: Text('Equipo'), icon: Icon(Icons.groups_outlined)),
            ButtonSegment(value: _Modo.porZona, label: Text('Por zona'), icon: Icon(Icons.map_outlined)),
          ],
          selected: {_modo},
          onSelectionChanged: habilitado ? (s) => setState(() => _modo = s.first) : null,
        ),
        const SizedBox(height: 12),
        if (_modo == _Modo.equipo) ..._seccionEquipo(d, habilitado),
        const SizedBox(height: 4),
        for (final z in d.zonas)
          _ZonaRow(
            zona: z,
            modo: _modo,
            elegido: _porZona[z.idZona]?.$2,
            // Zona ya pickeada entera: no hay nada que mover.
            onTap: _modo == _Modo.porZona && habilitado && !z.terminada ? () => _elegirPickerZona(z) : null,
          ),
        if (d.zonas.any((z) => z.rowsCompletadas > 0)) ...[
          const SizedBox(height: 8),
          const _Aviso(
            texto: 'El picking ya empezó: solo se reasigna lo que falta pickear. '
                'Lo ya pickeado queda a nombre de quien lo pickeó.',
            bg: AppColors.inBg,
            fg: AppColors.inTx,
          ),
        ],
      ],
    );
  }

  List<Widget> _seccionEquipo(DetalleAsignacion d, bool habilitado) {
    final requiereEquipo = d.esConfirmado || d.zonasSinResponsable.isNotEmpty;
    // Estado "conectado" real de cada uno (el equipo precargado desde la
    // asignación actual no lo trae).
    final onlinePorId = {
      for (final p in ref.watch(pickersDisponiblesProvider).value ?? const <PickerDisponible>[]) p.idUsuario: p.online,
    };
    return [
      Text(
        d.esConfirmado
            ? 'Elegí quiénes van a armar. Al pasar a picking, las zonas con encargado fijo van a su encargado; '
                'el resto se reparte entre el equipo.'
            : requiereEquipo
            ? 'Elegí quiénes van a armar. Las zonas con encargado fijo van a su encargado; '
                'el resto se reparte entre el equipo.'
            : 'Todas las zonas tienen encargado fijo: se asignan solas a su encargado.',
        style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.35),
      ),
      if (requiereEquipo) ...[
        const SizedBox(height: 10),
        if (_equipo.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in _equipo)
                InputChip(
                  label: Text(p.display),
                  avatar: Icon(
                    Icons.circle,
                    size: 10,
                    color: (onlinePorId[p.idUsuario] ?? p.online) ? const Color(0xFF16A34A) : AppColors.faint,
                  ),
                  onDeleted: habilitado ? () => setState(() => _equipo = [..._equipo]..remove(p)) : null,
                ),
            ],
          ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: habilitado ? _elegirEquipo : null,
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text(_equipo.isEmpty ? 'Elegir equipo' : 'Cambiar equipo (${_equipo.length})'),
        ),
      ],
      const SizedBox(height: 10),
    ];
  }
}

// ── Widgets ──────────────────────────────────────────────────────────────

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.detalle});

  final DetalleAsignacion detalle;

  @override
  Widget build(BuildContext context) {
    final d = detalle;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            d.codigoPedido ?? 'Subpedido #${d.idPedidoSubpedido}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.text),
          ),
          if (d.clienteNombre != null) ...[
            const SizedBox(height: 3),
            Text(d.clienteNombre!, style: const TextStyle(fontSize: 14, color: AppColors.sub)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _Dato(icono: Icons.grid_view_outlined, texto: '${d.zonas.length} zona${d.zonas.length == 1 ? '' : 's'}'),
              _Dato(icono: Icons.inventory_2_outlined, texto: '${d.totalRows} ítem${d.totalRows == 1 ? '' : 's'}'),
              if (d.eta != null) _Dato(icono: Icons.schedule, texto: formatFechaHora(d.eta!)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: AppColors.muted),
        const SizedBox(width: 4),
        Text(texto, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ],
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.texto, required this.bg, required this.fg});

  final String texto;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(texto, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.numero,
    required this.titulo,
    required this.completo,
    required this.child,
    this.habilitado = true,
    this.accion,
  });

  final int numero;
  final String titulo;
  final bool completo;
  final bool habilitado;
  final Widget child;

  /// Botón a la derecha del título (p. ej. "Editar").
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: habilitado ? 1 : 0.6,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: completo ? const Color(0xFF16A34A) : AppColors.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: completo
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '$numero',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.accentDark),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                ),
                ?accion,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _LugarArmado extends StatelessWidget {
  const _LugarArmado({required this.ubicacion, required this.habilitado, required this.onElegir});

  final UbicacionArmado? ubicacion;
  final bool habilitado;
  final VoidCallback onElegir;

  @override
  Widget build(BuildContext context) {
    final u = ubicacion;
    if (u == null) {
      return FilledButton.tonalIcon(
        onPressed: habilitado ? onElegir : null,
        icon: const Icon(Icons.place_outlined),
        label: const Text('Elegir lugar de armado'),
      );
    }
    return Row(
      children: [
        const Icon(Icons.place, color: AppColors.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(u.nombre, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
              const SizedBox(height: 2),
              Text(
                u.esDeTodoElPedido ? 'Todo el pedido' : 'Solo este subpedido',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        TextButton(onPressed: habilitado ? onElegir : null, child: const Text('Cambiar')),
      ],
    );
  }
}

/// Vista de solo lectura de una asignación ya hecha: modo arriba y, por
/// cada usuario, sus zonas con la cantidad de ítems. Las zonas que quedaron
/// sin picker van al final en un grupo propio.
class _AsignacionActual extends StatelessWidget {
  const _AsignacionActual({required this.detalle, required this.hayPickeado, required this.onReemplazar});

  final DetalleAsignacion detalle;
  final bool hayPickeado;

  /// null = sin permiso (no se muestra "Reemplazar").
  final void Function(int idUsuario, String nombre)? onReemplazar;

  @override
  Widget build(BuildContext context) {
    final d = detalle;
    final manual = d.modoAsignacion == 'MANUAL';

    // Se agrupa por el picker de cada FILA, no por el "picker de la zona":
    // tras un reemplazo una zona queda mixta (lo pickeado a nombre de A, lo
    // pendiente de B) y el backend devuelve el picker de zona en null.
    // id_usuario -> (id, nombre, id_zona -> porción)
    final porUsuario = <int, (int, String, Map<int, _Porcion>)>{};
    final sinPicker = <int, _Porcion>{};
    for (final z in d.zonas) {
      for (final f in z.filas) {
        final id = f.idUsuario;
        final destino = id == null
            ? sinPicker
            : porUsuario.putIfAbsent(id, () => (id, f.username ?? 'Usuario #$id', <int, _Porcion>{})).$3;
        destino.putIfAbsent(z.idZona, () => _Porcion(zona: z, idUsuario: id)).sumar(f);
      }
    }
    final grupos = porUsuario.values.toList()..sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(20)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(manual ? Icons.map_outlined : Icons.groups_outlined, size: 16, color: AppColors.accentDark),
                  const SizedBox(width: 6),
                  Text(
                    manual ? 'Manual · por zona' : 'Automático · por equipo',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentDark),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Text(
              '${porUsuario.length} persona${porUsuario.length == 1 ? '' : 's'}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final g in grupos)
          _PickerGrupo(
            nombre: g.$2,
            porciones: g.$3.values.toList(),
            onReemplazar: onReemplazar == null ? null : () => onReemplazar!(g.$1, g.$2),
          ),
        if (sinPicker.isNotEmpty) _PickerGrupo(nombre: null, porciones: sinPicker.values.toList(), onReemplazar: null),
        if (hayPickeado && onReemplazar != null) ...[
          const SizedBox(height: 4),
          const _Aviso(
            texto: 'Si alguien se tiene que ir, tocá "Reemplazar": lo que le falta pasa a otra persona '
                'y lo que ya pickeó queda como está.',
            bg: AppColors.inBg,
            fg: AppColors.inTx,
          ),
        ],
      ],
    );
  }
}

/// Lo que una persona tiene de una zona (puede ser solo una parte si la
/// zona quedó repartida tras un reemplazo).
class _Porcion {
  _Porcion({required this.zona, required this.idUsuario});

  final ZonaAsignacion zona;
  final int? idUsuario;
  int total = 0;
  int completadas = 0;

  void sumar(FilaPicking f) {
    total++;
    if (f.completada) completadas++;
  }

  bool get terminada => total > 0 && completadas >= total;
}

/// Un usuario (o "Sin picker" si [nombre] es null) con sus zonas.
class _PickerGrupo extends StatelessWidget {
  const _PickerGrupo({required this.nombre, required this.porciones, required this.onReemplazar});

  final String? nombre;
  final List<_Porcion> porciones;
  final VoidCallback? onReemplazar;

  @override
  Widget build(BuildContext context) {
    final sinPicker = nombre == null;
    final items = porciones.fold<int>(0, (s, p) => s + p.total);
    final pickeados = porciones.fold<int>(0, (s, p) => s + p.completadas);
    final pendientes = items - pickeados;
    final terminado = items > 0 && pendientes <= 0;
    final inicial = sinPicker || nombre!.isEmpty ? '?' : nombre!.characters.first.toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: sinPicker ? AppColors.erBg : AppColors.soft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: sinPicker ? AppColors.erTx : AppColors.accent,
                child: sinPicker
                    ? const Icon(Icons.person_off_outlined, size: 16, color: Colors.white)
                    : Text(inicial, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  nombre ?? 'Sin picker',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sinPicker ? AppColors.erTx : AppColors.text,
                  ),
                ),
              ),
              Text(
                pickeados == 0
                    ? '$items ítem${items == 1 ? '' : 's'}'
                    : terminado
                        ? 'Terminó · $items'
                        : '$pickeados/$items pickeados',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: terminado ? AppColors.okTx : AppColors.sub,
                ),
              ),
            ],
          ),
          if (onReemplazar != null && !sinPicker && !terminado)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onReemplazar,
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('Reemplazar'),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
            ),
          const SizedBox(height: 8),
          for (final p in porciones)
            Padding(
              padding: const EdgeInsets.only(left: 42, top: 4),
              child: Row(
                children: [
                  const Icon(Icons.grid_view_outlined, size: 14, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      p.zona.zonaNombre,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text),
                    ),
                  ),
                  if (p.zona.tieneResponsable && p.idUsuario != null && p.zona.idResponsable == p.idUsuario) ...[
                    const Tooltip(
                      message: 'Encargado fijo de la zona',
                      child: Icon(Icons.verified_user_outlined, size: 14, color: AppColors.muted),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (p.terminada)
                    const Icon(Icons.check_circle, size: 14, color: AppColors.okTx)
                  else if (p.completadas > 0)
                    const Text(
                      'En curso',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.waTx),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    p.completadas > 0 ? '${p.completadas}/${p.total}' : '${p.total} ítem${p.total == 1 ? '' : 's'}',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ZonaRow extends StatelessWidget {
  const _ZonaRow({required this.zona, required this.modo, required this.elegido, required this.onTap});

  final ZonaAsignacion zona;
  final _Modo modo;

  /// Nombre elegido en modo "Por zona" (o precargado del picker actual /
  /// encargado fijo).
  final String? elegido;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = zona;
    final String detalle;
    final Color color;
    if (modo == _Modo.porZona) {
      detalle = elegido ?? 'Elegir picker';
      color = elegido != null ? AppColors.text : AppColors.alertTx;
    } else if (z.pickerVigente != null) {
      detalle = 'Asignado: ${z.pickerVigente!.$2}';
      color = AppColors.okTx;
    } else if (z.tieneResponsable) {
      detalle = 'Encargado fijo: ${z.usernameResponsable ?? '-'}';
      color = AppColors.sub;
    } else {
      detalle = 'Se reparte en el equipo';
      color = AppColors.muted;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              z.zonaNombre,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
                            ),
                          ),
                          if (z.rowsIniciadas > 0) ...[
                            const SizedBox(width: 6),
                            const Text(
                              'En curso',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.waTx),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${z.rowsCount} ítem${z.rowsCount == 1 ? '' : 's'} · ~${z.minutosEstimados} min',
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(detalle, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
                    ],
                  ),
                ),
                if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Antes de pasar a picking: ítems sin stock completo. Devuelve la decisión
/// para todos ellos — 'confirmar' (pickear lo que haya; mismo default que la
/// web) o 'esperar' (quedan esperando reposición) — o null para cancelar.
/// Para decisiones finas por ítem (combinar, compra externa, eliminar) está
/// la web.
class _FaltantesDialog extends StatelessWidget {
  const _FaltantesDialog({required this.items});

  final List<ItemDisponibilidad> items;

  String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hay productos sin stock completo'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.productoNombre, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    Text(
                      i.estado == 'SIN_STOCK'
                          ? 'Sin stock · necesita ${_num(i.necesaria)} ${i.unidad ?? ''}'
                          : 'Hay ${_num(i.puedeCubrir)} de ${_num(i.necesaria)} ${i.unidad ?? ''}',
                      style: TextStyle(
                        fontSize: 13,
                        color: i.estado == 'SIN_STOCK' ? AppColors.erTx : AppColors.waTx,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.end,
      actionsOverflowDirection: VerticalDirection.up,
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.of(context).pop('esperar'), child: const Text('Esperar reposición')),
        FilledButton(onPressed: () => Navigator.of(context).pop('confirmar'), child: const Text('Pickear lo disponible')),
      ],
    );
  }
}

/// Elegir ubicación tipo ARMADO libre + si aplica a todo el pedido.
/// Devuelve `(id_ubicacion, aplicar_a_pedido)`.
class _UbicacionSheet extends StatefulWidget {
  const _UbicacionSheet({required this.cargar, required this.actual});

  final Future<List<UbicacionArmado>> Function() cargar;
  final UbicacionArmado? actual;

  @override
  State<_UbicacionSheet> createState() => _UbicacionSheetState();
}

class _UbicacionSheetState extends State<_UbicacionSheet> {
  late final Future<List<UbicacionArmado>> _future = widget.cargar();
  int? _sel;
  late bool _aplicarAPedido;

  @override
  void initState() {
    super.initState();
    _sel = widget.actual?.idUbicacion;
    // Sin ubicación todavía -> por defecto vale para todo el pedido (los
    // demás subpedidos lo heredan); si ya había una, se respeta su alcance.
    _aplicarAPedido = widget.actual == null || widget.actual!.esDeTodoElPedido;
  }

  @override
  Widget build(BuildContext context) {
    return _SheetMarco(
      titulo: 'Lugar de armado',
      child: FutureBuilder<List<UbicacionArmado>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(describeError(snap.error!), style: const TextStyle(color: AppColors.erTx)),
              ),
            );
          }
          final ubicaciones = snap.data ?? const [];
          return Column(
            children: [
              Expanded(
                child: ubicaciones.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No hay lugares de armado libres en este depósito.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.muted),
                          ),
                        ),
                      )
                    : RadioGroup<int>(
                        groupValue: _sel,
                        onChanged: (v) => setState(() => _sel = v),
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          children: [
                            for (final u in ubicaciones)
                              RadioListTile<int>(
                                value: u.idUbicacion,
                                title: Text(u.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: u.zonaNombre != null ? Text(u.zonaNombre!) : null,
                              ),
                          ],
                        ),
                      ),
              ),
              SwitchListTile(
                value: _aplicarAPedido,
                onChanged: (v) => setState(() => _aplicarAPedido = v),
                title: const Text('Aplicar a todo el pedido', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Los demás subpedidos del pedido se arman en el mismo lugar'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: _sel == null ? null : () => Navigator.of(context).pop((_sel!, _aplicarAPedido)),
                    child: const Text('Guardar lugar'),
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

/// Selección múltiple de pickers (conectados primero). Devuelve la lista
/// elegida, o null si se cierra sin confirmar.
class _EquipoSheet extends StatefulWidget {
  const _EquipoSheet({required this.cargar, required this.seleccionados});

  final Future<List<PickerDisponible>> Function() cargar;
  final Set<int> seleccionados;

  @override
  State<_EquipoSheet> createState() => _EquipoSheetState();
}

class _EquipoSheetState extends State<_EquipoSheet> {
  late final Future<List<PickerDisponible>> _future = widget.cargar();
  late final Set<int> _sel = {...widget.seleccionados};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return _SheetMarco(
      titulo: 'Equipo que arma',
      child: FutureBuilder<List<PickerDisponible>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(describeError(snap.error!), style: const TextStyle(color: AppColors.erTx)),
              ),
            );
          }
          final todos = snap.data ?? const [];
          final t = _q.toLowerCase();
          final visibles = t.isEmpty
              ? todos
              : todos.where((p) => p.display.toLowerCase().contains(t) || (p.username ?? '').toLowerCase().contains(t)).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v.trim()),
                  decoration: const InputDecoration(hintText: 'Buscar...', prefixIcon: Icon(Icons.search)),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: visibles.isEmpty
                    ? const Center(child: Text('Sin pickers disponibles', style: TextStyle(color: AppColors.muted)))
                    : ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        children: [
                          for (final p in visibles)
                            CheckboxListTile(
                              value: _sel.contains(p.idUsuario),
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _sel.add(p.idUsuario);
                                } else {
                                  _sel.remove(p.idUsuario);
                                }
                              }),
                              title: Text(p.display, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(p.online ? 'Conectado' : 'Desconectado'),
                              secondary: Icon(
                                Icons.circle,
                                size: 12,
                                color: p.online ? const Color(0xFF16A34A) : AppColors.faint,
                              ),
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      todos.where((p) => _sel.contains(p.idUsuario)).toList(),
                    ),
                    child: Text(_sel.isEmpty ? 'Listo' : 'Listo (${_sel.length})'),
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

/// Marco común de los bottom sheets del módulo (mismo look que
/// `showSelectorSheet`).
class _SheetMarco extends StatelessWidget {
  const _SheetMarco({required this.titulo, required this.child});

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text)),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
