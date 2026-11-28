import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/parsing.dart';
import '../../application/gerencia_providers.dart';
import '../../domain/gerencia_deposito_models.dart';
import '../gerencia_ui.dart';
import '../widgets/beige.dart';
import '../widgets/filtros_beige.dart';
import '../widgets/pedido_comun.dart';

const _violeta = Color(0xFF7C3AED);
const _ambar = Color(0xFFB45309);

/// Gerencia · Zonas y ubicaciones (`/gerencia/deposito/zonas`): resumen
/// general + una tarjeta por zona (almacén, tipo, responsable, ocupación de
/// sus ubicaciones, productos, bloqueadas). Tocar una zona abre sus
/// ubicaciones (`/gerencia/deposito/zona/:id`).
class ZonasScreen extends ConsumerStatefulWidget {
  const ZonasScreen({super.key});

  @override
  ConsumerState<ZonasScreen> createState() => _ZonasScreenState();
}

class _ZonasScreenState extends ConsumerState<ZonasScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(gerenciaZonasProvider);
    final pad = MediaQuery.paddingOf(context);
    final q = _q.toLowerCase();

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: const CabeceraBeige(rotulo: 'Gerencia · Depósito', titulo: 'Zonas y ubicaciones'),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaZonasProvider.future)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: async.when(
                        loading: () => const [
                          Padding(
                            padding: EdgeInsets.all(40),
                            child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                          ),
                        ],
                        error: (e, _) => [
                          VidrioClaro(
                            child: Column(
                              children: [
                                Text(describeError(e), textAlign: TextAlign.center, style: const TextStyle(color: Tinta.media)),
                                TextButton(
                                  onPressed: () => ref.invalidate(gerenciaZonasProvider),
                                  style: TextButton.styleFrom(foregroundColor: Tinta.fuerte),
                                  child: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        data: (zonas) {
                          final ubic = zonas.fold<int>(0, (a, z) => a + z.ubicaciones);
                          final ocup = zonas.fold<int>(0, (a, z) => a + z.ocupadas);
                          final bloq = zonas.fold<int>(0, (a, z) => a + z.bloqueadas);
                          final lista = q.isEmpty
                              ? zonas
                              : zonas
                                  .where((z) =>
                                      z.nombre.toLowerCase().contains(q) ||
                                      (z.codigo ?? '').toLowerCase().contains(q) ||
                                      (z.tipo ?? '').toLowerCase().contains(q))
                                  .toList();
                          return [
                            GrillaDatos(
                              datos: [
                                DatoPrincipal(icono: Icons.grid_view_rounded, etiqueta: 'Zonas', valor: '${zonas.length}'),
                                DatoPrincipal(icono: Icons.place_outlined, etiqueta: 'Ubicaciones', valor: '$ubic'),
                                DatoPrincipal(
                                  icono: Icons.inventory_2_outlined,
                                  etiqueta: 'Ocupadas',
                                  valor: ubic == 0 ? '—' : '${(ocup / ubic * 100).round()}%',
                                  detalle: '$ocup con stock',
                                ),
                                DatoPrincipal(
                                  icono: Icons.lock_outline_rounded,
                                  etiqueta: 'Bloqueadas',
                                  valor: '$bloq',
                                  color: bloq > 0 ? rojoAlerta : Tinta.suave,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            BuscadorBeige(hint: 'Zona, código o tipo', onChanged: (v) => setState(() => _q = v.trim())),
                            RotuloBeige('ZONAS', trailing: '${lista.length}'),
                            if (lista.isEmpty)
                              const VacioBeige(Icons.grid_off_rounded, 'Sin zonas con ese filtro')
                            else
                              for (final z in lista) ...[
                                _ZonaCard(z: z),
                                const SizedBox(height: 10),
                              ],
                          ];
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZonaCard extends StatelessWidget {
  const _ZonaCard({required this.z});

  final ZonaGerencia z;

  @override
  Widget build(BuildContext context) {
    Widget dato(IconData icono, String texto, {Color color = Tinta.media, FontWeight peso = FontWeight.w600}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(fontSize: 12.5, fontWeight: peso, color: color)),
          ],
        );
    return VidrioClaro(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
      onTap: () => context.push('/gerencia/deposito/zona/${z.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: _violeta.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(z.camaraFria ? Icons.ac_unit_rounded : Icons.grid_view_rounded, size: 20, color: _violeta),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(z.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                    Text(
                      [?z.codigo, if (z.tipo != null) etiquetaEstado(z.tipo!), ?z.almacen].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Tinta.media),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(z.ubicaciones == 0 ? '—' : '${(z.ocupacion * 100).round()}%',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                  const Text('ocupada', style: TextStyle(fontSize: 10.5, color: Tinta.suave)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: z.ocupacion,
              minHeight: 6,
              backgroundColor: Tinta.borde,
              color: z.ocupacion >= 0.9 ? _ambar : _violeta,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              dato(Icons.place_outlined, '${z.ocupadas}/${z.ubicaciones} ubicaciones'),
              dato(Icons.inventory_2_outlined, '${z.productos} productos'),
              if (z.bloqueadas > 0) dato(Icons.lock_outline_rounded, '${z.bloqueadas} bloqueadas', color: rojoAlerta, peso: FontWeight.w800),
              if (z.responsable != null) dato(Icons.person_outline_rounded, z.responsable!),
            ],
          ),
        ],
      ),
    );
  }
}

/// Gerencia · Zona (`/gerencia/deposito/zona/:id`): datos de la zona y sus
/// ubicaciones con productos/lotes y el primer vencimiento; tocar una
/// ubicación muestra sus existencias en una hoja.
class ZonaScreen extends ConsumerWidget {
  const ZonaScreen({super.key, required this.idZona});

  final int idZona;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaZonaProvider(idZona));
    final pad = MediaQuery.paddingOf(context);
    final z = async.value?.zona;

    return Scaffold(
      backgroundColor: Tinta.fondoA,
      body: FondoBeige(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, 10),
              child: CabeceraBeige(
                rotulo: z == null ? 'Gerencia · Zona' : [?z.codigo, ?z.almacen].join(' · '),
                titulo: z?.nombre ?? 'Zona',
                tituloLineas: 2,
              ),
            ),
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  refrescoInstagram(onRefresh: () => ref.refresh(gerenciaZonaProvider(idZona).future)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + pad.bottom),
                    sliver: SliverList.list(
                      children: async.when(
                        loading: () => const [
                          Padding(
                            padding: EdgeInsets.all(40),
                            child: Center(child: CupertinoActivityIndicator(radius: 13, color: Tinta.media)),
                          ),
                        ],
                        error: (e, _) => [
                          VidrioClaro(child: Text(describeError(e), style: const TextStyle(color: Tinta.media))),
                        ],
                        data: (d) {
                          final z = d.zona;
                          final hoy = DateTime.now();
                          return [
                            GrillaDatos(
                              datos: [
                                DatoPrincipal(
                                  icono: Icons.inventory_2_outlined,
                                  etiqueta: 'Ocupación',
                                  valor: z.ubicaciones == 0 ? '—' : '${(z.ocupacion * 100).round()}%',
                                  detalle: '${z.ocupadas} de ${z.ubicaciones} ubicaciones',
                                ),
                                DatoPrincipal(icono: Icons.category_outlined, etiqueta: 'Productos', valor: '${z.productos}'),
                                DatoPrincipal(
                                  icono: Icons.person_outline_rounded,
                                  etiqueta: 'Responsable',
                                  valor: z.responsable ?? 'Sin asignar',
                                  color: z.responsable == null ? Tinta.suave : null,
                                ),
                                DatoPrincipal(
                                  icono: z.camaraFria ? Icons.ac_unit_rounded : Icons.thermostat_rounded,
                                  etiqueta: 'Tipo',
                                  valor: z.tipo == null ? '—' : etiquetaEstado(z.tipo!),
                                  detalle: z.camaraFria ? 'Cámara fría' : null,
                                ),
                              ],
                            ),
                            RotuloBeige('UBICACIONES', trailing: '${d.ubicaciones.length}'),
                            if (d.ubicaciones.isEmpty)
                              const VacioBeige(Icons.place_outlined, 'La zona no tiene ubicaciones')
                            else
                              VidrioClaro(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                                child: Column(
                                  children: [
                                    for (final (i, u) in d.ubicaciones.indexed) ...[
                                      if (i > 0) const Divider(height: 1, color: Tinta.borde),
                                      _UbicacionFila(u: u, hoy: hoy),
                                    ],
                                  ],
                                ),
                              ),
                          ];
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UbicacionFila extends StatelessWidget {
  const _UbicacionFila({required this.u, required this.hoy});

  final UbicacionGerencia u;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final vencida = u.vencePrimero != null && u.vencePrimero!.isBefore(DateTime(hoy.year, hoy.month, hoy.day));
    final vacia = u.productos == 0;
    return InkWell(
      onTap: () => _mostrarUbicacion(context, u),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: u.bloqueada
                    ? rojoAlerta.withValues(alpha: 0.12)
                    : vacia
                        ? Tinta.fondoB
                        : _violeta.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                u.bloqueada ? Icons.lock_outline_rounded : (vacia ? Icons.crop_square_rounded : Icons.inventory_2_outlined),
                size: 17,
                color: u.bloqueada ? rojoAlerta : (vacia ? Tinta.suave : _violeta),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.codigo, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                  Text(
                    [
                      if (u.tipo != null) etiquetaEstado(u.tipo!),
                      if (u.bloqueada) 'Bloqueada${u.bloqueadaMotivo == null ? '' : ': ${u.bloqueadaMotivo}'}',
                      if (!vacia && u.vencePrimero != null) '${vencida ? 'venció' : 'vence'} ${fechaPastilla(u.vencePrimero!)}',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: u.bloqueada || vencida ? rojoAlerta : Tinta.media),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(vacia ? 'Vacía' : '${u.productos} prod.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: vacia ? Tinta.suave : Tinta.fuerte)),
                if (!vacia) Text('${u.lotes} lote${u.lotes == 1 ? '' : 's'}', style: const TextStyle(fontSize: 11, color: Tinta.suave)),
              ],
            ),
            const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave)),
          ],
        ),
      ),
    );
  }

  void _mostrarUbicacion(BuildContext context, UbicacionGerencia u) {
    mostrarHojaBeige(
      context,
      titulo: u.codigo,
      subtitulo: [if (u.tipo != null) etiquetaEstado(u.tipo!), if (u.nivel != null) etiquetaEstado(u.nivel!)].join(' · '),
      hijos: [_ExistenciasUbicacion(id: u.id)],
    );
  }
}

class _ExistenciasUbicacion extends ConsumerWidget {
  const _ExistenciasUbicacion({required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gerenciaUbicacionProvider(id));
    final hoy = DateTime.now();
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(28),
        child: Center(child: CupertinoActivityIndicator(radius: 11, color: Tinta.media)),
      ),
      error: (e, _) => Text(describeError(e), style: const TextStyle(color: Tinta.media)),
      data: (d) {
        final bloqueada = d.raw['bloqueada'] == true;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (bloqueada)
              VidrioClaro(
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline_rounded, color: rojoAlerta),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Bloqueada${d.raw['bloqueada_motivo'] == null ? '' : ': ${d.raw['bloqueada_motivo']}'}',
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: rojoAlerta)),
                    ),
                  ],
                ),
              ),
            RotuloBeige('EXISTENCIAS', trailing: '${d.items.length}'),
            if (d.items.isEmpty)
              const VacioBeige(Icons.crop_square_rounded, 'Ubicación vacía')
            else
              VidrioClaro(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: Column(
                  children: [
                    for (final (i, e) in d.items.indexed) ...[
                      if (i > 0) const Divider(height: 1, color: Tinta.borde),
                      InkWell(
                        onTap: () {
                          Navigator.of(context).pop();
                          context.push('/gerencia/producto/${e.idProducto}?tab=1');
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.producto,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Tinta.fuerte)),
                                    Text(
                                      [
                                        ?e.lote,
                                        if (e.vencimiento != null) 'vence ${fechaPastilla(e.vencimiento!)}',
                                        if (e.reservada > 0) 'reserv. ${formatNumeroPy(e.reservada)}',
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: e.vencimiento != null && e.vencimiento!.isBefore(hoy) ? rojoAlerta : Tinta.media,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('${formatNumeroPy(e.cantidad)} ${e.unidad ?? ''}'.trim(),
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Tinta.fuerte)),
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(Icons.chevron_right_rounded, size: 18, color: Tinta.suave),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
