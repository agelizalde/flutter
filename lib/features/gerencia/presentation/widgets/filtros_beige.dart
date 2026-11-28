import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_models.dart';
import '../gerencia_ui.dart';
import 'beige.dart';

/// Filtros estilo beige compartidos por las listas de Gerencia (Pedidos,
/// Presupuestos…): buscador, menú ⋮ de filtros, pastillas, selector de
/// cliente, hojas inferiores y los selectores de fecha/opción.

/// Calendario "desde / hasta" con los colores beige. Devuelve null si se
/// cancela.
Future<DateTimeRange?> elegirRangoBeige(BuildContext context, {DateTimeRange? inicial, required String titulo}) {
  final hoy = DateTime.now();
  return showDateRangePicker(
    context: context,
    firstDate: DateTime(2020),
    lastDate: DateTime(hoy.year, hoy.month, hoy.day),
    initialDateRange: inicial,
    helpText: titulo,
    saveText: 'Aplicar',
    cancelText: 'Cancelar',
    fieldStartLabelText: 'Desde',
    fieldEndLabelText: 'Hasta',
    builder: (context, child) => Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: Tinta.fondoA,
        colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: Tinta.fuerte,
              onPrimary: Colors.white,
              surface: Tinta.fondoA,
              onSurface: Tinta.fuerte,
              onSurfaceVariant: Tinta.media,
              secondaryContainer: Tinta.borde,
              outlineVariant: Tinta.borde,
            ),
        datePickerTheme: const DatePickerThemeData(
          backgroundColor: Tinta.fondoA,
          surfaceTintColor: Colors.transparent,
          headerBackgroundColor: Tinta.fondoA,
          headerForegroundColor: Tinta.fuerte,
          rangePickerBackgroundColor: Tinta.fondoA,
          rangePickerHeaderBackgroundColor: Tinta.fondoA,
          rangePickerHeaderForegroundColor: Tinta.fuerte,
          rangePickerSurfaceTintColor: Colors.transparent,
          rangeSelectionBackgroundColor: Tinta.borde,
          dividerColor: Tinta.borde,
          todayForegroundColor: WidgetStatePropertyAll(Tinta.fuerte),
        ),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Tinta.fuerte)),
      ),
      child: child!,
    ),
  );
}

/// Hoja para elegir una opción (ej. estado). Devuelve el valor elegido, ''
/// si eligió [todas], o null si se cerró sin elegir.
Future<String?> elegirOpcionBeige(
  BuildContext context, {
  required String titulo,
  String? subtitulo,
  required List<(String, String)> opciones,
  required String? seleccion,
  String todas = 'Todos',
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => HojaBeige(
      titulo: titulo,
      subtitulo: subtitulo,
      cuerpo: Column(
        children: [
          for (final (valor, label) in [(null, todas), ...opciones])
            OpcionHoja(
              titulo: label,
              punto: valor == null ? null : colorEstado(valor).$2,
              elegido: valor == seleccion,
              onTap: () => Navigator.of(ctx).pop(valor ?? ''),
            ),
        ],
      ),
    ),
  );
}

/// "01/11" si es del año actual, "01/11/25" si no.
String fechaPastilla(DateTime d) {
  final dm = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  return d.year == DateTime.now().year ? dm : '$dm/${(d.year % 100).toString().padLeft(2, '0')}';
}

class BuscadorBeige extends StatefulWidget {
  const BuscadorBeige({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<BuscadorBeige> createState() => BuscadorBeigeState();
}

class BuscadorBeigeState extends State<BuscadorBeige> {
  final _ctrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: Tinta.borde),
    );
    return TextField(
      controller: _ctrl,
      onChanged: (v) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v.trim()));
        setState(() {});
      },
      style: const TextStyle(color: Tinta.fuerte, fontSize: 14),
      cursorColor: Tinta.fuerte,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: const TextStyle(color: Tinta.suave, fontSize: 13.5),
        prefixIcon: const Icon(Icons.search_rounded, color: Tinta.suave, size: 20),
        suffixIcon: _ctrl.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, color: Tinta.suave, size: 18),
                onPressed: () {
                  _ctrl.clear();
                  _debounce?.cancel();
                  widget.onChanged('');
                  setState(() {});
                },
              ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.7),
        enabledBorder: borde,
        border: borde,
        focusedBorder: borde.copyWith(borderSide: const BorderSide(color: Tinta.media, width: 1.3)),
      ),
    );
  }
}

/// Botón ⋮ de la cabecera con el menú de filtros.
class MenuFiltros extends StatelessWidget {
  const MenuFiltros({super.key, required this.hayFiltros, required this.onFechas, required this.onEstado, required this.onLimpiar});

  final bool hayFiltros;
  final VoidCallback onFechas;
  final VoidCallback onEstado;
  final VoidCallback onLimpiar;

  @override
  Widget build(BuildContext context) {
    PopupMenuItem<String> item(String valor, IconData icono, String texto, {bool habilitado = true}) => PopupMenuItem(
          value: valor,
          enabled: habilitado,
          height: 46,
          child: Row(
            children: [
              Icon(icono, size: 19, color: habilitado ? Tinta.fuerte : Tinta.suave),
              const SizedBox(width: 12),
              Text(texto,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: habilitado ? Tinta.fuerte : Tinta.suave)),
            ],
          ),
        );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        PopupMenuButton<String>(
          tooltip: 'Filtros',
          offset: const Offset(0, 46),
          color: Tinta.fondoA,
          elevation: 3,
          shadowColor: Colors.black12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Tinta.borde),
          ),
          onSelected: (v) => switch (v) {
            'fechas' => onFechas(),
            'estado' => onEstado(),
            'limpiar' => onLimpiar(),
            _ => null,
          },
          itemBuilder: (_) => [
            item('fechas', Icons.date_range_rounded, 'Fecha desde / hasta'),
            item('estado', Icons.flag_rounded, 'Estado'),
            PopupMenuItem(
              enabled: false,
              height: 46,
              child: Row(
                children: [
                  const Icon(Icons.insights_rounded, size: 19, color: Tinta.suave),
                  const SizedBox(width: 12),
                  const Text('Estadísticas', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Tinta.suave)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFFDE7C8), borderRadius: BorderRadius.circular(999)),
                    child: const Text('Próximamente',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFB45309))),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(height: 8),
            item('limpiar', Icons.filter_alt_off_rounded, 'Limpiar filtros', habilitado: hayFiltros),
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
        ),
        // Punto que avisa que hay filtros aplicados.
        if (hayFiltros)
          Positioned(
            top: -1,
            right: -1,
            child: IgnorePointer(
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFD97706),
                  border: Border.all(color: Tinta.fondoA, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Pastilla de filtro siempre visible: vacía muestra [etiqueta] con borde;
/// aplicada muestra el [valor] en oscuro con una ✕ para quitarlo.
class FiltroPastilla extends StatelessWidget {
  const FiltroPastilla({super.key, 
    required this.icono,
    required this.etiqueta,
    required this.valor,
    required this.onTap,
    required this.onQuitar,
  });

  final IconData icono;
  final String etiqueta;
  final String? valor;
  final VoidCallback onTap;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final activo = valor != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Material(
        color: activo ? Tinta.fuerte : Colors.white.withValues(alpha: 0.6),
        shape: StadiumBorder(side: BorderSide(color: activo ? Tinta.fuerte : Tinta.borde)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 8, activo ? 6 : 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icono, size: 15, color: activo ? Colors.white70 : Tinta.media),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    valor ?? etiqueta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: activo ? Colors.white : Tinta.media),
                  ),
                ),
                if (activo) ...[
                  const SizedBox(width: 4),
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onQuitar,
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.close_rounded, size: 16, color: Colors.white70),
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 2),
                  const Icon(Icons.expand_more_rounded, size: 16, color: Tinta.suave),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hoja con buscador de clientes (los que más pedidos tienen primero).
class SelectorCliente extends ConsumerStatefulWidget {
  const SelectorCliente({super.key, this.seleccionado});

  final ClienteFiltro? seleccionado;

  @override
  ConsumerState<SelectorCliente> createState() => SelectorClienteState();
}

class SelectorClienteState extends ConsumerState<SelectorCliente> {
  List<ClienteFiltro>? _items;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _buscar('');
  }

  Future<void> _buscar(String q) async {
    final token = ++_token;
    try {
      final items = await ref.read(gerenciaApiProvider).clientes(q: q);
      if (!mounted || token != _token) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = describeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaBeige(
      titulo: 'Cliente',
      subtitulo: 'Elegí un cliente; después vas a poder filtrar por su sucursal.',
      cabecera: BuscadorBeige(hint: 'Buscar cliente', onChanged: _buscar),
      cuerpo: _error != null
          ? Text(_error!, style: const TextStyle(color: Tinta.media))
          : _items == null
              ? const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator(color: Tinta.media))
              : _items!.isEmpty
                  ? const Padding(padding: EdgeInsets.all(24), child: Text('Sin resultados', style: TextStyle(color: Tinta.media)))
                  : Column(
                      children: [
                        for (final c in _items!)
                          OpcionHoja(
                            titulo: c.nombre,
                            detalle: '${c.pedidos} pedido${c.pedidos == 1 ? '' : 's'} · '
                                '${c.sucursales} sucursal${c.sucursales == 1 ? '' : 'es'}',
                            elegido: c.id == widget.seleccionado?.id,
                            onTap: () => Navigator.of(context).pop(c),
                          ),
                      ],
                    ),
    );
  }
}

/// Hoja inferior beige: manija, título, subtítulo, [cabecera] fija (ej.
/// buscador) y [cuerpo] desplazable. Ocupa hasta el 85% de la pantalla.
class HojaBeige extends StatelessWidget {
  const HojaBeige({super.key, required this.titulo, this.subtitulo, this.cabecera, required this.cuerpo});

  final String titulo;
  final String? subtitulo;
  final Widget? cabecera;
  final Widget cuerpo;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.85),
        decoration: const BoxDecoration(
          color: Tinta.fondoA,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: Tinta.borde, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 2),
                child: Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
              ),
              if (subtitulo != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Text(subtitulo!, style: const TextStyle(fontSize: 12, color: Tinta.media)),
                ),
              if (cabecera != null) ...[cabecera!, const SizedBox(height: 10)],
              Flexible(child: SingleChildScrollView(child: cuerpo)),
            ],
          ),
        ),
      ),
    );
  }
}

class OpcionHoja extends StatelessWidget {
  const OpcionHoja({super.key, required this.titulo, this.detalle, required this.elegido, required this.onTap, this.punto});

  /// Punto de color antes del título (ej. estado).
  final Color? punto;

  final String titulo;
  final String? detalle;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: VidrioClaro(
        radio: 14,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: onTap,
        child: Row(
          children: [
            if (punto != null) ...[
              Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: punto)),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: elegido ? FontWeight.w800 : FontWeight.w600,
                        color: Tinta.fuerte,
                      )),
                  if (detalle != null) Text(detalle!, style: const TextStyle(fontSize: 11.5, color: Tinta.media)),
                ],
              ),
            ),
            if (elegido) const Icon(Icons.check_rounded, size: 20, color: Tinta.fuerte),
          ],
        ),
      ),
    );
  }
}
