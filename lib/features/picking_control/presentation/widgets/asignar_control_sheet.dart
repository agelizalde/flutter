import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../application/picking_control_providers.dart';
import '../../domain/picking_control_models.dart';

/// Bottom sheet del supervisor para asignar (o reasignar) el control de un
/// subpedido a otro controlador, eligiendo el modo. Devuelve (pop) el nombre
/// del asignado si se guardó, `null` si se canceló.
class AsignarControlSheet extends ConsumerStatefulWidget {
  const AsignarControlSheet({
    super.key,
    required this.idPedidoSubpedido,
    required this.modos,
    required this.reasignar,
    this.idUsuarioActual,
    this.modoActual,
  });

  final int idPedidoSubpedido;
  final List<String> modos;
  final bool reasignar;
  final int? idUsuarioActual;
  final String? modoActual;

  @override
  ConsumerState<AsignarControlSheet> createState() => _AsignarControlSheetState();
}

class _AsignarControlSheetState extends ConsumerState<AsignarControlSheet> {
  static const _labels = {'LISTA': 'Lista', 'CAJON': 'Por cajón', 'PRODUCTO': 'Por producto'};

  late Future<List<ControladorApto>> _future;
  String _filtro = '';
  ControladorApto? _elegido;
  late String? _modo;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _future = ref.read(pickingControlRepositoryProvider).controladores();
    _modo = widget.modos.contains(widget.modoActual)
        ? widget.modoActual
        : (widget.modos.isNotEmpty ? widget.modos.first : null);
  }

  Future<void> _guardar() async {
    final elegido = _elegido;
    final modo = _modo;
    if (elegido == null || modo == null) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref.read(pickingControlRepositoryProvider).asignarControlador(
            widget.idPedidoSubpedido,
            idUsuario: elegido.idUsuario,
            modoControl: modo,
            reasignar: widget.reasignar,
          );
      if (!mounted) return;
      Navigator.of(context).pop(elegido.nombre);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.faint, borderRadius: BorderRadius.circular(999)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.reasignar ? 'Reasignar control' : 'Asignar control',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.text),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'MODO',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: widget.modos
                        .map((m) => ChoiceChip(
                              label: Text(_labels[m] ?? m),
                              selected: _modo == m,
                              onSelected: (_) => setState(() => _modo = m),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar controlador',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _filtro = v.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<ControladorApto>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(describeError(snap.error!), style: const TextStyle(color: AppColors.erTx)),
                      ),
                    );
                  }
                  final lista = (snap.data ?? [])
                      .where((c) => c.idUsuario != widget.idUsuarioActual)
                      .where((c) =>
                          _filtro.isEmpty ||
                          c.nombre.toLowerCase().contains(_filtro) ||
                          (c.username ?? '').toLowerCase().contains(_filtro))
                      .toList();
                  if (lista.isEmpty) {
                    return const Center(
                      child: Text('No hay controladores disponibles', style: TextStyle(color: AppColors.muted)),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: lista.length,
                    itemBuilder: (context, i) {
                      final c = lista[i];
                      final sel = _elegido?.idUsuario == c.idUsuario;
                      return ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        tileColor: sel ? AppColors.accentSoft : null,
                        leading: CircleAvatar(
                          backgroundColor: c.online ? AppColors.okBg : AppColors.soft,
                          child: Icon(Icons.person_outline, color: c.online ? AppColors.okTx : AppColors.muted),
                        ),
                        title: Text(c.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(c.online ? 'En línea' : 'Desconectado', style: const TextStyle(fontSize: 12)),
                        trailing: sel ? const Icon(Icons.check_circle, color: AppColors.accent) : null,
                        onTap: () => setState(() => _elegido = c),
                      );
                    },
                  );
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Text(_error!, style: const TextStyle(color: AppColors.erTx, fontSize: 13)),
              ),
            SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ElevatedButton(
                onPressed: (_guardando || _elegido == null || _modo == null) ? null : _guardar,
                child: _guardando
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_elegido == null ? 'Elegí un controlador' : 'Asignar a ${_elegido!.nombre}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
