// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class L10nEs extends L10n {
  L10nEs([String locale = 'es']) : super(locale);

  @override
  String get navMarket => 'Mercado';

  @override
  String get navRfqs => 'Solicitudes';

  @override
  String get navMessages => 'Mensajes';

  @override
  String get navOrders => 'Pedidos';

  @override
  String get navAccount => 'Cuenta';

  @override
  String get searchHint => 'Buscar productos, proveedores o código HS';

  @override
  String get searchHintShort => 'Buscar productos';

  @override
  String get searchClear => 'Borrar búsqueda';

  @override
  String get destPortLabel => 'Puesto en';

  @override
  String get destPortTitle => 'Puerto de destino';

  @override
  String fxLine(String rate) {
    return 'BCV $rate Bs/USD';
  }

  @override
  String fxUpdated(String date) {
    return 'Tasa oficial BCV, $date';
  }

  @override
  String get categoriesTitle => 'Categorías';

  @override
  String get categoriesAll => 'Todas';

  @override
  String get recentRfqsTitle => 'Solicitudes recientes';

  @override
  String get seeAll => 'Ver todo';

  @override
  String get productsTitle => 'Productos';

  @override
  String productsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count productos', one: '1 producto');
    return '$_temp0';
  }

  @override
  String get sortLabel => 'Ordenar';

  @override
  String get sortRelevance => 'Relevancia';

  @override
  String get sortLanded => 'Menor costo puesto';

  @override
  String get sortPrice => 'Menor precio FOB';

  @override
  String get sortNewest => 'Más recientes';

  @override
  String noResultsTitle(String query) {
    return 'Sin resultados para «$query»';
  }

  @override
  String get noResultsBody =>
      'Pruebe con otro término, o publique una solicitud y deje que los proveedores le coticen.';

  @override
  String get postRfqCta => 'Publicar solicitud';

  @override
  String get filterVerified => 'Solo proveedores verificados';

  @override
  String landedTag(String port) {
    return 'puesto en $port';
  }

  @override
  String fobAt(String port) {
    return 'FOB $port';
  }

  @override
  String perUnit(String unit) {
    return 'por $unit';
  }

  @override
  String moqLine(String qty) {
    return 'Mín. $qty';
  }

  @override
  String days(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count días', one: '1 día');
    return '$_temp0';
  }

  @override
  String daysShort(int count) {
    return '$count d';
  }

  @override
  String get estimated => 'estimado';

  @override
  String unitOne(String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'pcs': 'ud',
      'box': 'caja',
      'm2': 'm²',
      'm': 'm',
      'kg': 'kg',
      'ton': 't',
      'set': 'juego',
      'other': '$unit',
    });
    return '$_temp0';
  }

  @override
  String unitMany(String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'pcs': 'ud',
      'box': 'cajas',
      'm2': 'm²',
      'm': 'm',
      'kg': 'kg',
      'ton': 't',
      'set': 'juegos',
      'other': '$unit',
    });
    return '$_temp0';
  }

  @override
  String get tiersTitle => 'Precio FOB por volumen';

  @override
  String get tierColQty => 'Cantidad';

  @override
  String tierColPrice(String unit) {
    return 'USD por $unit';
  }

  @override
  String tierFrom(String qty) {
    return 'desde $qty';
  }

  @override
  String get tierCurrent => 'su cantidad';

  @override
  String get calcTitle => 'Costo puesto en Venezuela';

  @override
  String get calcQty => 'Cantidad';

  @override
  String get calcPort => 'Puerto de destino';

  @override
  String calcBelowMoq(String qty) {
    return 'El mínimo es $qty.';
  }

  @override
  String get bdGoods => 'Mercancía FOB';

  @override
  String bdGoodsDetail(String qty, String price) {
    return '$qty × $price';
  }

  @override
  String get bdFreight => 'Flete marítimo';

  @override
  String bdFreightLcl(String cbm) {
    return '$cbm en carga consolidada (LCL)';
  }

  @override
  String bdFreightFcl(int count) {
    return '$count × 40HC completo';
  }

  @override
  String get bdInsurance => 'Seguro';

  @override
  String get bdCif => 'Valor CIF';

  @override
  String get bdDuty => 'Arancel';

  @override
  String bdDutyDetail(String pct, String chapter) {
    return '$pct · capítulo $chapter';
  }

  @override
  String get bdCustomsFee => 'Tasa por Determinación del Régimen Aduanero';

  @override
  String get bdIva => 'IVA';

  @override
  String bdTotal(String port) {
    return 'Total puesto en $port';
  }

  @override
  String bdPerUnit(String unit) {
    return 'Por $unit';
  }

  @override
  String bdInBs(String rate) {
    return 'En bolívares, tasa BCV $rate';
  }

  @override
  String bdCartons(String cartons, String cbm) {
    return '$cartons cajas · $cbm';
  }

  @override
  String get bdNote => 'Estimado, no vinculante. No incluye agente de aduanas, flete interno ni almacenaje.';

  @override
  String get packagingTitle => 'Empaque y logística';

  @override
  String get unitsPerCarton => 'Unidades por caja';

  @override
  String get cartonCbm => 'Volumen por caja';

  @override
  String get cartonKg => 'Peso por caja';

  @override
  String get cartonsPer40hc => 'Cajas por 40HC';

  @override
  String get hsCode => 'Código HS';

  @override
  String get fobPortLabel => 'Puerto de embarque';

  @override
  String get leadTime => 'Producción';

  @override
  String get sample => 'Muestra';

  @override
  String get sampleYes => 'Disponible';

  @override
  String get sampleNo => 'No disponible';

  @override
  String get specsTitle => 'Especificaciones';

  @override
  String get descriptionTitle => 'Descripción';

  @override
  String get contactSupplier => 'Contactar al proveedor';

  @override
  String get shareWhatsapp => 'Compartir por WhatsApp';

  @override
  String shareProductText(String title, String fob, String landed, String port, String url) {
    return '$title\nFOB $fob · ≈ $landed puesto en $port\n$url';
  }

  @override
  String imageCount(int index, int count) {
    return '$index de $count';
  }

  @override
  String get verified => 'Verificado';

  @override
  String get verificationPending => 'En verificación';

  @override
  String get unverified => 'Sin verificar';

  @override
  String respondsIn(String time) {
    return 'Responde en $time';
  }

  @override
  String exportsSince(String year) {
    return 'Exporta desde $year';
  }

  @override
  String employees(String range) {
    return '$range empleados';
  }

  @override
  String ratingLine(String avg, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pedidos entregados',
      one: '1 pedido entregado',
    );
    return '$avg de 5 · $_temp0';
  }

  @override
  String get noRatings => 'Sin evaluaciones aún';

  @override
  String get supplierTitle => 'Proveedor';

  @override
  String get conversationsEmptyTitle => 'Aún no tiene conversaciones';

  @override
  String get conversationsEmptyBody => 'Abra un producto y pulse «Contactar al proveedor».';

  @override
  String get pendingTitle => 'Pendiente de su respuesta';

  @override
  String get pendingEmpty => 'Nada pendiente. Las cotizaciones y pedidos que requieran su acción aparecen aquí.';

  @override
  String composerHint(String mine, String theirs) {
    return 'Escriba en $mine; el proveedor lo lee en $theirs';
  }

  @override
  String get composerHintShort => 'Mensaje';

  @override
  String get send => 'Enviar';

  @override
  String get sendShortcut => 'Enter para enviar · Shift+Enter nueva línea';

  @override
  String get attach => 'Adjuntar';

  @override
  String showOriginal(String lang) {
    return 'Ver original ($lang)';
  }

  @override
  String get showTranslation => 'Ver traducción';

  @override
  String translatedFrom(String lang) {
    return 'Traducido del $lang';
  }

  @override
  String translationUnavailable(String lang) {
    return 'Sin traducción · original en $lang';
  }

  @override
  String get translationRetry => 'Traducir';

  @override
  String showAsReceived(String lang) {
    return 'Ver como lo recibe ($lang)';
  }

  @override
  String langName(String lang) {
    String _temp0 = intl.Intl.selectLogic(lang, {'es': 'español', 'tr': 'turco', 'en': 'inglés', 'other': '$lang'});
    return '$_temp0';
  }

  @override
  String get copyText => 'Copiar texto';

  @override
  String get copied => 'Copiado';

  @override
  String get deliveryQueued => 'En cola · se envía al reconectar';

  @override
  String get deliverySending => 'Enviando…';

  @override
  String get deliveryFailed => 'No enviado';

  @override
  String sysQuoteAccepted(String number) {
    return 'Cotización $number aceptada · pedido creado';
  }

  @override
  String sysQuoteDeclined(String number) {
    return 'Cotización $number rechazada';
  }

  @override
  String sysOrderStatus(String status) {
    return 'Pedido: $status';
  }

  @override
  String get contextTitle => 'Contexto';

  @override
  String get contextProduct => 'Producto consultado';

  @override
  String get contextQuotes => 'Cotizaciones';

  @override
  String get contextOrder => 'Pedido en curso';

  @override
  String get openContext => 'Mostrar contexto';

  @override
  String get closePane => 'Cerrar panel';

  @override
  String get previewQuote => 'Cotización';

  @override
  String get previewProduct => 'Producto';

  @override
  String get previewSystem => 'Actualización del pedido';

  @override
  String get previewImage => 'Imagen';

  @override
  String get previewFile => 'Archivo';

  @override
  String get today => 'Hoy';

  @override
  String get yesterday => 'Ayer';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count sin leer', one: '1 sin leer');
    return '$_temp0';
  }

  @override
  String quoteTitle(String number) {
    return 'Cotización $number';
  }

  @override
  String quoteStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Pendiente',
      'accepted': 'Aceptada',
      'declined': 'Rechazada',
      'withdrawn': 'Retirada',
      'expired': 'Vencida',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get colDescription => 'Descripción';

  @override
  String get colQty => 'Cant.';

  @override
  String get colUnitPrice => 'Precio';

  @override
  String get colAmount => 'Importe';

  @override
  String quoteTotal(String incoterm, String port) {
    return 'Total $incoterm $port';
  }

  @override
  String get quoteLead => 'Producción';

  @override
  String get quoteValid => 'Válida hasta';

  @override
  String get quotePayment => 'Pago';

  @override
  String get quoteVolume => 'Volumen';

  @override
  String get quoteNotes => 'Notas';

  @override
  String get quoteAccept => 'Aceptar cotización';

  @override
  String get quoteDecline => 'Rechazar';

  @override
  String quoteAcceptTitle(String number) {
    return '¿Aceptar la cotización $number?';
  }

  @override
  String quoteAcceptBody(String total, String supplier) {
    return 'Se crea un pedido por $total con $supplier. El pago se hace fuera de la plataforma y aquí se registra.';
  }

  @override
  String quoteDeclineTitle(String number) {
    return '¿Rechazar la cotización $number?';
  }

  @override
  String get quoteDeclineBody => 'El proveedor verá el rechazo y podrá enviar otra cotización.';

  @override
  String get quoteAccepted => 'Pedido creado';

  @override
  String get viewOrder => 'Ver pedido';

  @override
  String get confirm => 'Confirmar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get ordersEmptyTitle => 'Sin pedidos todavía';

  @override
  String get ordersEmptyBody => 'Cuando acepte una cotización, el pedido y su seguimiento aparecen aquí.';

  @override
  String orderStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Confirmado',
      'proforma_sent': 'Proforma enviada',
      'payment_reported': 'Pago reportado',
      'payment_confirmed': 'Pago confirmado',
      'in_production': 'En producción',
      'ready_to_ship': 'Listo para embarque',
      'shipped': 'Embarcado',
      'in_customs': 'En aduana',
      'delivered': 'Entregado',
      'cancelled': 'Cancelado',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String orderStatusShort(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Confirmado',
      'proforma_sent': 'Proforma',
      'payment_reported': 'Pago rep.',
      'payment_confirmed': 'Pago conf.',
      'in_production': 'Producción',
      'ready_to_ship': 'Listo',
      'shipped': 'Embarcado',
      'in_customs': 'Aduana',
      'delivered': 'Entregado',
      'cancelled': 'Cancelado',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String orderNext(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'El proveedor prepara la proforma.',
      'proforma_sent': 'Revise la proforma y reporte el pago del anticipo.',
      'payment_reported': 'El proveedor está verificando su pago.',
      'payment_confirmed': 'Pago confirmado. Comienza la producción.',
      'in_production': 'En producción. El proveedor avisa cuando esté listo para embarque.',
      'ready_to_ship': 'Listo. Se carga en la próxima salida.',
      'shipped': 'En tránsito. Confirme la recepción cuando retire la mercancía.',
      'in_customs': 'En nacionalización. Confirme la recepción al retirar.',
      'delivered': 'Entregado.',
      'cancelled': 'Pedido cancelado.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String orderPaid(String paid, String total) {
    return 'Pagado $paid de $total';
  }

  @override
  String get orderItems => 'Productos';

  @override
  String get orderPayments => 'Pagos';

  @override
  String get orderShipping => 'Embarque';

  @override
  String get orderHistory => 'Historial';

  @override
  String get vessel => 'Buque';

  @override
  String get blNumber => 'BL';

  @override
  String get route => 'Ruta';

  @override
  String get reportPayment => 'Reportar pago';

  @override
  String paymentMethod(String method) {
    String _temp0 = intl.Intl.selectLogic(method, {
      'zelle': 'Zelle',
      'usdt': 'USDT',
      'wire': 'Transferencia',
      'cash_usd': 'Efectivo USD',
      'other': 'Otro',
    });
    return '$_temp0';
  }

  @override
  String get paymentMethodLabel => 'Método';

  @override
  String get paymentAmount => 'Monto en USD';

  @override
  String get paymentReference => 'Referencia o número de operación';

  @override
  String get paymentReported => 'Pago reportado. El proveedor lo confirmará.';

  @override
  String paymentConfirmedOn(String date) {
    return 'confirmado $date';
  }

  @override
  String get paymentAwaiting => 'por confirmar';

  @override
  String get confirmDelivery => 'Confirmar recepción';

  @override
  String get openConversation => 'Abrir conversación';

  @override
  String get selectOrder => 'Seleccione un pedido';

  @override
  String get closedLabel => 'cerrado';

  @override
  String transitDays(int count) {
    return '$count días de tránsito';
  }

  @override
  String get share => 'Compartir';

  @override
  String get rfqsTitle => 'Solicitudes de cotización';

  @override
  String get rfqsLead => 'Los proveedores no pueden escribirle primero: solo responden a solicitudes abiertas.';

  @override
  String get rfqNew => 'Nueva solicitud';

  @override
  String rfqQuotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cotizaciones',
      one: '1 cotización',
      zero: 'sin cotizaciones',
    );
    return '$_temp0';
  }

  @override
  String rfqTarget(String price) {
    return 'objetivo $price';
  }

  @override
  String rfqNeededBy(String date) {
    return 'para el $date';
  }

  @override
  String get rfqVerifiedBuyer => 'Comprador verificado';

  @override
  String get rfqMine => 'Suya';

  @override
  String rfqExpires(String date) {
    return 'vence el $date';
  }

  @override
  String get rfqFilterAll => 'Todas';

  @override
  String get rfqFilterMine => 'Mis solicitudes';

  @override
  String get rfqFormTitle => 'Qué necesita';

  @override
  String get rfqFormTitleHint => 'Ej.: Spaghetti 400 g, marca propia';

  @override
  String get rfqFormDetails => 'Detalles: medidas, calidad, empaque';

  @override
  String get rfqFormQty => 'Cantidad';

  @override
  String get rfqFormUnit => 'Unidad';

  @override
  String get rfqFormPort => 'Puerto de destino';

  @override
  String get rfqFormTarget => 'Precio objetivo USD (opcional)';

  @override
  String get rfqPublish => 'Publicar solicitud';

  @override
  String get rfqPublished => 'Solicitud publicada. Los proveedores verificados ya pueden cotizar.';

  @override
  String get rfqFormInvalid => 'Complete el título (mín. 4 caracteres) y una cantidad mayor que cero.';

  @override
  String get selectRfq => 'Seleccione una solicitud';

  @override
  String get rfqDetails => 'Detalles';

  @override
  String rfqOriginal(String lang) {
    return 'Publicada en $lang';
  }

  @override
  String minutesAgo(int count) {
    return 'hace $count min';
  }

  @override
  String hoursAgo(int count) {
    return 'hace $count h';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'hace $count días', one: 'ayer');
    return '$_temp0';
  }

  @override
  String get justNow => 'ahora';

  @override
  String durationMinutes(int count) {
    return '~$count min';
  }

  @override
  String durationHours(String count) {
    return '~$count h';
  }

  @override
  String get accountTitle => 'Cuenta';

  @override
  String get companyTitle => 'Empresa';

  @override
  String get profileTitle => 'Usuario';

  @override
  String roleName(String role) {
    String _temp0 = intl.Intl.selectLogic(role, {
      'buyer': 'Comprador',
      'supplier': 'Proveedor',
      'admin': 'Administrador',
      'other': '$role',
    });
    return '$_temp0';
  }

  @override
  String get preferencesTitle => 'Preferencias';

  @override
  String get language => 'Idioma';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get defaultPort => 'Puerto de destino predeterminado';

  @override
  String get dataSaver => 'Ahorro de datos';

  @override
  String get dataSaverBody => 'Imágenes pequeñas; las fotos se cargan al tocarlas.';

  @override
  String get demoTitle => 'Datos de demostración';

  @override
  String get demoBody =>
      'Esta versión funciona con datos de ejemplo. La conexión con el servidor se activa en la próxima entrega.';

  @override
  String get developerTitle => 'Desarrollo';

  @override
  String get simulateOffline => 'Simular sin conexión';

  @override
  String get componentGallery => 'Galería de componentes';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String ordersSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pedidos activos',
      one: '1 pedido activo',
    );
    return '$_temp0';
  }

  @override
  String get loading => 'Cargando…';

  @override
  String get errorTitle => 'No se pudo cargar';

  @override
  String get errorBody => 'Revise su conexión e intente de nuevo.';

  @override
  String get errorOffline => 'Sin conexión. Intente de nuevo al reconectar.';

  @override
  String get retry => 'Reintentar';

  @override
  String get offlineBanner => 'Sin conexión · mostrando datos guardados';

  @override
  String offlineQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mensajes en cola',
      one: '1 mensaje en cola',
    );
    return '$_temp0';
  }

  @override
  String get back => 'Volver';

  @override
  String get close => 'Cerrar';

  @override
  String get notFound => 'No encontramos esta página.';

  @override
  String get goHome => 'Ir al mercado';

  @override
  String get galleryTitle => 'Galería de componentes';

  @override
  String get galleryButtons => 'Botones';

  @override
  String get galleryInputs => 'Campos y filtros';

  @override
  String get galleryStates => 'Estados';

  @override
  String get galleryPrice => 'Precio y costo puesto';

  @override
  String get galleryLogistics => 'Logística';

  @override
  String get galleryCards => 'Tarjetas';

  @override
  String get galleryChat => 'Conversación';

  @override
  String get galleryOrder => 'Seguimiento de pedido';

  @override
  String get sampleLabel => 'Etiqueta';

  @override
  String get sampleDisabled => 'Desactivado';

  @override
  String get sampleOutline => 'Secundario';

  @override
  String get sampleGhost => 'Terciario';

  @override
  String get sampleDanger => 'Rechazar';

  @override
  String get menuView => 'Ver';

  @override
  String get menuGo => 'Ir';

  @override
  String get menuSearch => 'Buscar';

  @override
  String get menuToggleTheme => 'Cambiar tema';

  @override
  String rfqQuotesLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'cotizaciones', one: 'cotización');
    return '$_temp0';
  }

  @override
  String get menuWindow => 'Ventana';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String get factTarget => 'Precio objetivo';

  @override
  String get factNeededBy => 'Fecha requerida';

  @override
  String get factExpires => 'Vence';

  @override
  String get emailLabel => 'Correo';

  @override
  String get phoneLabel => 'Teléfono';

  @override
  String get locationLabel => 'Ubicación';

  @override
  String get bdFreightMissing => 'sin tarifa de flete; total sin flete';

  @override
  String lastUpdated(String when) {
    return 'Actualizado $when';
  }

  @override
  String loadMore(int count) {
    return 'Cargar $count más';
  }

  @override
  String photoCredit(String author, String license) {
    return 'Foto: $author · $license';
  }

  @override
  String landedRange(String low, String high) {
    return 'entre $low y $high';
  }

  @override
  String dutyBasisHs(String prefix) {
    return 'Arancel según partida $prefix';
  }

  @override
  String dutyBasisChapter(String chapter) {
    return 'Arancel según capítulo $chapter';
  }

  @override
  String get dutyBasisDefault => 'Arancel general estimado (sin dato para este código)';

  @override
  String dutyRange(String low, String high) {
    return 'rango $low–$high';
  }

  @override
  String confidenceLevel(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'high': 'confianza alta',
      'medium': 'confianza media',
      'low': 'confianza baja',
      'other': 'sin dato',
    });
    return '$_temp0';
  }

  @override
  String freightProxyNote(String asOf) {
    return 'Flete de referencia ($asOf): no hay tarifas publicadas desde Turquía; el monto real puede variar.';
  }

  @override
  String get freightMissingNote => 'Sin tarifa de flete para esta ruta: el total no incluye flete.';

  @override
  String get retrySend => 'Reintentar';

  @override
  String get moreFromSupplier => 'Más de este proveedor';

  @override
  String get customerSince => 'Comprador';

  @override
  String get acctEditProfile => 'Editar perfil';

  @override
  String get acctFullName => 'Nombre completo';

  @override
  String get acctPhone => 'Teléfono';

  @override
  String get acctWhatsapp => 'WhatsApp';

  @override
  String get acctPhoneHint => '+58 414 123 4567';

  @override
  String get acctPhoneHelp => 'Formato internacional con código de país, p. ej. +58 414 123 4567.';

  @override
  String acctPhoneProblem(String problem) {
    String _temp0 = intl.Intl.selectLogic(problem, {
      'notInternational': 'Empiece con + y el código de país',
      'badCharacters': 'Use solo dígitos, espacios y +',
      'tooShort': 'Número demasiado corto',
      'tooLong': 'Número demasiado largo (máx. 15 dígitos)',
      'other': 'Número no válido',
    });
    return '$_temp0';
  }

  @override
  String get acctNameRequired => 'Escriba su nombre';

  @override
  String get acctSave => 'Guardar';

  @override
  String get acctSaved => 'Cambios guardados';

  @override
  String get acctSyncFailed => 'No se pudo guardar en su cuenta; el cambio quedó solo en este dispositivo.';

  @override
  String get acctSecurity => 'Seguridad';

  @override
  String get acctChangePassword => 'Cambiar contraseña';

  @override
  String get acctNewPassword => 'Nueva contraseña';

  @override
  String get acctRepeatPassword => 'Repita la contraseña';

  @override
  String get acctPasswordShort => 'Mínimo 8 caracteres';

  @override
  String get acctPasswordMismatch => 'Las contraseñas no coinciden';

  @override
  String get acctPasswordChanged => 'Contraseña actualizada';

  @override
  String get acctShortcuts => 'Mis listas';

  @override
  String get acctStorage => 'Almacenamiento';

  @override
  String get acctImageCache => 'Caché de imágenes';

  @override
  String acctImageCacheBody(String size, String limit) {
    return '$size de $limit como máximo; se borra lo menos usado.';
  }

  @override
  String get acctClearCache => 'Vaciar caché';

  @override
  String acctCacheCleared(String size) {
    return 'Se liberaron $size';
  }

  @override
  String get acctAbout => 'Acerca de';

  @override
  String acctVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get acctDataSaverSynced => 'Se guarda también en su cuenta.';

  @override
  String get acctWhatsappLabel => 'WhatsApp';

  @override
  String get acctSignOutPendingTitle => '¿Cerrar sesión?';

  @override
  String acctSignOutPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hay $count mensajes sin enviar en este dispositivo. Si cierra sesión, se perderán.',
      one: 'Hay 1 mensaje sin enviar en este dispositivo. Si cierra sesión, se perderá.',
    );
    return '$_temp0';
  }

  @override
  String get authSignInTitle => 'Entrar';

  @override
  String get authSignInLead => 'Para escribir a proveedores, pedir cotizaciones y seguir sus pedidos.';

  @override
  String get authEmail => 'Correo';

  @override
  String get authPassword => 'Contraseña';

  @override
  String get authPasswordHint => 'Mínimo 8 caracteres';

  @override
  String get authSignIn => 'Entrar';

  @override
  String get authNoAccount => '¿No tiene cuenta?';

  @override
  String get authCreateAccount => 'Crear cuenta';

  @override
  String get authHaveAccount => '¿Ya tiene cuenta?';

  @override
  String get authSignUpTitle => 'Crear cuenta';

  @override
  String get authSignUpLead => 'Una cuenta por empresa. Después le pedimos los datos de la empresa.';

  @override
  String get authAccountType => 'Tipo de cuenta';

  @override
  String get authBuyerOption => 'Comprador — Venezuela';

  @override
  String get authBuyerHint => 'Importo productos de Turquía';

  @override
  String get authSupplierOption => 'Proveedor — Türkiye';

  @override
  String get authSupplierHint => 'Exporto a Venezuela';

  @override
  String get authOnboardingTitle => 'Complete su registro';

  @override
  String get authOnboardingLead => 'Estos datos aparecen en sus cotizaciones, pedidos y mensajes.';

  @override
  String get authFullName => 'Nombre y apellido';

  @override
  String get authCompanyName => 'Nombre de la empresa';

  @override
  String get authState => 'Estado';

  @override
  String get authProvince => 'Provincia (il)';

  @override
  String get authCity => 'Ciudad';

  @override
  String get authPhone => 'Teléfono / WhatsApp';

  @override
  String get authFinish => 'Guardar y continuar';

  @override
  String get authRequiredTitle => 'Inicie sesión para continuar';

  @override
  String get authBrowse => 'Seguir viendo el mercado';

  @override
  String get authInvalidForm => 'Revise el correo y la contraseña (mínimo 6 caracteres).';

  @override
  String get authOnboardingInvalid => 'Complete nombre y empresa (mínimo 2 caracteres).';

  @override
  String get authDemoAccounts => 'Cuentas de prueba';

  @override
  String authSignedInAs(String email) {
    return 'Sesión iniciada como $email';
  }

  @override
  String get authMarketToday => 'Hoy en el mercado';

  @override
  String get authSignUpInvalidForm => 'Revise el correo y la contraseña (mínimo 8 caracteres).';

  @override
  String get netRestored => 'Conexión restablecida';

  @override
  String netSending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enviando $count mensajes…',
      one: 'Enviando 1 mensaje…',
    );
    return '$_temp0';
  }

  @override
  String netSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se enviaron $count mensajes',
      one: 'Se envió 1 mensaje',
    );
    return '$_temp0';
  }

  @override
  String get errOffline => 'Sin conexión. Se reintentará al reconectar.';

  @override
  String get errTimeout => 'El servidor tardó demasiado en responder.';

  @override
  String get errRateLimited => 'Demasiadas solicitudes seguidas. Espere un momento.';

  @override
  String get errNotAuthenticated => 'Inicie sesión para continuar.';

  @override
  String get errNotOnboarded => 'Complete su registro para continuar.';

  @override
  String get errForbidden => 'Su cuenta no tiene permiso para esta acción.';

  @override
  String get errInvalidCredentials => 'Correo o contraseña incorrectos.';

  @override
  String get errEmailTaken => 'Ya existe una cuenta con ese correo.';

  @override
  String get errWeakPassword => 'La contraseña debe tener al menos 6 caracteres.';

  @override
  String get errInvalidEmail => 'Revise el correo.';

  @override
  String get errAlreadyOnboarded => 'Esta cuenta ya está registrada con otro tipo.';

  @override
  String get errInvalidTransition => 'Este paso ya no está disponible; el estado cambió.';

  @override
  String get errQuoteExpired => 'La cotización venció.';

  @override
  String get errRfqClosed => 'La solicitud ya no está abierta.';

  @override
  String get errOrderNotPayable => 'El pedido no admite pagos en este estado.';

  @override
  String get errNoPrice => 'El producto no tiene precios cargados.';

  @override
  String get errInvalidInput => 'Revise los datos ingresados.';

  @override
  String get errNotFound => 'No encontramos lo que buscaba.';

  @override
  String get errTranslationUnavailable => 'Traducción no disponible.';

  @override
  String get errUnknown => 'Algo salió mal. Intente de nuevo.';

  @override
  String get errFileTooLarge => 'El archivo supera 25 MB. Reduzca el tamaño o envíe un PDF más liviano.';

  @override
  String get errUnsupportedFile => 'Formato no admitido. Use PDF, JPG, PNG o WebP.';

  @override
  String get errUploadFailed => 'No se pudo subir el archivo. Reintente.';

  @override
  String get errOrderNotDelivered => 'Solo puede calificar un pedido entregado.';

  @override
  String get errAlreadyReviewed => 'Este pedido ya tiene su calificación.';

  @override
  String get errAlreadyRequested => 'Su solicitud de verificación ya está en curso o la empresa ya está verificada.';

  @override
  String get errMissingCompanyDetails =>
      'Complete la razón social y el número fiscal (en el panel web) antes de solicitar la verificación.';

  @override
  String get errSamePassword => 'La nueva contraseña debe ser distinta de la actual.';

  @override
  String get favTitle => 'Favoritos';

  @override
  String get favAdd => 'Guardar en favoritos';

  @override
  String get favRemove => 'Quitar de favoritos';

  @override
  String favCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count productos guardados',
      one: '1 producto guardado',
    );
    return '$_temp0';
  }

  @override
  String get favEmpty => 'Aún no tiene favoritos';

  @override
  String get favEmptyBody => 'Toque el marcador en un producto para guardarlo aquí y comparar después.';

  @override
  String get favGoMarket => 'Ir al mercado';

  @override
  String get favFailed => 'No se pudo actualizar sus favoritos.';

  @override
  String bdFreightMixed(int count, String cbm) {
    return '$count × 40HC completo + $cbm LCL';
  }

  @override
  String get bdFreightEstimate => 'Flete estimado; el envío lo coordinan comprador y proveedor.';

  @override
  String get notifTitle => 'Notificaciones';

  @override
  String notifBellUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notificaciones, $count sin leer',
      one: 'Notificaciones, 1 sin leer',
    );
    return '$_temp0';
  }

  @override
  String get notifMarkAll => 'Marcar todas como leídas';

  @override
  String get notifEmpty => 'No tiene notificaciones';

  @override
  String get notifEmptyBody =>
      'Aquí verá cotizaciones, cambios de estado de pedidos, pagos y la verificación de su empresa.';

  @override
  String get notifClose => 'Cerrar notificaciones';

  @override
  String get notifSupplierWord => 'un proveedor';

  @override
  String get notifBuyerWord => 'un comprador';

  @override
  String notifQuoteReceivedTitle(String who) {
    return 'Nueva cotización de $who';
  }

  @override
  String notifRfqQuoteTitle(String who) {
    return '$who cotizó su solicitud';
  }

  @override
  String notifQuoteAcceptedTitle(String who) {
    return '$who aceptó su cotización';
  }

  @override
  String notifQuoteDeclinedTitle(String who) {
    return '$who rechazó su cotización';
  }

  @override
  String notifOrderStatusTitle(String number, String status) {
    return 'Pedido $number: $status';
  }

  @override
  String notifOrderStatusNoNumber(String status) {
    return 'Su pedido: $status';
  }

  @override
  String notifOrderUpdated(String number) {
    return 'Pedido $number actualizado';
  }

  @override
  String get notifOrderUpdatedPlain => 'Su pedido se actualizó';

  @override
  String notifPaymentReported(String amount) {
    return 'Pago reportado: $amount';
  }

  @override
  String get notifPaymentReportedPlain => 'Pago reportado';

  @override
  String notifPaymentConfirmed(String amount) {
    return 'Pago confirmado: $amount';
  }

  @override
  String get notifPaymentConfirmedPlain => 'Pago confirmado';

  @override
  String get notifVerificationVerified => 'Su empresa fue verificada';

  @override
  String get notifVerificationRejected => 'Verificación rechazada';

  @override
  String get notifVerificationPending => 'Verificación en revisión';

  @override
  String get notifVerificationOther => 'Estado de verificación actualizado';

  @override
  String get notifUnknownTitle => 'Nueva notificación';

  @override
  String notifTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String notifRfqRef(String title) {
    return 'Solicitud: $title';
  }

  @override
  String notifOrderRef(String number) {
    return 'Pedido $number';
  }

  @override
  String notifNote(String note) {
    return 'Nota: $note';
  }

  @override
  String get notifOpenFailed => 'No se pudo marcar como leída. Intente de nuevo.';

  @override
  String get orderFlowNeedsYou => 'Requieren su acción';

  @override
  String get orderFlowOthers => 'Otros pedidos';

  @override
  String orderFlowNextSupplier(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Envíe la proforma para que el comprador pague el anticipo.',
      'proforma_sent': 'Esperando el pago del comprador.',
      'payment_reported': 'El comprador reportó un pago: verifíquelo y confírmelo.',
      'payment_confirmed': 'Pago confirmado. Inicie la producción.',
      'in_production': 'En producción. Avise cuando esté listo para embarque.',
      'ready_to_ship': 'Registre el embarque: buque, BL y documento.',
      'shipped': 'En tránsito. Marque cuando llegue a aduana.',
      'in_customs': 'En nacionalización. El comprador confirma la recepción.',
      'delivered': 'Entregado.',
      'cancelled': 'Pedido cancelado.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get orderFlowSendProforma => 'Enviar proforma';

  @override
  String get orderFlowConfirmPayment => 'Confirmar pago';

  @override
  String get orderFlowStartProduction => 'Iniciar producción';

  @override
  String get orderFlowReadyToShip => 'Listo para embarque';

  @override
  String get orderFlowMarkShipped => 'Registrar embarque';

  @override
  String get orderFlowMarkCustoms => 'Llegó a aduana';

  @override
  String get orderFlowReportMore => 'Reportar otro pago';

  @override
  String get orderFlowReview => 'Calificar al proveedor';

  @override
  String get orderFlowCancel => 'Cancelar pedido';

  @override
  String orderFlowCancelTitle(String number) {
    return '¿Cancelar el pedido $number?';
  }

  @override
  String get orderFlowCancelBody => 'Solo es posible antes del embarque. La otra parte verá el motivo.';

  @override
  String get orderFlowCancelReason => 'Motivo (obligatorio)';

  @override
  String get orderFlowCancelReasonRequired => 'Escriba el motivo de la cancelación.';

  @override
  String orderFlowCancelledNote(String note) {
    return 'Motivo: $note';
  }

  @override
  String orderFlowAdvanceBody(String status) {
    return 'El pedido pasa a «$status». La otra parte recibe un aviso.';
  }

  @override
  String get orderFlowUpdated => 'Pedido actualizado.';

  @override
  String get orderFlowNote => 'Nota (opcional)';

  @override
  String get orderFlowDocProforma => 'Proforma (PDF o imagen)';

  @override
  String get orderFlowDocProof => 'Comprobante de pago (opcional)';

  @override
  String get orderFlowDocShipping => 'BL o documento de embarque (opcional)';

  @override
  String get orderFlowDocRequired => 'Adjunte la proforma.';

  @override
  String get orderFlowShipRequired => 'Indique buque y número de BL.';

  @override
  String get orderFlowVessel => 'Buque';

  @override
  String get orderFlowBl => 'Número de BL';

  @override
  String get orderFlowPick => 'Elegir archivo';

  @override
  String get orderFlowReplace => 'Cambiar';

  @override
  String get orderFlowFileHint => 'PDF, JPG, PNG o WebP · hasta 25 MB. Las fotos se reducen a 1600 px.';

  @override
  String orderFlowUploading(String pct) {
    return 'Subiendo… $pct';
  }

  @override
  String get orderFlowRetry => 'Reintentar';

  @override
  String orderFlowBalance(String amount) {
    return 'Saldo $amount';
  }

  @override
  String orderFlowConfirmPaymentTitle(String amount) {
    return '¿Confirmar el pago de $amount?';
  }

  @override
  String get orderFlowConfirmPaymentBody => 'Confírmelo solo si el dinero ya está en su cuenta.';

  @override
  String get orderFlowPaymentConfirmed => 'Pago confirmado.';

  @override
  String get orderFlowViewProof => 'Ver comprobante';

  @override
  String get orderFlowDocuments => 'Documentos';

  @override
  String get orderFlowNoDocuments => 'Sin documentos todavía.';

  @override
  String orderFlowDocKind(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'proforma_sent': 'Proforma',
      'payment_reported': 'Comprobante de pago',
      'shipped': 'Documento de embarque',
      'other': 'Documento',
    });
    return '$_temp0';
  }

  @override
  String get orderFlowOpen => 'Abrir';

  @override
  String get orderFlowDocOpenFailed => 'No se pudo abrir el documento.';

  @override
  String get orderFlowRating => 'Calificación';

  @override
  String get orderFlowRatingRequired => 'Elija de 1 a 5 estrellas.';

  @override
  String orderFlowStars(int n) {
    return '$n de 5';
  }

  @override
  String get orderFlowComment => 'Comentario (opcional)';

  @override
  String get orderFlowSendReview => 'Enviar calificación';

  @override
  String orderFlowReviewed(int n) {
    return 'Su calificación: $n de 5';
  }

  @override
  String get productSampleRequest => 'Solicitar muestra';

  @override
  String productSampleDraft(String product) {
    return 'Quisiera solicitar una muestra de $product. ¿Cuál es el costo de la muestra y del envío a Venezuela, y en cuánto tiempo llegaría?';
  }

  @override
  String get quoteFormTitle => 'Nueva cotización';

  @override
  String get quoteFormSend => 'Enviar cotización';

  @override
  String get quoteFormSent => 'Cotización enviada.';

  @override
  String get quoteFormItems => 'Productos y líneas';

  @override
  String get quoteFormAddLine => 'Agregar línea';

  @override
  String get quoteFormFreeLine => 'Línea libre';

  @override
  String get quoteFormRemoveLine => 'Quitar línea';

  @override
  String get quoteFormUnit => 'Unidad';

  @override
  String get quoteFormCbm => 'm³';

  @override
  String get quoteFormNoProducts => 'Aún no tiene productos cargados; use líneas libres.';

  @override
  String quoteFormUseTier(String price) {
    return 'Usar precio de escala $price';
  }

  @override
  String quoteFormBelowMoq(String moq) {
    return 'Debajo del mínimo ($moq)';
  }

  @override
  String get quoteFormTerms => 'Condiciones';

  @override
  String get quoteFormIncoterm => 'Incoterm';

  @override
  String get quoteFormOrigin => 'Puerto de salida';

  @override
  String get quoteFormDest => 'Puerto de destino';

  @override
  String get quoteFormFreight => 'Flete marítimo USD';

  @override
  String get quoteFormLead => 'Producción (días)';

  @override
  String get quoteFormValidDays => 'Válida por (días)';

  @override
  String quoteFormValidUntil(String date) {
    return 'hasta el $date';
  }

  @override
  String get quoteFormPayment => 'Forma de pago';

  @override
  String get quoteFormPaymentOther => 'Escriba la forma de pago';

  @override
  String quoteFormPreset(String key) {
    String _temp0 = intl.Intl.selectLogic(key, {
      'adv30bl70': '30 % de anticipo, 70 % contra copia del BL',
      'adv50': '50 % de anticipo, 50 % antes del embarque',
      'adv100': '100 % por adelantado',
      'lc': 'Carta de crédito a la vista',
      'cad': 'Pago contra documentos (CAD)',
      'other': 'Otra',
    });
    return '$_temp0';
  }

  @override
  String get quoteFormNotes => 'Notas para el comprador';

  @override
  String get quoteFormLinkRfq => 'Solicitud vinculada';

  @override
  String get quoteFormNoRfq => 'Sin vincular';

  @override
  String quoteFormRfqAsked(String qty, String port) {
    return 'Pidió $qty · $port';
  }

  @override
  String quoteFormFill(String pct) {
    return '$pct de un 40HC';
  }

  @override
  String get quoteFormErrNoItems => 'Agregue al menos una línea.';

  @override
  String quoteFormErrLine(int line) {
    return 'Revise la línea $line: descripción, cantidad y precio.';
  }

  @override
  String get quoteFormErrFreight => 'Indique el flete para CFR/CIF.';

  @override
  String get quoteFormErrDest => 'Elija el puerto de destino.';

  @override
  String get quoteFormErrValid => 'La validez no puede ser anterior a hoy.';

  @override
  String get quoteFormErrLead => 'Indique los días de producción.';

  @override
  String get quoteFormErrPayment => 'Indique la forma de pago.';

  @override
  String get quoteFlowFreight => 'Flete';

  @override
  String get quoteFlowWithdraw => 'Retirar cotización';

  @override
  String quoteFlowWithdrawTitle(String number) {
    return '¿Retirar la cotización $number?';
  }

  @override
  String get quoteFlowWithdrawBody => 'El comprador verá que la retiró. Puede enviar otra después.';

  @override
  String quoteFlowSysWithdrawn(String number) {
    return 'Cotización $number retirada';
  }

  @override
  String get rfqFlowQuote => 'Cotizar';

  @override
  String get rfqFlowQuoteAgain => 'Enviar otra cotización';

  @override
  String get rfqFlowQuoted => 'Cotizada';

  @override
  String get rfqFlowQuotedHint => 'Ya envió una cotización a esta solicitud.';

  @override
  String get rfqFlowCardTitle => 'Solicitud de cotización';

  @override
  String get rfqsEmptyTitle => 'No hay solicitudes abiertas';

  @override
  String get rfqFormNumberInvalid => 'Revise los números: coma para decimales (2,5) y punto para miles (1.000).';

  @override
  String rfqStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'open': 'Abierta',
      'awarded': 'Adjudicada',
      'closed': 'Cerrada',
      'expired': 'Vencida',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get errAmountOverBalance => 'El monto supera el saldo pendiente en más de 10 %.';

  @override
  String get errFreightNotAllowed => 'Con FOB o EXW el flete lo paga el comprador: no indique flete.';

  @override
  String get errReauthNeeded => 'Por seguridad, cierre sesión y vuelva a entrar; luego cambie la contraseña.';

  @override
  String get navMyProducts => 'Mis productos';

  @override
  String get supplierStatusActive => 'Publicado';

  @override
  String get supplierStatusPaused => 'Pausado';

  @override
  String get supplierStatusDraft => 'Borrador';

  @override
  String get supplierOpenWebPanel => 'Abrir panel web';

  @override
  String get supplierWebPanelProducts => 'Nuevos productos, fotos y textos se cargan desde el panel web.';

  @override
  String get supplierWebPanelCompany => 'Los datos de la empresa, el logo y la portada se editan desde el panel web.';

  @override
  String get supplierTierQtyInvalid => 'Cantidad inválida';

  @override
  String get supplierTierPriceInvalid => 'Precio inválido';

  @override
  String get supplierTierOrderQty => 'La cantidad debe ser mayor que la del tramo anterior';

  @override
  String get supplierTierOrderPrice => 'El precio debe ser menor que el del tramo anterior';

  @override
  String get supplierTierFirstMoq => 'El primer tramo debe empezar en el pedido mínimo';

  @override
  String supplierTierQtyHint(String unit) {
    return 'Desde ($unit)';
  }

  @override
  String get supplierTierPriceHint => 'USD / unidad';

  @override
  String get supplierTierRemove => 'Quitar tramo';

  @override
  String supplierMoqLabel(String unit) {
    return 'Pedido mínimo ($unit)';
  }

  @override
  String get supplierMoqInvalid => 'Indique una cantidad mayor que 0';

  @override
  String get supplierLeadTimeLabel => 'Plazo de producción (días)';

  @override
  String get supplierLeadTimeInvalid => 'Días enteros entre 0 y 365';

  @override
  String get supplierTiersTitle => 'Precio por cantidad (FOB)';

  @override
  String get supplierTiersHint => 'Cantidad creciente, precio decreciente. El primer tramo es el pedido mínimo.';

  @override
  String get supplierTierQtyCol => 'Desde';

  @override
  String get supplierTierPriceCol => 'FOB USD / unidad';

  @override
  String get supplierTierNeedOne => 'Agregue al menos un tramo de precio';

  @override
  String supplierTierTooMany(int count) {
    return 'Máximo $count tramos';
  }

  @override
  String get supplierTierAdd => 'Agregar tramo';

  @override
  String supplierTierCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tramos',
      one: '1 tramo',
      zero: 'sin precios',
    );
    return '$_temp0';
  }

  @override
  String get supplierNotSavedKept => 'Sus cambios siguen en el formulario.';

  @override
  String get supplierSaved => 'Guardado';

  @override
  String get supplierUnsaved => 'Cambios sin guardar';

  @override
  String get supplierSaveTerms => 'Guardar precios';

  @override
  String get supplierDiscardTitle => '¿Descartar los cambios?';

  @override
  String get supplierDiscardBody => 'Los precios y plazos editados no se guardaron.';

  @override
  String get supplierDiscard => 'Descartar';

  @override
  String get supplierChangedActive => 'Producto publicado: ya aparece en el mercado.';

  @override
  String get supplierChangedPaused => 'Producto pausado: ya no aparece en el mercado.';

  @override
  String get supplierChangedDraft => 'Producto pasado a borrador.';

  @override
  String get supplierEditTerms => 'Editar precios y plazos';

  @override
  String get supplierActionPause => 'Pausar';

  @override
  String get supplierActionPublish => 'Publicar';

  @override
  String get supplierViewInMarket => 'Ver en el mercado';

  @override
  String get supplierSearchHint => 'Buscar por título o código SA';

  @override
  String get supplierClearSearch => 'Borrar búsqueda';

  @override
  String get supplierFilterAll => 'Todos';

  @override
  String get supplierEmptyTitle => 'Todavía no tiene productos';

  @override
  String get supplierEmptyBody =>
      'Cargue el primero desde el panel web; aquí podrá publicarlo, pausarlo y ajustar precios.';

  @override
  String get supplierEmptyFilter => 'Ningún producto coincide con el filtro';

  @override
  String get supplierCompanyProfile => 'Perfil de empresa';

  @override
  String get supplierWarnNoPrice => 'Sin precios';

  @override
  String get supplierWarnNoPacking => 'Sin empaque: sin flete';

  @override
  String supplierWarnMissingLangs(String langs) {
    return 'Falta $langs';
  }

  @override
  String supplierChangeStatus(String status) {
    return 'Estado: $status. Cambiar';
  }

  @override
  String get supplierColProduct => 'Producto';

  @override
  String get supplierColStatus => 'Estado';

  @override
  String get supplierColMoq => 'Pedido mín.';

  @override
  String get supplierColFob => 'FOB (MOQ → mejor)';

  @override
  String get supplierColLead => 'Plazo';

  @override
  String get supplierFobPort => 'Puerto de salida';

  @override
  String get supplierHsCode => 'Código SA';

  @override
  String get supplierPacking => 'Empaque (ud/caja · m³)';

  @override
  String get supplierUpdated => 'Actualizado';

  @override
  String get supplierOverviewTitle => 'Su catálogo';

  @override
  String get supplierOverviewBody => 'Elija un producto para ajustar pedido mínimo, plazo y precios por cantidad.';

  @override
  String get supplierOverviewMissingLangs => 'Con traducción pendiente';

  @override
  String get supplierOverviewKeys => 'Teclado: ↑ ↓ para elegir · clic derecho para más acciones · Esc cierra';

  @override
  String get supplierStorefront => 'Vitrina del proveedor';

  @override
  String get supplierFactExportSince => 'Exporta desde';

  @override
  String get supplierFactFounded => 'Fundada';

  @override
  String get supplierFactEmployees => 'Empleados';

  @override
  String get supplierFactPort => 'Puerto principal';

  @override
  String get supplierFactProducts => 'Productos publicados';

  @override
  String get supplierFactLead => 'Plazo más corto';

  @override
  String supplierAboutOriginal(String lang) {
    return 'Texto original en $lang; sin traducción.';
  }

  @override
  String get supplierContact => 'Contactar';

  @override
  String get supplierReviewsTitle => 'Evaluaciones';

  @override
  String get supplierReviewsEmpty =>
      'Solo los compradores con pedido entregado pueden evaluar. Aún no hay evaluaciones.';

  @override
  String get supplierProductsTitle => 'Productos';

  @override
  String get supplierProductsEmpty => 'Este proveedor no tiene productos publicados.';

  @override
  String get supplierPublicSection => 'Datos públicos';

  @override
  String get supplierPublicHint => 'Se muestran en su vitrina.';

  @override
  String get supplierFieldName => 'Nombre comercial';

  @override
  String get supplierFieldPlace => 'Ubicación';

  @override
  String get supplierFieldCerts => 'Certificados';

  @override
  String get supplierFieldWebsite => 'Sitio web';

  @override
  String get supplierFieldAbout => 'Acerca de la empresa';

  @override
  String get supplierSeeStorefront => 'Ver mi vitrina';

  @override
  String get supplierPrivateSection => 'Datos fiscales';

  @override
  String get supplierPrivateHint => 'No es público: solo lo ven usted y el equipo de verificación.';

  @override
  String get supplierFieldLegalName => 'Razón social';

  @override
  String get supplierFieldTaxIdTr => 'Número fiscal (VKN)';

  @override
  String get supplierFieldTaxIdVe => 'RIF';

  @override
  String get supplierFieldAddress => 'Dirección fiscal';

  @override
  String get supplierVerifTitle => 'Verificación';

  @override
  String get supplierVerifVerified => 'Empresa verificada: su vitrina muestra la insignia.';

  @override
  String supplierVerifPending(String date) {
    return 'Solicitud enviada el $date. El equipo revisa razón social y número fiscal.';
  }

  @override
  String get supplierVerifRejected => 'La verificación fue rechazada. Corrija los datos y vuelva a solicitarla.';

  @override
  String get supplierVerifNone =>
      'Sin verificar. Los compradores ven la insignia de verificación en su vitrina y productos.';

  @override
  String supplierVerifAdminNote(String note) {
    return 'Motivo: $note';
  }

  @override
  String get supplierVerifNoteLabel => 'Nota para el equipo (opcional)';

  @override
  String get supplierVerifNoteHint => 'Ej.: registro mercantil adjunto por correo';

  @override
  String get supplierVerifRequest => 'Solicitar verificación';
}
