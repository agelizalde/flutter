import '../../../core/utils/parsing.dart' show parseDateOrNull, parseDouble;

/// Detalle de `GET /pedidos/{id}` / `GET /pedidos/buscar/{codigo}` (ver
/// `pedidos_service.py::pedidos_get`). Solo lo necesario para la vista de
/// solo lectura del escaneo contextual (`PedidoInfoScreen`) — mismo alcance
/// que `OcInfoScreen` para una OC.
class PedidoDetalle {
  PedidoDetalle({
    required this.idPedido,
    required this.idCliente,
    required this.codigoPedido,
    required this.estado,
    required this.rowVersion,
    required this.clienteNombre,
    this.idClienteSucursal,
    this.clienteSucursalNombre,
    this.eta,
    this.observaciones,
    this.idLugarEntrega,
    this.lugarEntregaNombre,
    this.idVehiculoEntrega,
    this.vehiculoNombre,
    this.vehiculoPatente,
    this.esSimplificado = false,
  });

  factory PedidoDetalle.fromJson(Map<String, dynamic> j) => PedidoDetalle(
    idPedido: j['id_pedido'] as int,
    idCliente: j['id_cliente'] as int,
    codigoPedido: j['codigo_pedido'] as String? ?? '',
    estado: j['estado'] as String? ?? 'BORRADOR',
    rowVersion: j['row_version'] as int? ?? 1,
    clienteNombre: (j['cliente_razon_social'] as String?)?.isNotEmpty == true
        ? j['cliente_razon_social'] as String
        : (j['cliente_nombre'] as String? ?? ''),
    idClienteSucursal: j['id_cliente_sucursal'] as int?,
    clienteSucursalNombre: j['cliente_sucursal_nombre'] as String?,
    eta: parseDateOrNull(j['eta']),
    observaciones: j['observaciones'] as String?,
    idLugarEntrega: j['id_lugar_entrega'] as int?,
    lugarEntregaNombre: j['lugar_entrega_nombre'] as String?,
    idVehiculoEntrega: j['id_vehiculo_entrega'] as int?,
    vehiculoNombre: j['vehiculo_nombre'] as String?,
    vehiculoPatente: j['vehiculo_patente'] as String?,
    esSimplificado: j['es_simplificado'] == true || j['es_simplificado'] == 1,
  );

  final int idPedido;
  final int idCliente;
  final String codigoPedido;

  /// 'BORRADOR' | 'ACTIVO' | 'FINALIZADO' | 'ANULADO'
  final String estado;

  /// Para el `expected_version` de PATCH/anular — control de concurrencia
  /// optimista (ver `pedidos_service.py::pedidos_patch`).
  final int rowVersion;
  final String clienteNombre;

  /// Sucursal del cliente del pedido — filtra qué estándares se ofrecen
  /// (los del cliente + los de esta sucursal, ver `PedidoEstandarResumen`).
  final int? idClienteSucursal;
  final String? clienteSucursalNombre;
  final DateTime? eta;
  final String? observaciones;
  final int? idLugarEntrega;
  final String? lugarEntregaNombre;

  /// Móvil de entrega del pedido (`pedidos.id_vehiculo_entrega`) — editable
  /// con "Modificar móvil" en `PedidoInfoScreen`.
  final int? idVehiculoEntrega;
  final String? vehiculoNombre;
  final String? vehiculoPatente;

  /// Pedido nacido con "Pedido simplificado" (`pedidos.es_simplificado`, ver
  /// `pedidos_simplificado_service.py`): `PedidoInfoScreen` lo muestra sin
  /// lista de subpedidos y con el botón "Entregar pedido".
  final bool esSimplificado;
}

/// Fila de `GET /pedidos/subpedidos/list?id_pedido=` (ver
/// `subpedidos_service.py::subpedidos_list`) — solo lo necesario para
/// listar los subpedidos de un pedido en `PedidoInfoScreen`.
class SubpedidoResumen {
  SubpedidoResumen({
    required this.idPedidoSubpedido,
    required this.idPedido,
    required this.estado,
    required this.tipoNombre,
    required this.totalItemsActivos,
    required this.rowVersion,
    this.nombre,
  });

  factory SubpedidoResumen.fromJson(Map<String, dynamic> j) => SubpedidoResumen(
    idPedidoSubpedido: j['id_pedido_subpedido'] as int,
    idPedido: j['id_pedido'] as int,
    estado: j['estado'] as String? ?? 'BORRADOR',
    tipoNombre: j['tipo_nombre'] as String? ?? '',
    totalItemsActivos: j['total_items_activos'] as int? ?? 0,
    rowVersion: j['row_version'] as int? ?? 1,
    nombre: (j['nombre'] as String?)?.trim().isNotEmpty == true
        ? (j['nombre'] as String).trim()
        : null,
  );

  final int idPedidoSubpedido;

  /// Nombre/referencia opcional del subpedido (`ps.nombre`, se edita en la
  /// web con el lápiz de la pestaña). `null` si no tiene.
  final String? nombre;

  /// Pedido dueño de este subpedido (`ps.id_pedido`) — necesario para poder
  /// invalidar `pedidoSubpedidosProvider`/`pedidoInfoProvider` desde
  /// `SubpedidoItemsScreen` al confirmar (ver ahí).
  final int idPedido;

  /// 'BORRADOR' | 'CONFIRMADO' | 'PICKING' | 'CONTROL' | 'EXPEDIDO' |
  /// 'ENTREGADO' | 'PEND_CONTROL_GER' | 'PEND_FACTURAR' | 'FACTURADO' |
  /// 'ANULADO'
  final String estado;
  final String tipoNombre;
  final int totalItemsActivos;

  /// Para el `expected_version` de `POST .../confirmar` — control de
  /// concurrencia optimista (ver `subpedido_confirmacion_service.py`).
  final int rowVersion;
}

/// Fila de `GET /pedidos/subpedidos/ver` (ver
/// `pedidos_rout.py::ver_subpedidos_seguimiento_deposito`) — módulo
/// "Pedidos" de la app de depósito. El backend ya filtra por el conjunto
/// de estados que el usuario puede ver según su permiso (ver
/// `ESTADOS_SEGUIMIENTO_DEPOSITO` / `pedidos_subpedidos.aprobar_entrega`),
/// acá solo se muestra lo que llega.
/// Móvil de entrega para mostrar en la lista de seguimiento: el nombre del
/// vehículo, o la patente si no tiene nombre cargado.
String? _vehiculoDisplay(Map<String, dynamic> j) {
  final nombre = (j['vehiculo_nombre'] as String?)?.trim();
  if (nombre != null && nombre.isNotEmpty) return nombre;
  final patente = (j['vehiculo_patente'] as String?)?.trim();
  return patente != null && patente.isNotEmpty ? patente : null;
}

class SubpedidoSeguimiento {
  SubpedidoSeguimiento({
    required this.idPedidoSubpedido,
    required this.idPedido,
    required this.codigoPedido,
    required this.estado,
    required this.tipoNombre,
    required this.clienteNombre,
    this.sucursalNombre,
    this.sucursalTipoCodigo,
    this.sucursalTipoNombre,
    this.lugarEntregaNombre,
    this.vehiculoNombre,
    this.eta,
    this.observacion,
    required this.totalItemsActivos,
  });

  factory SubpedidoSeguimiento.fromJson(Map<String, dynamic> j) =>
      SubpedidoSeguimiento(
        idPedidoSubpedido: j['id_pedido_subpedido'] as int,
        idPedido: j['id_pedido'] as int,
        codigoPedido: j['codigo_pedido'] as String? ?? '',
        estado: j['estado'] as String? ?? 'BORRADOR',
        tipoNombre: j['tipo_nombre'] as String? ?? '',
        clienteNombre:
            (j['cliente_razon_social'] as String?)?.isNotEmpty == true
            ? j['cliente_razon_social'] as String
            : (j['cliente_nombre'] as String? ?? ''),
        sucursalNombre: j['sucursal_nombre'] as String?,
        sucursalTipoCodigo: j['sucursal_tipo_codigo'] as String?,
        sucursalTipoNombre: j['sucursal_tipo_nombre'] as String?,
        lugarEntregaNombre: j['lugar_entrega_nombre'] as String?,
        vehiculoNombre: _vehiculoDisplay(j),
        // La ETA casi siempre se carga en el pedido y el subpedido queda en
        // NULL: si el subpedido no tiene una propia, hereda la del pedido.
        eta: parseDateOrNull(j['eta']) ?? parseDateOrNull(j['pedido_eta']),
        observacion: j['observacion'] as String?,
        totalItemsActivos: j['total_items_activos'] as int? ?? 0,
      );

  final int idPedidoSubpedido;
  final int idPedido;
  final String codigoPedido;
  final String estado;
  final String tipoNombre;
  final String clienteNombre;
  final String? sucursalNombre;

  /// Tipo de sucursal del cliente (`clientes_sucursal_tipo`, ej. "OFI" /
  /// "Remolcador") — decide el ícono del pedido en la lista de seguimiento.
  final String? sucursalTipoCodigo;
  final String? sucursalTipoNombre;

  /// Lugar de entrega del subpedido (`lugares_entrega`) — puede diferir de
  /// la sucursal del cliente (ej. un depósito o dirección puntual).
  final String? lugarEntregaNombre;

  /// Móvil de entrega del subpedido (`vehiculos_entrega`): nombre, o la
  /// patente si no tiene nombre.
  final String? vehiculoNombre;
  final DateTime? eta;
  final String? observacion;
  final int totalItemsActivos;
}

/// Fila de `GET /pedidos/sin-subpedidos` (ver
/// `pedidos_service.py::pedidos_sin_subpedidos`) — complemento de
/// `SubpedidoSeguimiento` en `PedidosHomeScreen`: pedidos `ACTIVO` que
/// todavía no tienen ningún subpedido (típicamente uno recién creado desde
/// esta misma app, ver `NuevoPedidoSheet`) y por eso no aparecen en el
/// listado de seguimiento, que parte de la tabla de subpedidos.
class PedidoSinSubpedidos {
  PedidoSinSubpedidos({
    required this.idPedido,
    required this.codigoPedido,
    required this.clienteNombre,
    this.sucursalNombre,
    this.sucursalTipoCodigo,
    this.sucursalTipoNombre,
    this.lugarEntregaNombre,
    this.vehiculoNombre,
    this.eta,
  });

  factory PedidoSinSubpedidos.fromJson(Map<String, dynamic> j) =>
      PedidoSinSubpedidos(
        idPedido: j['id_pedido'] as int,
        codigoPedido: j['codigo_pedido'] as String? ?? '',
        clienteNombre:
            (j['cliente_razon_social'] as String?)?.isNotEmpty == true
            ? j['cliente_razon_social'] as String
            : (j['cliente_nombre'] as String? ?? ''),
        sucursalNombre: j['sucursal_nombre'] as String?,
        sucursalTipoCodigo: j['sucursal_tipo_codigo'] as String?,
        sucursalTipoNombre: j['sucursal_tipo_nombre'] as String?,
        lugarEntregaNombre: j['lugar_entrega_nombre'] as String?,
        vehiculoNombre: _vehiculoDisplay(j),
        eta: parseDateOrNull(j['eta']),
      );

  final int idPedido;
  final String codigoPedido;
  final String clienteNombre;
  final String? sucursalNombre;
  final String? sucursalTipoCodigo;
  final String? sucursalTipoNombre;
  final String? lugarEntregaNombre;

  /// Móvil de entrega del pedido (`pedidos.id_vehiculo_entrega`).
  final String? vehiculoNombre;
  final DateTime? eta;
}

/// Fila de `GET /pedidos/items/list?id_pedido_subpedido=` (ver
/// `subpedidos_items_service.py::subpedidos_items_list`) — ítems de un
/// subpedido para `SubpedidoItemsScreen`, mismo alcance que la tabla de
/// ítems de la web (`ItemsTable.jsx`): producto, cantidad y estado.
class SubpedidoItemResumen {
  SubpedidoItemResumen({
    required this.idPedidoSubpedidoItem,
    required this.idPedidoSubpedido,
    required this.idProducto,
    this.idUnidad,
    required this.productoNombre,
    this.codigoInterno,
    required this.cantidad,
    this.unidadSimbolo,
    this.unidadNombre,
    required this.estado,
    this.observacion,
    this.nombreProductoCliente,
    this.nombreUnidadCliente,
    this.clienteProducto,
    this.clienteUnidad,
    this.clienteMarca,
    this.clienteObservacion,
    this.marcaNombre,
    this.cantidadPickeada = 0,
    this.compraExterna = false,
    this.idItemOrigen,
    this.tipoVinculo,
    this.unidadPermiteDecimales = true,
  });

  /// Lo realmente pickeado, en la unidad del ítem.
  final double cantidadPickeada;

  /// Se compra fuera (`compra_externa = 1`): no se pickea del depósito, se da
  /// por completado.
  final bool compraExterna;

  /// Ítem del que salió este (resolución de un faltante): se muestra debajo
  /// de ese ítem. [tipoVinculo]: 'REEMPLAZO' | 'COMPRA_EXTERNA'.
  final int? idItemOrigen;
  final String? tipoVinculo;

  /// El ítem figura como pickeado (o más adelante) pero se pickeó menos de lo
  /// pedido — típico cuando no había stock para todo: solo se reservó y
  /// pickeó lo que había.
  bool get pickeoIncompleto =>
      !compraExterna &&
      const {
        'PICKING_PARCIAL',
        'PICKEADO',
        'CONTROL_PARCIAL',
        'CONTROLADO',
      }.contains(estado) &&
      cantidadPickeada + 0.0005 < cantidad;

  factory SubpedidoItemResumen.fromJson(Map<String, dynamic> j) =>
      SubpedidoItemResumen(
        idPedidoSubpedidoItem: j['id_pedido_subpedido_item'] as int,
        idPedidoSubpedido: j['id_pedido_subpedido'] as int? ?? 0,
        idProducto: j['id_producto'] as int? ?? 0,
        idUnidad: j['id_unidad'] as int?,
        productoNombre: j['producto_nombre'] as String? ?? '',
        codigoInterno: j['codigo_interno'] as String?,
        cantidad: parseDouble(j['cantidad']),
        unidadSimbolo: j['unidad_simbolo'] as String?,
        unidadNombre: j['unidad_nombre'] as String?,
        estado: j['estado'] as String? ?? 'PENDIENTE',
        observacion: j['observacion'] as String?,
        nombreProductoCliente: j['nombre_producto_cliente'] as String?,
        nombreUnidadCliente: j['nombre_unidad_cliente'] as String?,
        clienteProducto: j['cliente_producto'] as String?,
        clienteUnidad: j['cliente_unidad'] as String?,
        clienteMarca: j['cliente_marca'] as String?,
        clienteObservacion: j['cliente_observacion'] as String?,
        marcaNombre: j['marca_nombre'] as String?,
        cantidadPickeada: parseDouble(j['cantidad_pickeada_unidad_item']),
        compraExterna: j['compra_externa'] == 1 || j['compra_externa'] == true,
        idItemOrigen: j['id_item_origen'] as int?,
        tipoVinculo: j['tipo_vinculo'] as String?,
        unidadPermiteDecimales:
            j['unidad_permite_decimales'] == null ||
            j['unidad_permite_decimales'] == 1 ||
            j['unidad_permite_decimales'] == true,
      );

  /// La unidad del ítem acepta decimales (`unidades.permite_decimales`).
  final bool unidadPermiteDecimales;

  /// Marca de NUESTRO producto (`marcas.nombre`). Ver [marcaPropia].
  final String? marcaNombre;

  /// Marca propia limpia — `null` si no tiene o es el placeholder "-".
  String? get marcaPropia {
    final m = _limpio(marcaNombre);
    return (m == null || m == '-') ? null : m;
  }

  /// Observación propia (de la línea del pedido), limpia.
  String? get observacionPropia => _limpio(observacion);

  final int idPedidoSubpedidoItem;
  final int idPedidoSubpedido;
  final int idProducto;
  final int? idUnidad;
  final String productoNombre;
  final String? codigoInterno;
  final double cantidad;
  final String? unidadSimbolo;
  final String? unidadNombre;

  /// 'PENDIENTE' | 'RESERVA_PARCIAL' | 'RESERVADO' | 'PICKING_PARCIAL' |
  /// 'PICKEADO' | 'CONTROL_PARCIAL' | 'CONTROLADO' | 'EXPEDIDO' | 'ENTREGADO'
  final String estado;
  final String? observacion;

  /// Lo guardado en la línea (Pedido Estándar / Excel) — se reenvía tal cual
  /// al editar el ítem para no perderlo.
  final String? nombreProductoCliente;
  final String? nombreUnidadCliente;

  /// Cómo lo ve el CLIENTE, ya resuelto por el backend (línea → presupuesto
  /// de la lista de precios → diccionario). Ver `_enriquecer_datos_cliente`.
  final String? clienteProducto;
  final String? clienteUnidad;
  final String? clienteMarca;
  final String? clienteObservacion;

  static String? _limpio(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v.trim();

  String? get productoClienteFinal =>
      _limpio(clienteProducto) ?? _limpio(nombreProductoCliente);
  String? get unidadClienteFinal =>
      _limpio(clienteUnidad) ?? _limpio(nombreUnidadCliente);
  String? get marcaCliente => _limpio(clienteMarca);
  String? get observacionCliente => _limpio(clienteObservacion);

  /// ¿Hay datos del cliente (diccionario/presupuesto/línea) para este ítem?
  bool get tieneDatosCliente =>
      productoClienteFinal != null || unidadClienteFinal != null;

  /// ¿Ya hay producto retirado/pickeado? Cambiarlo genera despickeo a REACOMODO.
  bool get tienePicking => const {
    'PICKING_PARCIAL',
    'PICKEADO',
    'CONTROL_PARCIAL',
    'CONTROLADO',
  }.contains(estado);
}

/// Resultado de `POST /pedidos/subpedidos/{id}/confirmar` (ver
/// `subpedido_confirmacion_service.py::subpedido_confirmar`) — solo lo que
/// necesita `SubpedidoItemsScreen`: el nuevo estado para refrescar el badge,
/// y qué ítems quedaron con cantidad pendiente (`detalle_reservas[].
/// cantidad_pendiente > 0`) porque no había stock suficiente al reservar. A
/// diferencia de la web (que ahí abre un picker de decisión por ítem:
/// confirmar/combinar/esperar/compra externa/eliminar), esta app aplica
/// "esperar" automático sobre esos ítems — ver `aplicarDecisionEsperar` en
/// `PedidosApi`.
class SubpedidoConfirmarResultado {
  SubpedidoConfirmarResultado({
    required this.nuevoEstado,
    required this.idsItemsSinStock,
  });

  factory SubpedidoConfirmarResultado.fromJson(Map<String, dynamic> j) {
    final detalle = (j['detalle_reservas'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final pendientes = detalle
        .where((d) => parseDouble(d['cantidad_pendiente']) > 0.0001)
        .map((d) => d['id_pedido_subpedido_item'] as int)
        .toList();
    return SubpedidoConfirmarResultado(
      nuevoEstado: j['nuevo_estado'] as String? ?? 'CONFIRMADO',
      idsItemsSinStock: pendientes,
    );
  }

  final String nuevoEstado;
  final List<int> idsItemsSinStock;
}

/// Fila de `GET /pedidos/estandar?id_cliente=` (ver
/// `pedidos_estandar_service.py::estandar_list`) — plantillas de "Pedido
/// Estándar" del cliente, para el picker de `NuevoSubpedidoSheet`. Solo se
/// piden las activas (`incluir_inactivos` default `false`): a diferencia de
/// la web, acá no hay forma de desactivar/reactivar, así que no tiene
/// sentido ofrecer una inactiva para elegir.
class PedidoEstandarResumen {
  PedidoEstandarResumen({
    required this.idPedidoEstandar,
    required this.nombre,
    this.descripcion,
    required this.cantidadSubpedidos,
    required this.cantidadItems,
    this.idClienteSucursal,
    this.sucursalNombre,
  });

  factory PedidoEstandarResumen.fromJson(Map<String, dynamic> j) =>
      PedidoEstandarResumen(
        idPedidoEstandar: j['id_pedido_estandar'] as int,
        nombre: j['nombre'] as String? ?? '',
        descripcion: j['descripcion'] as String?,
        cantidadSubpedidos: j['cantidad_subpedidos'] as int? ?? 0,
        cantidadItems: j['cantidad_items'] as int? ?? 0,
        idClienteSucursal: j['id_cliente_sucursal'] as int?,
        sucursalNombre: j['sucursal_nombre'] as String?,
      );

  final int idPedidoEstandar;
  final String nombre;
  final String? descripcion;
  final int cantidadSubpedidos;
  final int cantidadItems;

  /// `null` = estándar de todo el cliente; si no, solo para pedidos de esa
  /// sucursal (`pedidos_estandar.id_cliente_sucursal`).
  final int? idClienteSucursal;
  final String? sucursalNombre;

  /// Del cliente → sirve para cualquier pedido; de una sucursal → solo
  /// para pedidos de esa sucursal (nunca para otras ni sin sucursal).
  bool visibleParaSucursal(int? idSucursal) =>
      idClienteSucursal == null || idClienteSucursal == idSucursal;

  /// Subtítulo para los pickers: cantidades + sucursal si es de una.
  String get subtitulo =>
      '$cantidadSubpedidos subpedido${cantidadSubpedidos != 1 ? 's' : ''} · '
      '$cantidadItems ítem${cantidadItems != 1 ? 's' : ''}'
      '${sucursalNombre != null ? ' · $sucursalNombre' : ''}';
}

/// Resultado de `POST /pedidos/estandar/{id}/aplicar` (ver
/// `pedidos_estandar_service.py::estandar_aplicar`) — crea, en una sola
/// transacción, todos los subpedidos + ítems de la plantilla elegida sobre
/// el pedido actual.
class EstandarAplicarResultado {
  EstandarAplicarResultado({
    required this.nombreEstandar,
    required this.totalSubpedidos,
    required this.totalItems,
  });

  factory EstandarAplicarResultado.fromJson(Map<String, dynamic> j) =>
      EstandarAplicarResultado(
        nombreEstandar: j['nombre_estandar'] as String? ?? '',
        totalSubpedidos: j['total_subpedidos'] as int? ?? 0,
        totalItems: j['total_items'] as int? ?? 0,
      );

  final String nombreEstandar;
  final int totalSubpedidos;
  final int totalItems;
}

/// Resultado de `POST /pedidos/subpedidos/pedido/{id}/anular` (ver
/// `subpedido_confirmacion_anulacion_reac.py::pedido_anular`) — anula todos
/// los subpedidos activos del pedido y libera sus reservas de stock.
class PedidoAnularResultado {
  PedidoAnularResultado({required this.subpedidosAnulados});

  factory PedidoAnularResultado.fromJson(Map<String, dynamic> j) =>
      PedidoAnularResultado(
        subpedidosAnulados: j['subpedidos_anulados'] as int? ?? 0,
      );

  final int subpedidosAnulados;
}

/// Resultado de `POST /pedidos/subpedidos/{id}/anular` (ver
/// `subpedido_confirmacion_anulacion_reac.py::subpedido_anular`): libera
/// reservas, reacomoda lo ya pickeado y, si era el último subpedido vivo,
/// anula también el pedido.
class SubpedidoAnularResultado {
  SubpedidoAnularResultado({
    required this.pedidoAnulado,
    required this.productosReacomodados,
  });

  factory SubpedidoAnularResultado.fromJson(Map<String, dynamic> j) =>
      SubpedidoAnularResultado(
        pedidoAnulado: j['pedido_anulado'] as bool? ?? false,
        productosReacomodados:
            (j['productos_reacomodados'] as num?)?.toInt() ?? 0,
      );

  final bool pedidoAnulado;

  /// Filas de picking que ya se habían retirado y volvieron a una ubicación
  /// REACOMODO (alguien tiene que guardarlas).
  final int productosReacomodados;
}

/// Config de creación de pedidos por almacén (`GET
/// /ventas/pedidos-config/config`, ver `pedidos_config_service.py` /
/// `NuevoPedidoModal.jsx` — `CONFIG_CREACION_DEFAULT`). Gobierna qué campos
/// de `NuevoPedidoSheet` se muestran y cuáles son obligatorios; estos
/// defaults reproducen el comportamiento de siempre (todo habilitado, nada
/// obligatorio) para cuando el fetch falla (sin permiso `pedidos_config.ver`,
/// migración sin correr, etc.) — mismo criterio que el `.catch()` de la web.
class PedidosConfigCreacion {
  const PedidosConfigCreacion({
    this.sucursalHabilitada = true,
    this.sucursalObligatoria = false,
    this.etaHabilitada = true,
    this.etaObligatoria = false,
    this.lugarEntregaHabilitado = true,
    this.lugarEntregaObligatorio = false,
    this.vehiculoEntregaHabilitado = true,
    this.vehiculoEntregaObligatorio = false,
    this.observacionHabilitada = true,
    this.permisoPgnHabilitado = true,
    this.permisoAduanaHabilitado = true,
    this.origenVacioHabilitado = true,
    this.origenEstandarHabilitado = true,
    this.simplificadoDisponible = false,
    this.appSubpedidoBlancoHabilitado = false,
    this.appSubpedidoEstandarHabilitado = true,
  });

  factory PedidosConfigCreacion.fromJson(
    Map<String, dynamic> j,
  ) => PedidosConfigCreacion(
    sucursalHabilitada: j['sucursal_habilitada'] as bool? ?? true,
    sucursalObligatoria: j['sucursal_obligatoria'] as bool? ?? false,
    etaHabilitada: j['eta_habilitada'] as bool? ?? true,
    etaObligatoria: j['eta_obligatoria'] as bool? ?? false,
    lugarEntregaHabilitado: j['lugar_entrega_habilitado'] as bool? ?? true,
    lugarEntregaObligatorio: j['lugar_entrega_obligatorio'] as bool? ?? false,
    vehiculoEntregaHabilitado:
        j['vehiculo_entrega_habilitado'] as bool? ?? true,
    vehiculoEntregaObligatorio:
        j['vehiculo_entrega_obligatorio'] as bool? ?? false,
    observacionHabilitada: j['observacion_habilitada'] as bool? ?? true,
    permisoPgnHabilitado: j['permiso_pgn_habilitado'] as bool? ?? true,
    permisoAduanaHabilitado: j['permiso_aduana_habilitado'] as bool? ?? true,
    origenVacioHabilitado: j['origen_vacio_habilitado'] as bool? ?? true,
    origenEstandarHabilitado: j['origen_estandar_habilitado'] as bool? ?? true,
    simplificadoDisponible: j['simplificado_disponible'] as bool? ?? false,
    appSubpedidoBlancoHabilitado:
        j['app_subpedido_blanco_habilitado'] as bool? ?? false,
    appSubpedidoEstandarHabilitado:
        j['app_subpedido_estandar_habilitado'] as bool? ?? true,
  );

  final bool sucursalHabilitada;
  final bool sucursalObligatoria;
  final bool etaHabilitada;
  final bool etaObligatoria;
  final bool lugarEntregaHabilitado;
  final bool lugarEntregaObligatorio;
  final bool vehiculoEntregaHabilitado;
  final bool vehiculoEntregaObligatorio;
  final bool observacionHabilitada;
  final bool permisoPgnHabilitado;
  final bool permisoAduanaHabilitado;

  /// "Cargar subpedido desde la app" (Ajustes -> Ventas -> Nuevo pedido):
  /// qué opciones ofrece el menú de `PedidoInfoScreen` para agregar un
  /// subpedido a un pedido ya creado. En blanco = solo el tipo, los ítems se
  /// cargan desde la web; estándar = aplicar un Pedido Estándar del cliente.
  final bool appSubpedidoBlancoHabilitado;
  final bool appSubpedidoEstandarHabilitado;

  /// El origen "excel" de la web (subir el Excel del cliente) no está
  /// disponible en esta app — no hay selector de archivos ni parser de
  /// planillas en Flutter, se resuelve siempre desde la web. Por eso acá
  /// solo se leen los otros dos orígenes.
  final bool origenVacioHabilitado;
  final bool origenEstandarHabilitado;

  /// "Pedido simplificado" prendido Y el almacén cumple sus requisitos
  /// (sin picking/control/expedición, entrega simple) — lo resuelve el
  /// servidor (`pedidos_config_get`). Con esto en true, `NuevoPedidoSheet`
  /// pide el tipo de subpedido en vez del origen y crea con
  /// `POST /pedidos/simplificado` (pedido + subpedido ya confirmado).
  final bool simplificadoDisponible;
}

/// Fila de `GET /pedidos/subpedidos-tipos` (ver `subpedidos_tipo_service.py`)
/// — picker "Tipo de subpedido" del pedido simplificado.
class SubpedidoTipoSimple {
  SubpedidoTipoSimple({
    required this.idPedidoSubpedidoTipo,
    required this.nombre,
  });

  factory SubpedidoTipoSimple.fromJson(Map<String, dynamic> j) =>
      SubpedidoTipoSimple(
        idPedidoSubpedidoTipo: j['id_pedido_subpedido_tipo'] as int,
        nombre: j['nombre'] as String? ?? '',
      );

  final int idPedidoSubpedidoTipo;
  final String nombre;
}

// =========================================================
// PICKERS DE "NUEVO PEDIDO" (`NuevoPedidoSheet`)
// =========================================================
//
// Modelos livianos, de solo lectura, que no pertenecen al dominio de
// pedidos pero son los catálogos que arma la cabecera de un pedido nuevo
// (mismo campo por campo que `NuevoPedidoModal.jsx` en la web). No se
// reutilizan modelos de otras features porque acá alcanza con el mínimo
// para mostrar y elegir.

/// Fila de `GET /clientes` (ver `clientes_service.py::clientes_list`).
class ClienteSimple {
  ClienteSimple({
    required this.idCliente,
    required this.nombre,
    this.razonSocial,
    this.pedidoSimplificado = false,
  });

  factory ClienteSimple.fromJson(Map<String, dynamic> j) => ClienteSimple(
    idCliente: j['id_cliente'] as int,
    nombre: j['nombre'] as String? ?? '',
    razonSocial: j['razon_social'] as String?,
    pedidoSimplificado:
        j['pedido_simplificado'] == true || j['pedido_simplificado'] == 1,
  );

  final int idCliente;
  final String nombre;
  final String? razonSocial;

  /// "Pedido simplificado" de la ficha del cliente (web): sus pedidos se
  /// crean SIEMPRE simplificados, aunque el almacén tenga Operaciones
  /// prendido — ver `pedidos_simplificado_service.py`.
  final bool pedidoSimplificado;

  /// Mismo criterio que `clienteNombre` en `SubpedidoSeguimiento`: razón
  /// social si existe, si no el nombre de fantasía.
  String get etiqueta =>
      razonSocial?.isNotEmpty == true ? razonSocial! : nombre;
}

/// Fila de `GET /clientes/{id}/sucursales` (ver `clientes_ver.py::clientes_ver_sucursales`).
class SucursalSimple {
  SucursalSimple({required this.idSucursal, required this.nombre});

  factory SucursalSimple.fromJson(Map<String, dynamic> j) => SucursalSimple(
    idSucursal: j['id_sucursal'] as int,
    nombre: j['nombre'] as String? ?? '',
  );

  final int idSucursal;
  final String nombre;
}

/// Fila de `GET /lugares-entrega` (ver `lugares_entrega_service.py`).
class LugarEntregaSimple {
  LugarEntregaSimple({required this.idLugar, required this.nombre});

  factory LugarEntregaSimple.fromJson(Map<String, dynamic> j) =>
      LugarEntregaSimple(
        idLugar: j['id_lugar'] as int,
        nombre: j['nombre'] as String? ?? '',
      );

  final int idLugar;
  final String nombre;
}

/// Fila de `GET /vehiculos` (tabla `vehiculos_entrega`, ver `vehiculos_service.py`).
class VehiculoEntregaSimple {
  VehiculoEntregaSimple({
    required this.idVehiculo,
    required this.nombre,
    this.patente,
  });

  factory VehiculoEntregaSimple.fromJson(Map<String, dynamic> j) =>
      VehiculoEntregaSimple(
        idVehiculo: j['id_vehiculo'] as int,
        nombre: j['nombre'] as String? ?? '',
        patente: j['patente'] as String?,
      );

  final int idVehiculo;
  final String nombre;
  final String? patente;
}

/// Excel del cliente adjuntado a un subpedido desde la app, pendiente de
/// cargarse desde la web (ver subpedido_excel_app_service.py).
class SubpedidoExcelAdjunto {
  const SubpedidoExcelAdjunto({
    required this.id,
    required this.nombreOriginal,
    this.usuario,
    this.creadoEn,
  });

  final int id;
  final String nombreOriginal;
  final String? usuario;
  final DateTime? creadoEn;

  factory SubpedidoExcelAdjunto.fromJson(Map<String, dynamic> json) =>
      SubpedidoExcelAdjunto(
        id: (json['id_subpedido_excel_app'] as num).toInt(),
        nombreOriginal: json['nombre_original'] as String? ?? 'Excel',
        usuario: json['usuario_creacion_username'] as String?,
        creadoEn: parseDateOrNull(json['creado_en']),
      );
}

/// Un subpedido de una plantilla "Pedido Estándar" (`GET /pedidos/estandar/{id}`)
/// — para "Cargar desde estándar" en un subpedido vacío ya existente.
class EstandarSubpedidoOpcion {
  const EstandarSubpedidoOpcion({
    required this.idPedidoEstandarSubpedido,
    required this.nombreTipo,
    required this.cantidadProductos,
  });

  factory EstandarSubpedidoOpcion.fromJson(Map<String, dynamic> j) {
    final items = (j['items'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return EstandarSubpedidoOpcion(
      idPedidoEstandarSubpedido: (j['id_pedido_estandar_subpedido'] as num)
          .toInt(),
      nombreTipo: j['nombre_tipo'] as String? ?? 'Subpedido',
      cantidadProductos: items
          .where((i) => (i['tipo'] ?? 'PRODUCTO') == 'PRODUCTO')
          .length,
    );
  }

  final int idPedidoEstandarSubpedido;
  final String nombreTipo;
  final int cantidadProductos;
}

/// Fila de `GET /pedidos/items/unidades-venta`.
class UnidadVenta {
  UnidadVenta({
    required this.idUnidad,
    required this.nombre,
    this.simbolo,
    required this.esBase,
    this.permiteDecimales = true,
  });

  factory UnidadVenta.fromJson(Map<String, dynamic> j) => UnidadVenta(
    idUnidad: j['id_unidad'] as int,
    nombre: j['nombre'] as String? ?? '',
    simbolo: j['simbolo'] as String?,
    esBase: (j['es_base'] ?? 0) == 1 || j['es_base'] == true,
    permiteDecimales:
        j['permite_decimales'] == null ||
        j['permite_decimales'] == 1 ||
        j['permite_decimales'] == true,
  );

  /// `unidades.permite_decimales` — false en unidades que no se fraccionan
  /// (Unidad, Caja…): la cantidad tiene que ser entera.
  final bool permiteDecimales;

  final int idUnidad;
  final String nombre;
  final String? simbolo;
  final bool esBase;

  String get etiqueta =>
      (simbolo != null && simbolo!.isNotEmpty) ? '$nombre ($simbolo)' : nombre;
}

/// `GET /pedidos/items/{id}/seguimiento` — en qué anda físicamente un ítem.
/// Cantidades en la unidad BASE del producto ([unidadBase]).
class ItemSeguimiento {
  ItemSeguimiento({
    required this.subpedidoEstado,
    this.unidadBase,
    required this.reservado,
    required this.aPickear,
    required this.pickeado,
    required this.cajones,
    required this.aReacomodo,
    this.control,
    this.carga,
    this.entrega,
  });

  factory ItemSeguimiento.fromJson(Map<String, dynamic> j) => ItemSeguimiento(
    subpedidoEstado: j['subpedido_estado'] as String? ?? '',
    unidadBase: j['unidad_base'] as String?,
    reservado: parseDouble(j['reservado']),
    aPickear: parseDouble(j['a_pickear']),
    pickeado: parseDouble(j['pickeado']),
    cajones: (j['cajones'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(
          (c) => (
            contenedor: c['contenedor'] as String?,
            ubicacion: c['ubicacion'] as String?,
            cantidad: parseDouble(c['cantidad']),
          ),
        )
        .toList(),
    aReacomodo: parseDouble(j['a_reacomodo']),
    control: j['control'] == null
        ? null
        : (
            aprobado: parseDouble(j['control']['aprobado']),
            rechazado: parseDouble(j['control']['rechazado']),
            pendientes: j['control']['pendientes'] as int? ?? 0,
            enCurso: j['control']['en_curso'] == true,
          ),
    carga: j['carga'] == null
        ? null
        : (
            cargado: parseDouble(j['carga']['cargado']),
            completa: j['carga']['completa'] == true,
          ),
    entrega: j['entrega'] == null
        ? null
        : (
            entregado: j['entrega']['entregado'] == true,
            enCamino: j['entrega']['en_camino'] == true,
            fecha: parseDateOrNull(j['entrega']['fecha']),
            vehiculo: j['entrega']['vehiculo'] as String?,
          ),
  );

  final String subpedidoEstado;
  final String? unidadBase;
  final double reservado;
  final double aPickear;
  final double pickeado;

  /// Lo pickeado agrupado por cajón (`contenedor == null` = sin cajón).
  final List<({String? contenedor, String? ubicacion, double cantidad})>
  cajones;

  /// Pendiente de devolver a REACOMODO (tareas de despickeo sin confirmar).
  final double aReacomodo;
  final ({double aprobado, double rechazado, int pendientes, bool enCurso})?
  control;
  final ({double cargado, bool completa})? carga;
  final ({bool entregado, bool enCamino, DateTime? fecha, String? vehiculo})?
  entrega;
}

/// Observación global del cliente sobre un producto TAL COMO LO PIDE el
/// cliente (`cliente_producto_observaciones.producto_cliente`), vista desde
/// un ítem.
class ObsGlobalProducto {
  ObsGlobalProducto({
    required this.idObservacion,
    required this.observacion,
    required this.todasSucursales,
    this.sucursalNombre,
    this.creadoPor,
    this.creadoEn,
  });

  factory ObsGlobalProducto.fromJson(Map<String, dynamic> j) =>
      ObsGlobalProducto(
        idObservacion: j['id_observacion'] as int,
        observacion: j['observacion'] as String? ?? '',
        todasSucursales: j['todas_sucursales'] == true,
        sucursalNombre: j['sucursal_nombre'] as String?,
        creadoPor: j['creado_por'] as String?,
        creadoEn: parseDateOrNull(j['creado_en']),
      );

  final int idObservacion;
  final String observacion;
  final bool todasSucursales;
  final String? sucursalNombre;
  final String? creadoPor;
  final DateTime? creadoEn;
}

/// `GET /pedidos/items/{id}/observaciones-globales`.
class ObsGlobalesItem {
  ObsGlobalesItem({
    required this.items,
    required this.tieneSucursal,
    this.sucursalPedido,
    this.productoCliente,
  });

  factory ObsGlobalesItem.fromJson(Map<String, dynamic> j) => ObsGlobalesItem(
    items: (j['items'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(ObsGlobalProducto.fromJson)
        .toList(),
    tieneSucursal: j['tiene_sucursal'] == true,
    sucursalPedido: j['sucursal_pedido'] as String?,
    productoCliente: j['producto_cliente'] as String?,
  );

  /// Lo que pide el cliente en este ítem — la observación se guarda contra
  /// ESTE texto, no contra nuestro producto (lo que entregamos puede cambiar).
  final String? productoCliente;

  final List<ObsGlobalProducto> items;

  /// El pedido tiene sucursal — si no, la obs solo puede ser "todas".
  final bool tieneSucursal;
  final String? sucursalPedido;
}

/// Paso de un proceso (picking/control) con quién y cuándo — ver
/// `GET /pedidos/subpedidos/{id}/informacion`.
class SubpedidoInfoPaso {
  SubpedidoInfoPaso({
    this.zona,
    this.usuario,
    required this.estado,
    this.modo,
    this.desde,
    this.hasta,
  });

  factory SubpedidoInfoPaso.fromJson(Map<String, dynamic> j) =>
      SubpedidoInfoPaso(
        zona: j['zona'] as String?,
        usuario: j['usuario'] as String?,
        estado: j['estado'] as String? ?? '',
        modo: j['modo'] as String?,
        desde: parseDateOrNull(j['desde']),
        hasta: parseDateOrNull(j['hasta']),
      );

  final String? zona;
  final String? usuario;

  /// Picking: ASIGNADO | PICKEANDO | PAUSADO | TERMINADO.
  /// Control: ASIGNADO | EN_PROCESO | COMPLETADO.
  final String estado;

  /// Modo de control (LISTA | CAJON | PRODUCTO), solo control.
  final String? modo;
  final DateTime? desde;
  final DateTime? hasta;
}

/// `GET /pedidos/subpedidos/{id}/informacion`.
class SubpedidoInfo {
  SubpedidoInfo({
    required this.estado,
    this.armado,
    required this.picking,
    required this.control,
    this.carga,
    this.entrega,
  });

  factory SubpedidoInfo.fromJson(Map<String, dynamic> j) {
    final a = j['armado'] as Map<String, dynamic>?;
    final c = j['carga'] as Map<String, dynamic>?;
    final e = j['entrega'] as Map<String, dynamic>?;
    return SubpedidoInfo(
      estado: j['estado'] as String? ?? '',
      armado: a == null
          ? null
          : (codigo: a['codigo'] as String?, nombre: a['nombre'] as String?),
      picking: (j['picking'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(SubpedidoInfoPaso.fromJson)
          .toList(),
      control: (j['control'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(SubpedidoInfoPaso.fromJson)
          .toList(),
      carga: c == null
          ? null
          : (
              vehiculo: c['vehiculo'] as String?,
              estado: c['estado'] as String?,
              iniciadaPor: c['iniciada_por'] as String?,
              desde: parseDateOrNull(c['desde']),
              hasta: parseDateOrNull(c['hasta']),
              responsables: (c['responsables'] as List? ?? []).cast<String>(),
            ),
      entrega: e == null
          ? null
          : (
              fecha: parseDateOrNull(e['fecha']),
              usuario: e['usuario'] as String?,
              vehiculo: e['vehiculo'] as String?,
            ),
    );
  }

  final String estado;
  final ({String? codigo, String? nombre})? armado;
  final List<SubpedidoInfoPaso> picking;
  final List<SubpedidoInfoPaso> control;
  final ({
    String? vehiculo,
    String? estado,
    String? iniciadaPor,
    DateTime? desde,
    DateTime? hasta,
    List<String> responsables,
  })?
  carga;
  final ({DateTime? fecha, String? usuario, String? vehiculo})? entrega;

  bool get vacio =>
      armado == null &&
      picking.isEmpty &&
      control.isEmpty &&
      carga == null &&
      entrega == null;
}

/// Nota del historial del pedido (`pedidos_notas_adm`) -- el mismo que se ve
/// en la web en /ventas/pedidos/:id → Acciones → Notas. La app solo carga
/// texto; si la nota trae adjuntos (cargados desde la web) se muestra cuántos.
class PedidoNota {
  PedidoNota({
    required this.id,
    required this.texto,
    this.usuario,
    this.fecha,
    this.cantidadAdjuntos = 0,
  });

  factory PedidoNota.fromJson(Map<String, dynamic> j) => PedidoNota(
    id: j['id_pedido_nota_adm'] as int,
    texto: (j['texto'] as String?) ?? '',
    usuario: j['usuario_creacion_username'] as String?,
    fecha: parseDateOrNull(j['creado_en']),
    cantidadAdjuntos: (j['archivos'] as List<dynamic>?)?.length ?? 0,
  );

  final int id;
  final String texto;
  final String? usuario;
  final DateTime? fecha;
  final int cantidadAdjuntos;
}

/// Nota de `pedidos_subpedidos_notas`.
class SubpedidoNota {
  SubpedidoNota({
    required this.id,
    required this.nota,
    this.usuario,
    this.fecha,
  });

  factory SubpedidoNota.fromJson(Map<String, dynamic> j) => SubpedidoNota(
    id: j['id'] as int,
    nota: (j['nota'] as String?)?.trim().isNotEmpty == true
        ? j['nota'] as String
        : (j['titulo'] as String? ?? ''),
    usuario: j['usuario'] as String?,
    fecha: parseDateOrNull(j['fecha']),
  );

  final int id;
  final String nota;
  final String? usuario;
  final DateTime? fecha;
}

/// `GET /pedidos/subpedidos/{id}/observaciones`.
class SubpedidoObservaciones {
  SubpedidoObservaciones({
    this.observacionSubpedido,
    required this.notas,
    required this.total,
  });

  factory SubpedidoObservaciones.fromJson(Map<String, dynamic> j) =>
      SubpedidoObservaciones(
        observacionSubpedido: j['observacion_subpedido'] as String?,
        notas: (j['notas'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(SubpedidoNota.fromJson)
            .toList(),
        total: j['total'] as int? ?? 0,
      );

  /// La observación que se cargó al crear el subpedido.
  final String? observacionSubpedido;
  final List<SubpedidoNota> notas;
  final int total;
}

/// `GET /pedidos/subpedidos/{id}/items/{item}/faltante` — cuánto hay
/// disponible para el ítem y cuánto falta (en la unidad del ítem).
class FaltanteItem {
  FaltanteItem({
    required this.hayFaltante,
    this.cantidad = 0,
    this.disponible = 0,
    this.faltante = 0,
    this.unidad,
  });

  factory FaltanteItem.fromJson(Map<String, dynamic> j) => FaltanteItem(
    hayFaltante: j['hay_faltante'] == true,
    cantidad: parseDouble(j['cantidad']),
    disponible: parseDouble(j['disponible']),
    faltante: parseDouble(j['faltante']),
    unidad: j['unidad'] as String?,
  );

  final bool hayFaltante;
  final double cantidad;
  final double disponible;
  final double faltante;
  final String? unidad;
}
