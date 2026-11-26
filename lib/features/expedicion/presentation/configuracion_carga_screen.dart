import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/picker_field.dart';
import '../../../core/widgets/selector_sheet.dart';
import '../../pedidos/application/pedidos_providers.dart';
import '../../pedidos/domain/pedido_models.dart';
import '../application/expedicion_providers.dart';
import '../domain/expedicion_models.dart';

/// "Configuración de carga" — se abre desde "Cargar camión" en
/// `SubpedidoItemsScreen` cuando el subpedido quedó CONTROLADO. Es la misma
/// asignación que hace la web en `PreparaEntregaPanel.jsx` (móvil, lugar de
/// entrega, choferes y modo de carga) contra el mismo endpoint
/// (`POST /pedidos/subpedidos/{id}/expedicion/confirmar`), respetando la
/// config de Ajustes → Operaciones → Carga del almacén.
///
/// Devuelve por `pop` el estado nuevo del subpedido (`EN_CARGA` si quedó un
/// checklist de carga armado, `EN_ENTREGA` si no hacía falta), o null si se
/// canceló.
class ConfiguracionCargaScreen extends ConsumerStatefulWidget {
  const ConfiguracionCargaScreen({super.key, required this.idPedidoSubpedido});

  final int idPedidoSubpedido;

  @override
  ConsumerState<ConfiguracionCargaScreen> createState() => _ConfiguracionCargaScreenState();
}

class _ConfiguracionCargaScreenState extends ConsumerState<ConfiguracionCargaScreen> {
  bool _cargando = true;
  String? _errorCarga;

  CargaConfig _config = const CargaConfig();
  List<ChoferAsignable> _choferes = const [];
  List<ChoferAsignable> _cargadores = const [];

  String _metodo = 'PROPIO';
  VehiculoEntregaSimple? _vehiculo;
  LugarEntregaSimple? _lugar;
  final Set<int> _responsables = {};
  final Set<int> _cargadoresSel = {};
  String _modoCarga = 'ESCANEO';
  final _transportadoraCtrl = TextEditingController();
  final _guiaCtrl = TextEditingController();

  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _transportadoraCtrl.dispose();
    _guiaCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    final repo = ref.read(expedicionRepositoryProvider);
    try {
      final resultados = await Future.wait([
        repo.cargaConfig(widget.idPedidoSubpedido),
        repo.entregaActual(widget.idPedidoSubpedido),
        repo.choferes(),
        repo.cargadores(),
      ]);
      if (!mounted) return;
      final config = resultados[0] as CargaConfig;
      final actual = resultados[1] as ExpedicionEntregaActual;
      final choferes = resultados[2] as List<ChoferAsignable>;
      final cargadores = resultados[3] as List<ChoferAsignable>;
      final metodos = config.metodosDisponibles;

      setState(() {
        _config = config;
        _choferes = choferes;
        _cargadores = cargadores;
        _metodo = metodos.contains(actual.metodoEntrega)
            ? actual.metodoEntrega!
            : (metodos.contains('PROPIO') ? 'PROPIO' : (metodos.isNotEmpty ? metodos.first : 'PROPIO'));
        if (actual.idLugar != null) {
          _lugar = LugarEntregaSimple(idLugar: actual.idLugar!, nombre: actual.lugarNombre ?? 'Lugar #${actual.idLugar}');
        }
        if (actual.idVehiculo != null) {
          _vehiculo = VehiculoEntregaSimple(
            idVehiculo: actual.idVehiculo!,
            nombre: actual.vehiculoNombre ?? 'Móvil #${actual.idVehiculo}',
            patente: actual.vehiculoPatente,
          );
        }
        _responsables
          ..clear()
          ..addAll(actual.idsResponsables);
        _transportadoraCtrl.text = actual.transportadoraNombre ?? '';
        _guiaCtrl.text = actual.transportadoraGuia ?? '';
        if (!config.modoEscaneoHabilitado && config.modoConteoHabilitado) _modoCarga = 'CONTEO';
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarga = describeError(e);
        _cargando = false;
      });
    }
  }

  bool get _esRetiro => _metodo == 'RETIRO_ALMACEN';
  bool get _esPropio => _metodo == 'PROPIO';

  /// Mismo criterio que `puedeConfirmar` de la web; devuelve el motivo si
  /// falta algo, null si se puede confirmar.
  String? get _faltante {
    if (!_config.asignacionHabilitada || _esRetiro) return null;
    if (_esPropio && _config.permiteAsignarVehiculo && _vehiculo == null) return 'Elegí qué móvil se va a utilizar.';
    if (_lugar == null) return 'Elegí dónde se va a entregar.';
    if (_esPropio && _config.permiteAsignarChofer && _responsables.isEmpty) return 'Elegí quién maneja el móvil (chofer).';
    if (_metodo == 'TERCERIZADO' && _transportadoraCtrl.text.trim().isEmpty) return 'Ingresá la transportadora.';
    if (_config.cargaHabilitada && _cargadoresSel.isEmpty) return 'Elegí quiénes van a cargar el camión.';
    return null;
  }

  Future<void> _confirmar({bool forzarCierrePickings = false}) async {
    final faltante = _faltante;
    if (faltante != null) {
      setState(() => _error = faltante);
      return;
    }

    final Map<String, dynamic> payload;
    final String nuevoEstado;
    if (!_config.asignacionHabilitada) {
      payload = {'forzar_cierre_pickings': forzarCierrePickings};
      nuevoEstado = 'EN_ENTREGA';
    } else if (_esRetiro) {
      payload = {'metodo_entrega': _metodo, 'forzar_cierre_pickings': forzarCierrePickings};
      nuevoEstado = 'EN_ENTREGA';
    } else {
      payload = {
        'metodo_entrega': _metodo,
        'id_lugar_entrega': _lugar!.idLugar,
        if (_esPropio && _config.permiteAsignarVehiculo) 'id_vehiculo_entrega': _vehiculo!.idVehiculo,
        if (_esPropio && _config.permiteAsignarChofer) 'id_usuarios_responsables': _responsables.toList(),
        if (!_esPropio) 'transportadora_nombre': _transportadoraCtrl.text.trim(),
        if (!_esPropio && _guiaCtrl.text.trim().isNotEmpty) 'transportadora_guia': _guiaCtrl.text.trim(),
        if (_config.cargaHabilitada) 'modo_carga': _modoCarga,
        if (_config.cargaHabilitada) 'id_usuarios_cargadores': _cargadoresSel.toList(),
        'forzar_cierre_pickings': forzarCierrePickings,
      };
      nuevoEstado = _config.cargaHabilitada ? 'EN_CARGA' : 'EN_ENTREGA';
    }

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref.read(expedicionRepositoryProvider).confirmarExpedicion(widget.idPedidoSubpedido, payload);
      if (!mounted) return;
      ref.invalidate(subpedidosEnCargaProvider);
      Navigator.of(context).pop(nuevoEstado);
    } catch (e) {
      if (!mounted) return;
      final pendiente = _pickingPendiente(e);
      if (!forzarCierrePickings && pendiente != null) {
        setState(() => _guardando = false);
        final cerrar = await _preguntarCierrePickings(pendiente);
        if (cerrar == true && mounted) await _confirmar(forzarCierrePickings: true);
        return;
      }
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// 409 `PICKING_PENDIENTE` del backend (`_resolver_pickings_pendientes`):
  /// devuelve el mensaje si es ese caso, null si es otro error.
  String? _pickingPendiente(Object e) {
    if (e is! DioException) return null;
    final data = e.response?.data;
    if (data is! Map) return null;
    final detail = data['detail'];
    if (detail is Map && detail['code'] == 'PICKING_PENDIENTE') {
      return (detail['message'] as String?) ?? 'Este subpedido todavía tiene picking pendiente.';
    }
    return null;
  }

  Future<bool?> _preguntarCierrePickings(String mensaje) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Todavía hay picking pendiente'),
        content: Text(mensaje),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Esperar')),
          ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Cerrar pickings')),
        ],
      ),
    );
  }

  Future<void> _elegirVehiculo() async {
    final repo = ref.read(pedidosRepositoryProvider);
    final elegido = await showSelectorSheet<VehiculoEntregaSimple>(
      context,
      titulo: 'Elegir móvil',
      cargar: (q) => repo.vehiculosListar(q: q),
      etiqueta: (v) => v.nombre,
      subtitulo: (v) => v.patente,
      seleccionado: _vehiculo,
      esIgual: (v) => v.idVehiculo == _vehiculo?.idVehiculo,
    );
    if (elegido != null) setState(() => _vehiculo = elegido);
  }

  Future<void> _elegirLugar() async {
    final repo = ref.read(pedidosRepositoryProvider);
    final elegido = await showSelectorSheet<LugarEntregaSimple>(
      context,
      titulo: 'Lugar de entrega',
      cargar: (q) => repo.lugaresEntregaListar(q: q),
      etiqueta: (l) => l.nombre,
      seleccionado: _lugar,
      esIgual: (l) => l.idLugar == _lugar?.idLugar,
    );
    if (elegido != null) setState(() => _lugar = elegido);
  }

  static String _etiquetaVehiculo(VehiculoEntregaSimple v) =>
      v.patente != null && v.patente!.isNotEmpty ? '${v.nombre} (${v.patente})' : v.nombre;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración de carga')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _errorCarga != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_errorCarga!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.erTx)),
                    const SizedBox(height: 12),
                    TextButton(onPressed: _cargarDatos, child: const Text('Reintentar')),
                  ],
                ),
              ),
            )
          : _buildFormulario(),
      bottomNavigationBar: _cargando || _errorCarga != null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ElevatedButton.icon(
                onPressed: _guardando ? null : () => _confirmar(),
                icon: _guardando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.local_shipping_outlined, size: 20),
                label: Text(
                  _guardando
                      ? 'Confirmando...'
                      : (!_config.asignacionHabilitada
                            ? 'Pasar a entrega'
                            : _esRetiro
                            ? 'Confirmar retiro en almacén'
                            : _config.cargaHabilitada
                            ? 'Comenzar carga'
                            : 'Confirmar y pasar a entrega'),
                ),
              ),
            ),
    );
  }

  Widget _buildFormulario() {
    final metodos = _config.metodosDisponibles;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (_error != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.erBg, borderRadius: BorderRadius.circular(12)),
            child: Text(_error!, style: const TextStyle(color: AppColors.erTx, fontSize: 13)),
          ),
          const SizedBox(height: 16),
        ],
        if (!_config.asignacionHabilitada)
          const _Aviso(
            'La asignación de carga está deshabilitada (Ajustes → Operaciones → Carga). Al confirmar, el '
            'subpedido pasa directo a entrega y el stock se descuenta al confirmar la entrega real.',
          )
        else ...[
          if (metodos.length > 1) ...[
            const _Titulo('Cómo se entrega'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in metodos)
                  ChoiceChip(
                    label: Text(switch (m) {
                      'RETIRO_ALMACEN' => 'Retiro en almacén',
                      'TERCERIZADO' => 'Tercerizado',
                      _ => 'Reparto propio',
                    }),
                    selected: _metodo == m,
                    onSelected: (_) => setState(() {
                      _metodo = m;
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          if (_esRetiro)
            const _Aviso(
              'El cliente lo retira en el almacén: sin móvil ni lugar de entrega. Al confirmar se descuenta '
              'el stock y el subpedido pasa directo a entrega, sin checklist de carga.',
            )
          else ...[
            // 1. Móvil
            if (_esPropio && _config.permiteAsignarVehiculo) ...[
              const _Titulo('1. Qué móvil se va a utilizar'),
              PickerField(
                label: 'Móvil *',
                value: _vehiculo != null ? _etiquetaVehiculo(_vehiculo!) : null,
                placeholder: 'Elegir móvil',
                onTap: _elegirVehiculo,
              ),
              const SizedBox(height: 20),
            ],
            if (!_esPropio) ...[
              const _Titulo('1. Transportadora'),
              TextField(
                controller: _transportadoraCtrl,
                decoration: const InputDecoration(labelText: 'Transportadora *', hintText: 'Nombre de la empresa'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _guiaCtrl,
                decoration: const InputDecoration(labelText: 'Guía (opcional)', hintText: 'Número de guía/remito'),
              ),
              const SizedBox(height: 20),
            ],
            // 2. Lugar de entrega
            const _Titulo('2. Dónde se va a entregar'),
            PickerField(
              label: 'Lugar de entrega *',
              value: _lugar?.nombre,
              placeholder: 'Elegir lugar',
              onTap: _elegirLugar,
            ),
            const SizedBox(height: 20),
            // 3. Chofer (maneja y entrega)
            if (_esPropio && _config.permiteAsignarChofer) ...[
              const _Titulo('3. Quién maneja (chofer)'),
              if (_choferes.isEmpty)
                const _Aviso('No hay usuarios con rol Chofer. Se crean en Ajustes → Permisos.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in _choferes)
                      FilterChip(
                        label: Text(c.libre ? c.nombre : '${c.nombre} · ocupado'),
                        selected: _responsables.contains(c.idUsuario),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _responsables.add(c.idUsuario);
                          } else {
                            _responsables.remove(c.idUsuario);
                          }
                          _error = null;
                        }),
                      ),
                  ],
                ),
              const SizedBox(height: 20),
            ],
            // 4. Quiénes cargan (solo ellos pueden cargar)
            if (_config.cargaHabilitada) ...[
              const _Titulo('4. Quiénes van a cargar'),
              if (_cargadores.isEmpty)
                const _Aviso('Nadie tiene el permiso "Cargar camiones" (Ajustes → Permisos).')
              else
                _SelectorUsuarios(
                  usuarios: _cargadores,
                  seleccionados: _cargadoresSel,
                  onCambio: () => setState(() => _error = null),
                ),
              const SizedBox(height: 6),
              const Text(
                'Solo ellos van a poder cargar este camión. Se puede cambiar después.',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 20),
            ],
            // 5. Modo de carga
            if (_config.cargaHabilitada) ...[
              const _Titulo('5. Modo de carga del camión'),
              if (_config.modoEscaneoHabilitado)
                _ModoCargaOpcion(
                  titulo: 'Escaneo por cajón',
                  detalle: 'Se escanea cada cajón y el stock se descuenta a medida que se carga.',
                  icono: Icons.qr_code_scanner,
                  seleccionado: _modoCarga == 'ESCANEO',
                  onTap: () => setState(() => _modoCarga = 'ESCANEO'),
                ),
              if (_config.modoEscaneoHabilitado && _config.modoConteoHabilitado) const SizedBox(height: 10),
              if (_config.modoConteoHabilitado)
                _ModoCargaOpcion(
                  titulo: 'Conteo manual',
                  detalle: 'Se cuenta cada línea con +/- y el stock se descuenta todo junto al finalizar.',
                  icono: Icons.checklist,
                  seleccionado: _modoCarga == 'CONTEO',
                  onTap: () => setState(() => _modoCarga = 'CONTEO'),
                ),
            ] else
              const _Aviso(
                'El checklist de carga está deshabilitado (Ajustes → Operaciones → Carga): al confirmar se '
                'descuenta el stock y el subpedido pasa directo a entrega.',
              ),
          ],
        ],
      ],
    );
  }
}

/// Chips de selección múltiple de usuarios (cargadores).
class _SelectorUsuarios extends StatefulWidget {
  const _SelectorUsuarios({required this.usuarios, required this.seleccionados, required this.onCambio});

  final List<ChoferAsignable> usuarios;
  final Set<int> seleccionados;
  final VoidCallback onCambio;

  @override
  State<_SelectorUsuarios> createState() => _SelectorUsuariosState();
}

class _SelectorUsuariosState extends State<_SelectorUsuarios> {
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final u in widget.usuarios)
          FilterChip(
            label: Text(u.libre ? u.nombre : '${u.nombre} · ocupado'),
            selected: widget.seleccionados.contains(u.idUsuario),
            onSelected: (sel) {
              setState(() {
                if (sel) {
                  widget.seleccionados.add(u.idUsuario);
                } else {
                  widget.seleccionados.remove(u.idUsuario);
                }
              });
              widget.onCambio();
            },
          ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto.toUpperCase(),
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
      child: Text(texto, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
    );
  }
}

class _ModoCargaOpcion extends StatelessWidget {
  const _ModoCargaOpcion({
    required this.titulo,
    required this.detalle,
    required this.icono,
    required this.seleccionado,
    required this.onTap,
  });

  final String titulo;
  final String detalle;
  final IconData icono;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionado ? AppColors.accentSoft : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: seleccionado ? AppColors.accent : AppColors.border, width: seleccionado ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(icono, color: seleccionado ? AppColors.accentDark : AppColors.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.text)),
                    const SizedBox(height: 2),
                    Text(detalle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              Icon(
                seleccionado ? Icons.radio_button_checked : Icons.radio_button_off,
                color: seleccionado ? AppColors.accent : AppColors.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
