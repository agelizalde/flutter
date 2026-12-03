import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/parsing.dart' show formatNumeroPy;
import '../../stock/domain/stock_models.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';
import 'widgets/buscar_producto_sheet.dart';

const _verde = Color(0xFF16A34A);

String _fmt(double v) => formatNumeroPy(v);

/// Ítems de subpedido → ⋮ → Agregar ítem. Pide producto, unidad, cantidad y
/// una observación opcional, como pasos numerados que se tildan al
/// completarse. Devuelve `true` (pop) si se agregó.
class AgregarItemSubpedidoScreen extends ConsumerStatefulWidget {
  const AgregarItemSubpedidoScreen({
    super.key,
    required this.idPedidoSubpedido,
    this.estadoSubpedido,
  });

  final int idPedidoSubpedido;
  final String? estadoSubpedido;

  @override
  ConsumerState<AgregarItemSubpedidoScreen> createState() =>
      _AgregarItemSubpedidoScreenState();
}

class _AgregarItemSubpedidoScreenState
    extends ConsumerState<AgregarItemSubpedidoScreen> {
  ProductoSimple? _producto;
  List<UnidadVenta> _unidades = const [];
  UnidadVenta? _unidad;
  bool _cargandoUnidades = false;
  final _cantidadCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();
  bool _conObservacion = false;

  /// La unidad base se muestra como principal; las demás aptas para la venta
  /// aparecen recién al tocar "Usar otra unidad".
  bool _verOtrasUnidades = false;
  bool _guardando = false;
  String? _error;

  /// Con picking ya en marcha, el ítem nuevo entra a picking — se avisa.
  bool get _conPicking =>
      widget.estadoSubpedido == 'PICKING' ||
      widget.estadoSubpedido == 'EN_CARGA';

  @override
  void dispose() {
    _cantidadCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  /// "." y "," valen igual como separador decimal.
  double? get _cantidad =>
      double.tryParse(_cantidadCtrl.text.trim().replaceAll(',', '.'));

  /// La unidad elegida no se fracciona y la cantidad escrita tiene decimales
  /// (pasa si se escribió con decimales y después se cambió de unidad).
  bool get _decimalNoPermitido {
    final c = _cantidad;
    return c != null &&
        _unidad != null &&
        !_unidad!.permiteDecimales &&
        c != c.truncateToDouble();
  }

  bool get _cantidadOk => (_cantidad ?? 0) > 0 && !_decimalNoPermitido;
  bool get _listo =>
      _producto != null && _unidad != null && _cantidadOk && !_guardando;
  String get _unidadCorta => _unidad?.simbolo?.isNotEmpty == true
      ? _unidad!.simbolo!
      : (_unidad?.nombre ?? '');

  Future<void> _elegirProducto() async {
    final p = await showModalBottomSheet<ProductoSimple>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const BuscarProductoSheet(),
    );
    if (p == null || !mounted) return;
    setState(() {
      _producto = p;
      _unidades = const [];
      _unidad = null;
      _verOtrasUnidades = false;
      _cargandoUnidades = true;
      _error = null;
    });
    try {
      final unidades = await ref
          .read(pedidosRepositoryProvider)
          .unidadesVenta(p.idProducto);
      if (!mounted) return;
      setState(() {
        // La base primero (es la principal), después las demás aptas para venta.
        _unidades = [
          ...unidades.where((u) => u.esBase),
          ...unidades.where((u) => !u.esBase),
        ];
        // Preselección: la base; si el producto no tiene base vendible, la primera.
        _unidad = _unidades.isNotEmpty ? _unidades.first : null;
        if (unidades.isEmpty)
          _error =
              'Ese producto no tiene ninguna unidad habilitada para la venta.';
      });
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _cargandoUnidades = false);
    }
  }

  Future<void> _guardar() async {
    if (!_listo) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(pedidosRepositoryProvider)
          .agregarItem(
            idPedidoSubpedido: widget.idPedidoSubpedido,
            idProducto: _producto!.idProducto,
            idUnidad: _unidad!.idUnidad,
            cantidad: _cantidad!,
            observacion: _conObservacion ? _obsCtrl.text : null,
          );
      ref.invalidate(subpedidoItemsProvider(widget.idPedidoSubpedido));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_producto!.nombre} agregado al subpedido.${_conPicking ? ' Entra a picking.' : ''}',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pageBg,
      appBar: AppBar(title: const Text('Agregar ítem')),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_conPicking) ...[
              const _Aviso(
                icono: Icons.bolt_outlined,
                texto:
                    'Este subpedido ya está en picking: el ítem nuevo se manda a pickear apenas lo agregues.',
              ),
              const SizedBox(height: 12),
            ],

            // 1. Producto
            _Paso(
              numero: 1,
              titulo: 'Producto',
              completo: _producto != null,
              child: _producto == null
                  ? _BotonBuscar(onTap: _guardando ? null : _elegirProducto)
                  : _productoElegido(),
            ),
            const SizedBox(height: 12),

            // 2. Unidad
            _Paso(
              numero: 2,
              titulo: 'Unidad de medida',
              completo: _unidad != null,
              habilitado: _producto != null,
              child: _producto == null
                  ? const _Pista('Elegí primero el producto')
                  : _cargandoUnidades
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: LinearProgressIndicator(minHeight: 3),
                    )
                  : _unidadesSeccion(),
            ),
            const SizedBox(height: 12),

            // 3. Cantidad
            _Paso(
              numero: 3,
              titulo: 'Cantidad',
              completo: _cantidadOk,
              habilitado: _unidad != null,
              child: _Cantidad(
                controller: _cantidadCtrl,
                unidad: _unidadCorta,
                habilitado: _unidad != null && !_guardando,
                permiteDecimales: _unidad?.permiteDecimales ?? true,
                errorDecimal: _decimalNoPermitido,
                onCambio: () => setState(() {}),
              ),
            ),
            const SizedBox(height: 12),

            // 4. Observación (opcional, plegada)
            _Paso(
              numero: 4,
              titulo: 'Observación',
              opcional: true,
              completo: _conObservacion && _obsCtrl.text.trim().isNotEmpty,
              child: _conObservacion
                  ? TextField(
                      controller: _obsCtrl,
                      autofocus: true,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Ej: que sea mitad maduro',
                      ),
                      onChanged: (_) => setState(() {}),
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _guardando
                            ? null
                            : () => setState(() => _conObservacion = true),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Agregar una observación'),
                      ),
                    ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.erBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 18,
                      color: AppColors.erTx,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.erTx,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _BarraAgregar(
        listo: _listo,
        guardando: _guardando,
        resumen: _listo
            ? '${_fmt(_cantidad!)} $_unidadCorta · ${_producto!.nombre}'
            : null,
        onTap: _guardar,
      ),
    );
  }

  /// Unidad base grande como principal; debajo, "Usar otra unidad" despliega
  /// las otras aptas para la venta. Si se eligió otra, se puede volver a la base.
  Widget _unidadesSeccion() {
    if (_unidades.isEmpty)
      return const _Pista('Sin unidades habilitadas para la venta');
    final base = _unidades.first;
    final otras = _unidades.skip(1).toList();
    final usandoBase = _unidad?.idUnidad == base.idUnidad;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UnidadPrincipal(
          unidad: base,
          esBase: base.esBase,
          seleccionada: usandoBase,
          onTap: _guardando ? null : () => setState(() => _unidad = base),
        ),
        if (otras.isNotEmpty) ...[
          const SizedBox(height: 10),
          if (!_verOtrasUnidades && usandoBase)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _guardando
                    ? null
                    : () => setState(() => _verOtrasUnidades = true),
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: Text('Usar otra unidad (${otras.length})'),
              ),
            )
          else ...[
            const Text(
              'Otras unidades aptas para la venta',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in otras)
                  _Pildora(
                    texto: u.etiqueta,
                    seleccionada: _unidad?.idUnidad == u.idUnidad,
                    onTap: _guardando
                        ? null
                        : () => setState(() => _unidad = u),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _productoElegido() {
    final p = _producto!;
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.inventory_2_outlined,
            color: AppColors.accentDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.nombre,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              if (p.codigoInterno.isNotEmpty) ...[
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.soft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    p.codigoInterno,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        TextButton(
          onPressed: _guardando ? null : _elegirProducto,
          child: const Text('Cambiar'),
        ),
      ],
    );
  }
}

// ───────────────────────── Widgets ─────────────────────────

/// Tarjeta de un paso: círculo numerado (tilde verde al completarse) +
/// título + contenido. Atenuada mientras no se puede completar.
class _Paso extends StatelessWidget {
  const _Paso({
    required this.numero,
    required this.titulo,
    required this.completo,
    required this.child,
    this.habilitado = true,
    this.opcional = false,
  });

  final int numero;
  final String titulo;
  final bool completo;
  final bool habilitado;
  final bool opcional;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: habilitado ? 1 : 0.55,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: completo ? _verde.withValues(alpha: 0.35) : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: completo ? _verde : AppColors.accentSoft,
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: completo
                          ? const Icon(
                              Icons.check,
                              key: ValueKey('ok'),
                              size: 16,
                              color: Colors.white,
                            )
                          : Text(
                              '$numero',
                              key: const ValueKey('n'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accentDark,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                if (opcional) ...[
                  const SizedBox(width: 6),
                  const Text(
                    '(opcional)',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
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

class _BotonBuscar extends StatelessWidget {
  const _BotonBuscar({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.soft,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.search, color: AppColors.muted),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Buscar por nombre o código…',
                  style: TextStyle(fontSize: 15, color: AppColors.muted),
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.faint),
            ],
          ),
        ),
      ),
    );
  }
}

/// Unidad principal (la base del producto), grande.
class _UnidadPrincipal extends StatelessWidget {
  const _UnidadPrincipal({
    required this.unidad,
    required this.esBase,
    required this.seleccionada,
    required this.onTap,
  });

  final UnidadVenta unidad;
  final bool esBase;
  final bool seleccionada;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionada ? AppColors.accentSoft : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: seleccionada ? AppColors.accent : AppColors.borderStrong,
              width: seleccionada ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                seleccionada
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: seleccionada ? AppColors.accent : AppColors.faint,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  unidad.etiqueta,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (esBase)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.soft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Unidad base',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pildora extends StatelessWidget {
  const _Pildora({
    required this.texto,
    required this.seleccionada,
    required this.onTap,
  });

  final String texto;
  final bool seleccionada;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: seleccionada ? AppColors.accent : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: seleccionada ? AppColors.accent : AppColors.borderStrong,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (seleccionada) ...[
              const Icon(Icons.check, size: 16, color: Colors.white),
              const SizedBox(width: 6),
            ],
            Text(
              texto,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: seleccionada ? Colors.white : AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cantidad grande, escrita libremente. "." y "," se aceptan como separador
/// decimal (son lo mismo); solo se permite uno.
class _Cantidad extends StatelessWidget {
  const _Cantidad({
    required this.controller,
    required this.unidad,
    required this.habilitado,
    required this.permiteDecimales,
    required this.errorDecimal,
    required this.onCambio,
  });

  final TextEditingController controller;
  final String unidad;
  final bool habilitado;

  /// false: el teclado y el campo solo aceptan enteros.
  final bool permiteDecimales;

  /// Hay decimales escritos pero la unidad no los acepta.
  final bool errorDecimal;
  final VoidCallback onCambio;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _campo(),
        const SizedBox(height: 6),
        if (errorDecimal)
          Text(
            'La unidad $unidad no acepta decimales: escribí un número entero.',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.erTx,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          Text(
            permiteDecimales
                ? 'Podés usar decimales con "." o ","'
                : 'Solo números enteros',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
      ],
    );
  }

  Widget _campo() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: errorDecimal ? AppColors.erBg : AppColors.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: habilitado,
              keyboardType: TextInputType.numberWithOptions(
                decimal: permiteDecimales,
              ),
              inputFormatters: [
                _DecimalFormatter(permiteDecimales: permiteDecimales),
              ],
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
              decoration: const InputDecoration(
                hintText: '0',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              onChanged: (_) => onCambio(),
            ),
          ),
          Text(
            unidad.isEmpty ? '' : unidad,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Solo dígitos y UN separador decimal, "." o "," indistinto (se deja el que
/// escribió el usuario; `_cantidad` los trata igual al parsear). Si la unidad
/// no permite decimales, solo dígitos.
class _DecimalFormatter extends TextInputFormatter {
  _DecimalFormatter({required this.permiteDecimales});

  final bool permiteDecimales;

  static final _conDecimales = RegExp(r'^\d*([.,]\d*)?$');
  static final _entero = RegExp(r'^\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final valido = (permiteDecimales ? _conDecimales : _entero).hasMatch(
      newValue.text,
    );
    return valido ? newValue : oldValue;
  }
}

class _Pista extends StatelessWidget {
  const _Pista(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) =>
      Text(texto, style: const TextStyle(fontSize: 13, color: AppColors.muted));
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.waBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.waTx.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icono, size: 20, color: AppColors.waTx),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 13, color: AppColors.waTx),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra inferior: resumen de lo que se va a agregar + botón.
class _BarraAgregar extends StatelessWidget {
  const _BarraAgregar({
    required this.listo,
    required this.guardando,
    required this.resumen,
    required this.onTap,
  });

  final bool listo;
  final bool guardando;
  final String? resumen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: resumen == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        resumen!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.sub,
                        ),
                      ),
                    ),
            ),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: listo ? onTap : null,
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: guardando
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_shopping_cart),
                label: Text(
                  guardando ? 'Agregando…' : 'Agregar al subpedido',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
