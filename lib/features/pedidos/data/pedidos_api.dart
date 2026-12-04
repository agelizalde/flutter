import 'package:dio/dio.dart';

import '../domain/pedido_models.dart';

/// Llamadas a `/pedidos/*` (ver `pedidos_rout.py`). Por ahora solo lo que
/// necesita el escaneo contextual de la app de depósito (ver
/// CONTEXTO_WHEREHOUSE.md): resolver un pedido por código y listar sus
/// subpedidos, ambos de solo lectura.
class PedidosApi {
  PedidosApi(this._dio);

  final Dio _dio;

  Future<PedidoDetalle> buscarPorCodigo(String codigo) async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/buscar/$codigo');
    return PedidoDetalle.fromJson(res.data!);
  }

  Future<PedidoDetalle> obtener(int idPedido) async {
    final res = await _dio.get<Map<String, dynamic>>('/pedidos/$idPedido');
    return PedidoDetalle.fromJson(res.data!);
  }

  Future<List<SubpedidoResumen>> subpedidosDe(int idPedido) async {
    final res = await _dio.get<List<dynamic>>(
      '/pedidos/subpedidos/list',
      queryParameters: {'id_pedido': idPedido},
    );
    return res.data!
        .cast<Map<String, dynamic>>()
        .map(SubpedidoResumen.fromJson)
        .toList();
  }

  /// Módulo "Pedidos" (seguimiento): el backend calcula solo el conjunto de
  /// estados visible según el permiso del usuario, acá solo se pasa el
  /// filtro opcional que eligió (`estado`) y la búsqueda libre.
  Future<List<SubpedidoSeguimiento>> seguimiento({
    String? q,
    String? estado,
  }) async {
    final res = await _dio.get<List<dynamic>>(
      '/pedidos/subpedidos/ver',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        if (estado != null) 'estado': estado,
      },
    );
    return res.data!
        .cast<Map<String, dynamic>>()
        .map(SubpedidoSeguimiento.fromJson)
        .toList();
  }

  /// Complemento de `seguimiento()`: pedidos `ACTIVO` sin ningún subpedido
  /// todavía, que de otra forma quedan invisibles en `PedidosHomeScreen`
  /// (ver `pedidos_service.py::pedidos_sin_subpedidos`).
  Future<List<PedidoSinSubpedidos>> sinSubpedidos({String? q}) async {
    final res = await _dio.get<List<dynamic>>(
      '/pedidos/sin-subpedidos',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q},
    );
    return res.data!
        .cast<Map<String, dynamic>>()
        .map(PedidoSinSubpedidos.fromJson)
        .toList();
  }

  /// Unidades en que se puede vender un producto (`GET /pedidos/items/unidades-venta`).
  Future<List<UnidadVenta>> unidadesVenta(int idProducto) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/items/unidades-venta',
      queryParameters: {'id_producto': idProducto},
    );
    return (res.data!['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(UnidadVenta.fromJson)
        .toList();
  }

  /// Cambia el producto (y unidad) de un ítem manteniendo cantidad,
  /// observación y cómo lo pidió el cliente —
  /// `POST /pedidos/subpedidos/{id}/items/{item}/cambiar-producto` (ver
  /// `subpedido_cambiar_producto_service.py`). Con picking hecho, el backend
  /// da de baja el ítem viejo (lo pickeado va a despickeo/devolución hacia
  /// REACOMODO) y crea uno nuevo que entra a picking. Devuelve el id del
  /// ítem resultante (puede ser otro distinto al original) y cuántas tareas
  /// de despickeo/devolución se generaron.
  Future<({int? idItemNuevo, int tareas})> cambiarProductoItem({
    required SubpedidoItemResumen item,
    required int idProductoNuevo,
    required int idUnidadNueva,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/${item.idPedidoSubpedido}/items/${item.idPedidoSubpedidoItem}/cambiar-producto',
      data: {
        'id_producto': idProductoNuevo,
        'id_unidad': idUnidadNueva,
        // Se fija lo que pidió el cliente, así sigue viéndose después del cambio
        // aunque el producto nuevo no esté en su diccionario.
        'nombre_producto_cliente':
            item.productoClienteFinal ?? item.productoNombre,
        'nombre_unidad_cliente': item.unidadClienteFinal ?? item.unidadNombre,
      },
    );
    final despickeos = (res.data?['despickeos'] as List?)?.length ?? 0;
    final devoluciones =
        (res.data?['devoluciones_carga'] as List?)?.length ?? 0;
    return (
      idItemNuevo: res.data?['id_pedido_subpedido_item'] as int?,
      tareas: despickeos + devoluciones,
    );
  }

  /// Cambia la cantidad de un ítem (`.../cambiar-cantidad`). Devuelve cuántas
  /// tareas de reacomodo (despickeo/devolución) generó una reducción.
  Future<int> cambiarCantidadItem({
    required SubpedidoItemResumen item,
    required double cantidad,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/${item.idPedidoSubpedido}/items/${item.idPedidoSubpedidoItem}/cambiar-cantidad',
      data: {'cantidad': cantidad},
    );
    return res.data?['tareas_reacomodo'] as int? ?? 0;
  }

  Future<FaltanteItem> faltanteItem(
    int idPedidoSubpedido,
    int idPedidoSubpedidoItem,
  ) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/items/$idPedidoSubpedidoItem/faltante',
    );
    return FaltanteItem.fromJson(res.data!);
  }

  /// Resuelve un faltante de stock: `entregar_disponible` | `reemplazar`
  /// (con producto/unidad/cantidad) | `compra_externa`.
  Future<void> resolverFaltante(
    SubpedidoItemResumen item, {
    required String accion,
    int? idProducto,
    int? idUnidad,
    double? cantidad,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/${item.idPedidoSubpedido}/items/${item.idPedidoSubpedidoItem}/resolver-faltante',
      data: {
        'accion': accion,
        'id_producto': ?idProducto,
        'id_unidad': ?idUnidad,
        'cantidad': ?cantidad,
      },
    );
  }

  /// ⋮ Compra externa: [cantidad] (como mucho lo que falta pickear) pasa a
  /// compra externa. Devuelve true si se marcó el ítem entero.
  Future<bool> compraExternaCantidad(
    SubpedidoItemResumen item,
    double cantidad,
  ) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/${item.idPedidoSubpedido}/items/${item.idPedidoSubpedidoItem}/compra-externa',
      data: {'cantidad': cantidad},
    );
    return res.data?['item_entero'] == true;
  }

  /// Ítem en picking parcial: la cantidad pasa a ser lo pickeado
  /// (`.../entregar-pickeado`). Devuelve si el subpedido avanzó a control.
  Future<bool> entregarSoloPickeado(SubpedidoItemResumen item) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/${item.idPedidoSubpedido}/items/${item.idPedidoSubpedidoItem}/entregar-pickeado',
    );
    return res.data?['subpedido_avanzado'] == true;
  }

  /// Elimina un ítem del subpedido (`.../eliminar`). Devuelve cuántas tareas
  /// de reacomodo (despickeo/devolución) se generaron por lo ya pickeado.
  Future<int> eliminarItem(SubpedidoItemResumen item) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/${item.idPedidoSubpedido}/items/${item.idPedidoSubpedidoItem}/eliminar',
    );
    return res.data?['tareas_reacomodo'] as int? ?? 0;
  }

  /// Agrega un ítem a un subpedido que ya tiene ítems (`.../items/agregar`).
  /// El precio sale de la lista del cliente; si ya hay picking, entra a picking.
  Future<void> agregarItem({
    required int idPedidoSubpedido,
    required int idProducto,
    required int idUnidad,
    required double cantidad,
    String? observacion,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/items/agregar',
      data: {
        'id_producto': idProducto,
        'id_unidad': idUnidad,
        'cantidad': cantidad,
        'observacion': (observacion?.trim().isEmpty ?? true)
            ? null
            : observacion!.trim(),
      },
    );
  }

  Future<SubpedidoInfo> subpedidoInfo(int idPedidoSubpedido) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/informacion',
    );
    return SubpedidoInfo.fromJson(res.data!);
  }

  Future<SubpedidoObservaciones> subpedidoObservaciones(
    int idPedidoSubpedido,
  ) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/observaciones',
    );
    return SubpedidoObservaciones.fromJson(res.data!);
  }

  Future<SubpedidoObservaciones> crearObservacionSubpedido(
    int idPedidoSubpedido,
    String nota,
  ) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/observaciones',
      data: {'nota': nota},
    );
    return SubpedidoObservaciones.fromJson(res.data!);
  }

  /// Historial de notas del pedido (`GET /pedidos/notas-adm/list`).
  Future<List<PedidoNota>> notasPedido(int idPedido) async {
    final res = await _dio.get<List<dynamic>>(
      '/pedidos/notas-adm/list',
      queryParameters: {'id_pedido': idPedido},
    );
    return (res.data ?? const [])
        .map((e) => PedidoNota.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Nueva nota de solo texto (`POST /pedidos/notas-adm`, multipart sin
  /// archivos -- el endpoint es el mismo que usa la web con adjuntos).
  Future<void> crearNotaPedido(int idPedido, String texto) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/notas-adm',
      data: FormData.fromMap({'id_pedido': idPedido, 'texto': texto}),
    );
  }

  Future<ObsGlobalesItem> obsGlobalesItem(int idPedidoSubpedidoItem) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/items/$idPedidoSubpedidoItem/observaciones-globales',
    );
    return ObsGlobalesItem.fromJson(res.data!);
  }

  /// Guarda una observación global del cliente para el producto del ítem —
  /// solo para la sucursal del pedido o para todas ([todasSucursales]).
  Future<void> crearObsGlobal({
    required int idPedidoSubpedidoItem,
    required String observacion,
    required bool todasSucursales,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/items/$idPedidoSubpedidoItem/observaciones-globales',
      data: {'observacion': observacion, 'todas_sucursales': todasSucursales},
    );
  }

  Future<ItemSeguimiento> seguimientoItem(int idPedidoSubpedidoItem) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/items/$idPedidoSubpedidoItem/seguimiento',
    );
    return ItemSeguimiento.fromJson(res.data!);
  }

  Future<List<SubpedidoItemResumen>> itemsDe(int idPedidoSubpedido) async {
    final res = await _dio.get<List<dynamic>>(
      '/pedidos/items/list',
      queryParameters: {'id_pedido_subpedido': idPedidoSubpedido},
    );
    return res.data!
        .cast<Map<String, dynamic>>()
        .map(SubpedidoItemResumen.fromJson)
        .toList();
  }

  /// Crea solo la cabecera del pedido (`pedidos.crear`) — sin subpedidos,
  /// esos se agregan después desde la web (ver `NuevoPedidoSheet`, mismo
  /// alcance que `NuevoPedidoModal.jsx` cuando se usa sin ítems). Se manda
  /// `confirmar: true` para que nazca en `ACTIVO` en vez de `BORRADOR` —
  /// la app de depósito no tiene (todavía) una pantalla de "borradores", así
  /// que dejarlo en borrador lo dejaría invisible/sin seguimiento.
  Future<PedidoDetalle> crear({
    required String codigoPedido,
    required int idCliente,
    int? idClienteSucursal,
    String? observaciones,
    int? idLugarEntrega,
    DateTime? eta,
    int? idVehiculoEntrega,
    bool requierePgn = false,
    bool requiereAduana = false,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos',
      data: {
        'codigo_pedido': codigoPedido,
        'id_cliente': idCliente,
        'id_cliente_sucursal': idClienteSucursal,
        'observaciones': observaciones,
        'id_lugar_entrega': idLugarEntrega,
        'eta': eta?.toIso8601String(),
        'id_vehiculo_entrega': idVehiculoEntrega,
        'requiere_pgn': requierePgn,
        'requiere_aduana': requiereAduana,
        'confirmar': true,
      },
    );
    return PedidoDetalle.fromJson(res.data!);
  }

  /// Pedido simplificado (ver `PedidosConfigCreacion.simplificadoDisponible`):
  /// misma cabecera que `crear` + el tipo de subpedido; el servidor crea el
  /// pedido ACTIVO con un subpedido de ese tipo ya CONFIRMADO
  /// (`pedidos_simplificado_service.py`).
  Future<PedidoDetalle> crearSimplificado({
    required String codigoPedido,
    required int idCliente,
    required int idPedidoSubpedidoTipo,
    int? idClienteSucursal,
    String? observaciones,
    int? idLugarEntrega,
    DateTime? eta,
    int? idVehiculoEntrega,
    bool requierePgn = false,
    bool requiereAduana = false,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/simplificado',
      data: {
        'codigo_pedido': codigoPedido,
        'id_cliente': idCliente,
        'id_pedido_subpedido_tipo': idPedidoSubpedidoTipo,
        'id_cliente_sucursal': idClienteSucursal,
        'observaciones': observaciones,
        'id_lugar_entrega': idLugarEntrega,
        'eta': eta?.toIso8601String(),
        'id_vehiculo_entrega': idVehiculoEntrega,
        'requiere_pgn': requierePgn,
        'requiere_aduana': requiereAduana,
      },
    );
    return PedidoDetalle.fromJson(res.data!);
  }

  /// "Entregar pedido" de un pedido simplificado: pasa sus subpedidos
  /// CONFIRMADO directo a PEND_FACTURAR (sin picking/control/expedición).
  Future<PedidoDetalle> entregarSimplificado(int idPedido) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/simplificado/$idPedido/entregar',
    );
    return PedidoDetalle.fromJson(res.data!);
  }

  /// Config de creación de pedidos del almacén base del usuario logueado
  /// (ver `pedidos_config_service.py::pedidos_config_get` — el almacén se
  /// resuelve solo del lado del servidor, no se manda acá). Requiere el
  /// permiso `pedidos_config.ver`; si el usuario no lo tiene o la migración
  /// todavía no corrió, la llamada falla y quien la use debe caer al
  /// default (mismo criterio que el `.catch()` de `NuevoPedidoModal.jsx`).
  /// Subpedido vacío sobre un pedido ya creado (`POST /pedidos/subpedidos`,
  /// mismo endpoint que `ModalNuevoSubpedido.jsx` en la web) — solo el tipo;
  /// los ítems se cargan después desde la web. Nace en BORRADOR.
  Future<void> crearSubpedidoEnBlanco({
    required int idPedido,
    required int idPedidoSubpedidoTipo,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos',
      data: {
        'id_pedido': idPedido,
        'id_pedido_subpedido_tipo': idPedidoSubpedidoTipo,
      },
    );
  }

  /// Excels adjuntados desde la app que todavía no se cargaron en la web.
  Future<List<SubpedidoExcelAdjunto>> excelsPendientesDe(
    int idPedidoSubpedido,
  ) async {
    final res = await _dio.get<List<dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/excel-app',
    );
    return res.data!
        .cast<Map<String, dynamic>>()
        .map(SubpedidoExcelAdjunto.fromJson)
        .toList();
  }

  /// Adjunta el Excel del cliente a un subpedido. La app solo lo sube; se
  /// carga después desde la web (aviso en el subpedido -> wizard Excel).
  /// Elimina (descarta) un Excel adjuntado que todavía no se cargó.
  Future<void> eliminarExcelSubpedido(int idSubpedidoExcelApp) async {
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos-excel-app/$idSubpedidoExcelApp/resolver',
      data: {'estado': 'DESCARTADO'},
    );
  }

  Future<void> subirExcelSubpedido({
    required int idPedidoSubpedido,
    required List<int> bytes,
    required String nombreArchivo,
    String? observacion,
  }) async {
    final formData = FormData.fromMap({
      if (observacion != null && observacion.trim().isNotEmpty)
        'observacion': observacion.trim(),
      'file': MultipartFile.fromBytes(bytes, filename: nombreArchivo),
    });
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/excel-app',
      data: formData,
    );
  }

  Future<PedidosConfigCreacion> configCreacion() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/ventas/pedidos-config/config',
    );
    return PedidosConfigCreacion.fromJson(res.data!);
  }

  // =========================================================
  // PICKERS DE "NUEVO PEDIDO" (ver `pedido_models.dart`)
  // =========================================================

  /// `excluirOcasionales: true` para el picker de cliente de `NuevoPedidoSheet`
  /// — mismo criterio que `listarClientes` en `NuevoPedidoModal.jsx`: un
  /// cliente ocasional (ver `migracion_cliente_ocasional.sql`) no debe poder
  /// elegirse para un pedido nuevo. El POS (`PosVentaPage.jsx`/`pos_providers.dart`,
  /// que reusa este mismo método) sí los deja elegir — ahí es justamente el
  /// caso de uso — por eso el default queda en `false`.
  Future<List<ClienteSimple>> clientesListar({
    String? q,
    bool excluirOcasionales = false,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/clientes',
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'limit': 30,
        'excluir_ocasionales': excluirOcasionales,
      },
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(ClienteSimple.fromJson).toList();
  }

  Future<List<SucursalSimple>> sucursalesDeCliente(int idCliente) async {
    final res = await _dio.get<List<dynamic>>(
      '/clientes/$idCliente/sucursales',
    );
    return res.data!
        .cast<Map<String, dynamic>>()
        .map(SucursalSimple.fromJson)
        .toList();
  }

  Future<List<LugarEntregaSimple>> lugaresEntregaListar({String? q}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/lugares-entrega',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q},
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(LugarEntregaSimple.fromJson).toList();
  }

  Future<List<SubpedidoTipoSimple>> tiposSubpedidoListar({String? q}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/subpedidos-tipos',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q},
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(SubpedidoTipoSimple.fromJson).toList();
  }

  Future<List<VehiculoEntregaSimple>> vehiculosListar({String? q}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/vehiculos',
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q, 'limit': 50},
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(VehiculoEntregaSimple.fromJson).toList();
  }

  // =========================================================
  // NUEVO SUBPEDIDO DESDE ESTÁNDAR (ver `NuevoSubpedidoSheet`)
  // =========================================================

  /// Plantillas de "Pedido Estándar" activas del cliente — la app de
  /// depósito solo permite cargar subpedidos a partir de una de estas, no
  /// crearlos en blanco (a diferencia de `ModalNuevoSubpedido.jsx` en la
  /// web, que también deja elegir un tipo suelto y cargar ítems a mano).
  ///
  /// `filtrarSucursal` (contexto de un pedido): los del cliente + los de
  /// `idClienteSucursal`, nunca los de otras sucursales; sin sucursal, solo
  /// los del cliente. Sin el flag vienen todos.
  Future<List<PedidoEstandarResumen>> estandaresDeCliente(
    int idCliente, {
    String? q,
    int? idClienteSucursal,
    bool filtrarSucursal = false,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/estandar',
      queryParameters: {
        'id_cliente': idCliente,
        if (q != null && q.isNotEmpty) 'q': q,
        if (filtrarSucursal) 'filtrar_sucursal': true,
        if (idClienteSucursal != null) 'id_cliente_sucursal': idClienteSucursal,
      },
    );
    final items = (res.data!['items'] as List).cast<Map<String, dynamic>>();
    return items.map(PedidoEstandarResumen.fromJson).toList();
  }

  Future<EstandarAplicarResultado> aplicarEstandar({
    required int idPedidoEstandar,
    required int idPedido,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/estandar/$idPedidoEstandar/aplicar',
      data: {'id_pedido': idPedido},
    );
    return EstandarAplicarResultado.fromJson(res.data!);
  }

  /// Subpedidos (con cantidad de productos) de una plantilla estándar.
  Future<List<EstandarSubpedidoOpcion>> subpedidosDeEstandar(
    int idPedidoEstandar,
  ) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/pedidos/estandar/$idPedidoEstandar',
    );
    final subs = (res.data!['subpedidos'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return subs.map(EstandarSubpedidoOpcion.fromJson).toList();
  }

  /// Carga los ítems de un subpedido del estándar en un subpedido existente
  /// (BORRADOR, vacío). Devuelve cuántos ítems se cargaron.
  Future<int> cargarEstandarEnSubpedido({
    required int idPedidoEstandar,
    required int idPedidoEstandarSubpedido,
    required int idPedidoSubpedido,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/estandar/$idPedidoEstandar/cargar-en-subpedido',
      data: {
        'id_pedido_estandar_subpedido': idPedidoEstandarSubpedido,
        'id_pedido_subpedido': idPedidoSubpedido,
      },
    );
    return (res.data!['total_items'] as num?)?.toInt() ?? 0;
  }

  // =========================================================
  // MENÚ DE AJUSTES DEL PEDIDO (ver `PedidoInfoScreen`)
  // =========================================================

  /// `patch` solo puede traer claves editables según el estado del pedido
  /// (BORRADOR/ACTIVO, ver `EDITABLE_FIELDS_*` en `pedidos_service.py`) —
  /// acá se usa nada más para ETA (`eta`) y lugar de entrega
  /// (`id_lugar_entrega`).
  Future<PedidoDetalle> patch({
    required int idPedido,
    required int expectedVersion,
    required Map<String, dynamic> patch,
  }) async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/pedidos/$idPedido',
      data: {'expected_version': expectedVersion, 'patch': patch},
    );
    return PedidoDetalle.fromJson(res.data!);
  }

  /// Anula el pedido completo: todos sus subpedidos activos pasan a
  /// `ANULADO` y se liberan sus reservas de stock (ver `pedido_anular`).
  Future<PedidoAnularResultado> anular({
    required int idPedido,
    required int expectedVersion,
    String? observacion,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/pedido/$idPedido/anular',
      data: {
        'id_pedido': idPedido,
        'expected_version': expectedVersion,
        'observacion': observacion,
      },
    );
    return PedidoAnularResultado.fromJson(res.data!);
  }

  /// Anula un subpedido — mismo endpoint que "Anular" en la web
  /// (`SubpedidoPanel.jsx`): libera reservas, reacomoda lo ya pickeado a una
  /// ubicación REACOMODO y cierra las zonas de picking abiertas.
  Future<SubpedidoAnularResultado> anularSubpedido({
    required int idPedidoSubpedido,
    required int expectedVersion,
    String? observacion,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/anular',
      data: {
        'id_pedido_subpedido': idPedidoSubpedido,
        'expected_version': expectedVersion,
        'observacion': observacion,
      },
    );
    return SubpedidoAnularResultado.fromJson(res.data!);
  }

  // =========================================================
  // SUBPEDIDO: CONFIRMAR (ver `SubpedidoItemsScreen`)
  // =========================================================

  /// BORRADOR → CONFIRMADO: crea las reservas de stock de todos los ítems
  /// activos (ver `subpedido_confirmacion_service.py::subpedido_confirmar`).
  Future<SubpedidoConfirmarResultado> confirmarSubpedido({
    required int idPedidoSubpedido,
    required int expectedVersion,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/confirmar',
      data: {
        'id_pedido_subpedido': idPedidoSubpedido,
        'expected_version': expectedVersion,
      },
    );
    return SubpedidoConfirmarResultado.fromJson(res.data!);
  }

  /// Marca "esperar" (`acepta_fulfillment = 0`, libera la reserva física de
  /// picking si la hubiera) para los ítems que quedaron con cantidad
  /// pendiente tras confirmar — ver `subpedido_aplicar_decisiones_service.py`.
  /// La app de depósito no ofrece el picker de decisiones por ítem que tiene
  /// la web (combinar / compra externa / eliminar); todo lo sin stock queda
  /// en espera automática de reposición.
  Future<void> aplicarDecisionEsperar({
    required int idPedidoSubpedido,
    required List<int> idsItems,
  }) async {
    if (idsItems.isEmpty) return;
    await _dio.post<Map<String, dynamic>>(
      '/pedidos/subpedidos/$idPedidoSubpedido/aplicar-decisiones',
      data: {
        'items': idsItems
            .map(
              (id) => {'id_pedido_subpedido_item': id, 'decision': 'esperar'},
            )
            .toList(),
      },
    );
  }
}
