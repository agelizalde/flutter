import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../application/pedidos_providers.dart';
import '../domain/pedido_models.dart';

/// Ítems de subpedido → ⋮ → Información: quién y cuándo hizo cada paso
/// físico del subpedido (armado, picking, control, carga, entrega). Solo
/// muestra las secciones que tienen algo.
class SubpedidoInfoScreen extends ConsumerWidget {
  const SubpedidoInfoScreen({
    super.key,
    required this.idPedidoSubpedido,
    this.titulo,
  });

  final int idPedidoSubpedido;
  final String? titulo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(subpedidoInfoProvider(idPedidoSubpedido));

    return Scaffold(
      appBar: AppBar(
        title: Text(titulo == null ? 'Información' : 'Información · $titulo'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(subpedidoInfoProvider(idPedidoSubpedido));
          await ref
              .read(subpedidoInfoProvider(idPedidoSubpedido).future)
              .then<void>((_) {}, onError: (_) {});
        },
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 60),
              Center(
                child: Text(
                  describeError(e),
                  style: const TextStyle(color: AppColors.erTx),
                ),
              ),
            ],
          ),
          data: (info) => ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.all(20),
            children: info.vacio
                ? const [
                    SizedBox(height: 60),
                    Icon(
                      Icons.hourglass_empty,
                      size: 48,
                      color: AppColors.faint,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Todavía no arrancó el picking de este subpedido.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ]
                : _secciones(info),
          ),
        ),
      ),
    );
  }

  List<Widget> _secciones(SubpedidoInfo info) {
    final secciones = <Widget>[];
    void agregar(Widget w) {
      if (secciones.isNotEmpty) secciones.add(const SizedBox(height: 14));
      secciones.add(w);
    }

    final armado = info.armado;
    if (armado != null) {
      agregar(
        _Seccion(
          icono: Icons.place_outlined,
          titulo: 'LUGAR DE ARMADO',
          children: [
            _Linea(
              principal: armado.nombre ?? armado.codigo ?? '—',
              secundaria: armado.nombre != null && armado.codigo != null
                  ? armado.codigo
                  : null,
            ),
          ],
        ),
      );
    }

    if (info.picking.isNotEmpty) {
      agregar(
        _Seccion(
          icono: Icons.shopping_basket_outlined,
          titulo: 'PICKING',
          children: [
            for (final p in info.picking)
              _Linea(
                principal: p.usuario ?? 'Sin picker',
                secundaria: [
                  if (p.zona != null) 'Zona ${p.zona}',
                  _rango(p.desde, p.hasta),
                ].where((s) => s.isNotEmpty).join(' · '),
                chip: _chipPicking(p.estado),
              ),
          ],
        ),
      );
    }

    if (info.control.isNotEmpty) {
      agregar(
        _Seccion(
          icono: Icons.fact_check_outlined,
          titulo: 'CONTROL',
          children: [
            for (final c in info.control)
              _Linea(
                principal: c.usuario ?? 'Sin controlador',
                secundaria: [
                  if (c.modo != null) _modo(c.modo!),
                  _rango(c.desde, c.hasta),
                ].where((s) => s.isNotEmpty).join(' · '),
                chip: _chipControl(c.estado),
              ),
          ],
        ),
      );
    }

    final carga = info.carga;
    if (carga != null) {
      agregar(
        _Seccion(
          icono: Icons.local_shipping_outlined,
          titulo: 'CARGA DEL CAMIÓN',
          children: [
            _Linea(
              principal: carga.vehiculo ?? 'Sin móvil asignado',
              secundaria: _rango(carga.desde, carga.hasta),
              chip: carga.estado == null
                  ? null
                  : carga.estado == 'COMPLETADA'
                  ? const _Chip('Cargado', AppColors.okBg, AppColors.okTx)
                  : const _Chip('Cargando', AppColors.waBg, AppColors.waTx),
            ),
            if (carga.responsables.isNotEmpty)
              _Linea(
                principal: carga.responsables.join(', '),
                secundaria: 'Cargaron',
                icono: Icons.group_outlined,
              )
            else if (carga.iniciadaPor != null)
              _Linea(
                principal: carga.iniciadaPor!,
                secundaria: 'Inició la carga',
                icono: Icons.person_outline,
              ),
          ],
        ),
      );
    }

    final entrega = info.entrega;
    if (entrega != null) {
      agregar(
        _Seccion(
          icono: Icons.check_circle_outline,
          titulo: 'ENTREGA',
          children: [
            _Linea(
              principal: entrega.fecha != null
                  ? _fecha(entrega.fecha!)
                  : 'Entregado',
              secundaria: [
                entrega.vehiculo,
                if (entrega.usuario != null) 'Marcó ${entrega.usuario}',
              ].whereType<String>().join(' · '),
              chip: const _Chip('Entregado', AppColors.okBg, AppColors.okTx),
            ),
          ],
        ),
      );
    }
    return secciones;
  }

  static String _dos(int n) => n.toString().padLeft(2, '0');
  static String _fecha(DateTime f) =>
      '${_dos(f.day)}/${_dos(f.month)} ${_dos(f.hour)}:${_dos(f.minute)}';

  static String _rango(DateTime? desde, DateTime? hasta) {
    if (desde == null && hasta == null) return '';
    if (desde != null && hasta != null) {
      final mismoDia =
          desde.year == hasta.year &&
          desde.month == hasta.month &&
          desde.day == hasta.day;
      return mismoDia
          ? '${_fecha(desde)} → ${_dos(hasta.hour)}:${_dos(hasta.minute)}'
          : '${_fecha(desde)} → ${_fecha(hasta)}';
    }
    return desde != null ? 'Desde ${_fecha(desde)}' : 'Hasta ${_fecha(hasta!)}';
  }

  static String _modo(String m) => switch (m) {
    'CAJON' => 'Por cajón',
    'PRODUCTO' => 'Por producto',
    _ => 'Lista',
  };

  static _Chip _chipPicking(String e) => switch (e) {
    'TERMINADO' => const _Chip('Terminó', AppColors.okBg, AppColors.okTx),
    'PICKEANDO' => const _Chip('Pickeando', AppColors.inBg, AppColors.inTx),
    'PAUSADO' => const _Chip('Pausado', AppColors.waBg, AppColors.waTx),
    _ => const _Chip('Asignado', AppColors.soft, AppColors.muted),
  };

  static _Chip _chipControl(String e) => switch (e) {
    'COMPLETADO' => const _Chip('Controlado', AppColors.okBg, AppColors.okTx),
    'EN_PROCESO' => const _Chip('Controlando', AppColors.inBg, AppColors.inTx),
    _ => const _Chip('Asignado', AppColors.soft, AppColors.muted),
  };
}

class _Chip {
  const _Chip(this.texto, this.bg, this.fg);

  final String texto;
  final Color bg;
  final Color fg;
}

class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.icono,
    required this.titulo,
    required this.children,
  });

  final IconData icono;
  final String titulo;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
              Icon(icono, size: 16, color: AppColors.accentDark),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: AppColors.accentDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 18, color: AppColors.soft),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({
    required this.principal,
    this.secundaria,
    this.chip,
    this.icono,
  });

  final String principal;
  final String? secundaria;
  final _Chip? chip;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icono != null) ...[
          Icon(icono, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                principal,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              if (secundaria != null && secundaria!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  secundaria!,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
        if (chip != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: chip!.bg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              chip!.texto,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: chip!.fg,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
