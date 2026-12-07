import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('es'), Locale('tr')];

  /// No description provided for @navMarket.
  ///
  /// In es, this message translates to:
  /// **'Mercado'**
  String get navMarket;

  /// No description provided for @navRfqs.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes'**
  String get navRfqs;

  /// No description provided for @navMessages.
  ///
  /// In es, this message translates to:
  /// **'Mensajes'**
  String get navMessages;

  /// No description provided for @navOrders.
  ///
  /// In es, this message translates to:
  /// **'Pedidos'**
  String get navOrders;

  /// No description provided for @navAccount.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get navAccount;

  /// No description provided for @searchHint.
  ///
  /// In es, this message translates to:
  /// **'Buscar productos, proveedores o código HS'**
  String get searchHint;

  /// No description provided for @searchHintShort.
  ///
  /// In es, this message translates to:
  /// **'Buscar productos'**
  String get searchHintShort;

  /// No description provided for @searchClear.
  ///
  /// In es, this message translates to:
  /// **'Borrar búsqueda'**
  String get searchClear;

  /// No description provided for @destPortLabel.
  ///
  /// In es, this message translates to:
  /// **'Puesto en'**
  String get destPortLabel;

  /// No description provided for @destPortTitle.
  ///
  /// In es, this message translates to:
  /// **'Puerto de destino'**
  String get destPortTitle;

  /// No description provided for @fxLine.
  ///
  /// In es, this message translates to:
  /// **'BCV {rate} Bs/USD'**
  String fxLine(String rate);

  /// No description provided for @fxUpdated.
  ///
  /// In es, this message translates to:
  /// **'Tasa oficial BCV, {date}'**
  String fxUpdated(String date);

  /// No description provided for @categoriesTitle.
  ///
  /// In es, this message translates to:
  /// **'Categorías'**
  String get categoriesTitle;

  /// No description provided for @categoriesAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get categoriesAll;

  /// No description provided for @recentRfqsTitle.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes recientes'**
  String get recentRfqsTitle;

  /// No description provided for @seeAll.
  ///
  /// In es, this message translates to:
  /// **'Ver todo'**
  String get seeAll;

  /// No description provided for @productsTitle.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get productsTitle;

  /// No description provided for @productsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 producto} other{{count} productos}}'**
  String productsCount(int count);

  /// No description provided for @sortLabel.
  ///
  /// In es, this message translates to:
  /// **'Ordenar'**
  String get sortLabel;

  /// No description provided for @sortRelevance.
  ///
  /// In es, this message translates to:
  /// **'Relevancia'**
  String get sortRelevance;

  /// No description provided for @sortLanded.
  ///
  /// In es, this message translates to:
  /// **'Menor costo puesto'**
  String get sortLanded;

  /// No description provided for @sortPrice.
  ///
  /// In es, this message translates to:
  /// **'Menor precio FOB'**
  String get sortPrice;

  /// No description provided for @sortNewest.
  ///
  /// In es, this message translates to:
  /// **'Más recientes'**
  String get sortNewest;

  /// No description provided for @noResultsTitle.
  ///
  /// In es, this message translates to:
  /// **'Sin resultados para «{query}»'**
  String noResultsTitle(String query);

  /// No description provided for @noResultsBody.
  ///
  /// In es, this message translates to:
  /// **'Pruebe con otro término, o publique una solicitud y deje que los proveedores le coticen.'**
  String get noResultsBody;

  /// No description provided for @postRfqCta.
  ///
  /// In es, this message translates to:
  /// **'Publicar solicitud'**
  String get postRfqCta;

  /// No description provided for @filterVerified.
  ///
  /// In es, this message translates to:
  /// **'Solo proveedores verificados'**
  String get filterVerified;

  /// No description provided for @landedTag.
  ///
  /// In es, this message translates to:
  /// **'puesto en {port}'**
  String landedTag(String port);

  /// No description provided for @fobAt.
  ///
  /// In es, this message translates to:
  /// **'FOB {port}'**
  String fobAt(String port);

  /// No description provided for @perUnit.
  ///
  /// In es, this message translates to:
  /// **'por {unit}'**
  String perUnit(String unit);

  /// No description provided for @moqLine.
  ///
  /// In es, this message translates to:
  /// **'Mín. {qty}'**
  String moqLine(String qty);

  /// No description provided for @days.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 día} other{{count} días}}'**
  String days(int count);

  /// No description provided for @daysShort.
  ///
  /// In es, this message translates to:
  /// **'{count} d'**
  String daysShort(int count);

  /// No description provided for @estimated.
  ///
  /// In es, this message translates to:
  /// **'estimado'**
  String get estimated;

  /// No description provided for @unitOne.
  ///
  /// In es, this message translates to:
  /// **'{unit, select, pcs{ud} box{caja} m2{m²} m{m} kg{kg} ton{t} set{juego} other{{unit}}}'**
  String unitOne(String unit);

  /// No description provided for @unitMany.
  ///
  /// In es, this message translates to:
  /// **'{unit, select, pcs{ud} box{cajas} m2{m²} m{m} kg{kg} ton{t} set{juegos} other{{unit}}}'**
  String unitMany(String unit);

  /// No description provided for @tiersTitle.
  ///
  /// In es, this message translates to:
  /// **'Precio FOB por volumen'**
  String get tiersTitle;

  /// No description provided for @tierColQty.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get tierColQty;

  /// No description provided for @tierColPrice.
  ///
  /// In es, this message translates to:
  /// **'USD por {unit}'**
  String tierColPrice(String unit);

  /// No description provided for @tierFrom.
  ///
  /// In es, this message translates to:
  /// **'desde {qty}'**
  String tierFrom(String qty);

  /// No description provided for @tierCurrent.
  ///
  /// In es, this message translates to:
  /// **'su cantidad'**
  String get tierCurrent;

  /// No description provided for @calcTitle.
  ///
  /// In es, this message translates to:
  /// **'Costo puesto en Venezuela'**
  String get calcTitle;

  /// No description provided for @calcQty.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get calcQty;

  /// No description provided for @calcPort.
  ///
  /// In es, this message translates to:
  /// **'Puerto de destino'**
  String get calcPort;

  /// No description provided for @calcBelowMoq.
  ///
  /// In es, this message translates to:
  /// **'El mínimo es {qty}.'**
  String calcBelowMoq(String qty);

  /// No description provided for @bdGoods.
  ///
  /// In es, this message translates to:
  /// **'Mercancía FOB'**
  String get bdGoods;

  /// No description provided for @bdGoodsDetail.
  ///
  /// In es, this message translates to:
  /// **'{qty} × {price}'**
  String bdGoodsDetail(String qty, String price);

  /// No description provided for @bdFreight.
  ///
  /// In es, this message translates to:
  /// **'Flete marítimo'**
  String get bdFreight;

  /// No description provided for @bdFreightLcl.
  ///
  /// In es, this message translates to:
  /// **'{cbm} en carga consolidada (LCL)'**
  String bdFreightLcl(String cbm);

  /// No description provided for @bdFreightFcl.
  ///
  /// In es, this message translates to:
  /// **'{count} × 40HC completo'**
  String bdFreightFcl(int count);

  /// No description provided for @bdInsurance.
  ///
  /// In es, this message translates to:
  /// **'Seguro'**
  String get bdInsurance;

  /// No description provided for @bdCif.
  ///
  /// In es, this message translates to:
  /// **'Valor CIF'**
  String get bdCif;

  /// No description provided for @bdDuty.
  ///
  /// In es, this message translates to:
  /// **'Arancel'**
  String get bdDuty;

  /// No description provided for @bdDutyDetail.
  ///
  /// In es, this message translates to:
  /// **'{pct} · capítulo {chapter}'**
  String bdDutyDetail(String pct, String chapter);

  /// No description provided for @bdCustomsFee.
  ///
  /// In es, this message translates to:
  /// **'Tasa por Determinación del Régimen Aduanero'**
  String get bdCustomsFee;

  /// No description provided for @bdIva.
  ///
  /// In es, this message translates to:
  /// **'IVA'**
  String get bdIva;

  /// No description provided for @bdTotal.
  ///
  /// In es, this message translates to:
  /// **'Total puesto en {port}'**
  String bdTotal(String port);

  /// No description provided for @bdPerUnit.
  ///
  /// In es, this message translates to:
  /// **'Por {unit}'**
  String bdPerUnit(String unit);

  /// No description provided for @bdInBs.
  ///
  /// In es, this message translates to:
  /// **'En bolívares, tasa BCV {rate}'**
  String bdInBs(String rate);

  /// No description provided for @bdCartons.
  ///
  /// In es, this message translates to:
  /// **'{cartons} cajas · {cbm}'**
  String bdCartons(String cartons, String cbm);

  /// No description provided for @bdNote.
  ///
  /// In es, this message translates to:
  /// **'Estimado, no vinculante. No incluye agente de aduanas, flete interno ni almacenaje.'**
  String get bdNote;

  /// No description provided for @packagingTitle.
  ///
  /// In es, this message translates to:
  /// **'Empaque y logística'**
  String get packagingTitle;

  /// No description provided for @unitsPerCarton.
  ///
  /// In es, this message translates to:
  /// **'Unidades por caja'**
  String get unitsPerCarton;

  /// No description provided for @cartonCbm.
  ///
  /// In es, this message translates to:
  /// **'Volumen por caja'**
  String get cartonCbm;

  /// No description provided for @cartonKg.
  ///
  /// In es, this message translates to:
  /// **'Peso por caja'**
  String get cartonKg;

  /// No description provided for @cartonsPer40hc.
  ///
  /// In es, this message translates to:
  /// **'Cajas por 40HC'**
  String get cartonsPer40hc;

  /// No description provided for @hsCode.
  ///
  /// In es, this message translates to:
  /// **'Código HS'**
  String get hsCode;

  /// No description provided for @fobPortLabel.
  ///
  /// In es, this message translates to:
  /// **'Puerto de embarque'**
  String get fobPortLabel;

  /// No description provided for @leadTime.
  ///
  /// In es, this message translates to:
  /// **'Producción'**
  String get leadTime;

  /// No description provided for @sample.
  ///
  /// In es, this message translates to:
  /// **'Muestra'**
  String get sample;

  /// No description provided for @sampleYes.
  ///
  /// In es, this message translates to:
  /// **'Disponible'**
  String get sampleYes;

  /// No description provided for @sampleNo.
  ///
  /// In es, this message translates to:
  /// **'No disponible'**
  String get sampleNo;

  /// No description provided for @specsTitle.
  ///
  /// In es, this message translates to:
  /// **'Especificaciones'**
  String get specsTitle;

  /// No description provided for @descriptionTitle.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get descriptionTitle;

  /// No description provided for @contactSupplier.
  ///
  /// In es, this message translates to:
  /// **'Contactar al proveedor'**
  String get contactSupplier;

  /// No description provided for @shareWhatsapp.
  ///
  /// In es, this message translates to:
  /// **'Compartir por WhatsApp'**
  String get shareWhatsapp;

  /// No description provided for @shareProductText.
  ///
  /// In es, this message translates to:
  /// **'{title}\nFOB {fob} · ≈ {landed} puesto en {port}\n{url}'**
  String shareProductText(String title, String fob, String landed, String port, String url);

  /// No description provided for @imageCount.
  ///
  /// In es, this message translates to:
  /// **'{index} de {count}'**
  String imageCount(int index, int count);

  /// No description provided for @verified.
  ///
  /// In es, this message translates to:
  /// **'Verificado'**
  String get verified;

  /// No description provided for @verificationPending.
  ///
  /// In es, this message translates to:
  /// **'En verificación'**
  String get verificationPending;

  /// No description provided for @unverified.
  ///
  /// In es, this message translates to:
  /// **'Sin verificar'**
  String get unverified;

  /// No description provided for @respondsIn.
  ///
  /// In es, this message translates to:
  /// **'Responde en {time}'**
  String respondsIn(String time);

  /// No description provided for @exportsSince.
  ///
  /// In es, this message translates to:
  /// **'Exporta desde {year}'**
  String exportsSince(String year);

  /// No description provided for @employees.
  ///
  /// In es, this message translates to:
  /// **'{range} empleados'**
  String employees(String range);

  /// No description provided for @ratingLine.
  ///
  /// In es, this message translates to:
  /// **'{avg} de 5 · {count, plural, =1{1 pedido entregado} other{{count} pedidos entregados}}'**
  String ratingLine(String avg, int count);

  /// No description provided for @noRatings.
  ///
  /// In es, this message translates to:
  /// **'Sin evaluaciones aún'**
  String get noRatings;

  /// No description provided for @supplierTitle.
  ///
  /// In es, this message translates to:
  /// **'Proveedor'**
  String get supplierTitle;

  /// No description provided for @conversationsEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no tiene conversaciones'**
  String get conversationsEmptyTitle;

  /// No description provided for @conversationsEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Abra un producto y pulse «Contactar al proveedor».'**
  String get conversationsEmptyBody;

  /// No description provided for @pendingTitle.
  ///
  /// In es, this message translates to:
  /// **'Pendiente de su respuesta'**
  String get pendingTitle;

  /// No description provided for @pendingEmpty.
  ///
  /// In es, this message translates to:
  /// **'Nada pendiente. Las cotizaciones y pedidos que requieran su acción aparecen aquí.'**
  String get pendingEmpty;

  /// No description provided for @composerHint.
  ///
  /// In es, this message translates to:
  /// **'Escriba en {mine}; el proveedor lo lee en {theirs}'**
  String composerHint(String mine, String theirs);

  /// No description provided for @composerHintShort.
  ///
  /// In es, this message translates to:
  /// **'Mensaje'**
  String get composerHintShort;

  /// No description provided for @send.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get send;

  /// No description provided for @sendShortcut.
  ///
  /// In es, this message translates to:
  /// **'Enter para enviar · Shift+Enter nueva línea'**
  String get sendShortcut;

  /// No description provided for @attach.
  ///
  /// In es, this message translates to:
  /// **'Adjuntar'**
  String get attach;

  /// No description provided for @showOriginal.
  ///
  /// In es, this message translates to:
  /// **'Ver original ({lang})'**
  String showOriginal(String lang);

  /// No description provided for @showTranslation.
  ///
  /// In es, this message translates to:
  /// **'Ver traducción'**
  String get showTranslation;

  /// No description provided for @translatedFrom.
  ///
  /// In es, this message translates to:
  /// **'Traducido del {lang}'**
  String translatedFrom(String lang);

  /// No description provided for @translationUnavailable.
  ///
  /// In es, this message translates to:
  /// **'Sin traducción · original en {lang}'**
  String translationUnavailable(String lang);

  /// No description provided for @translationRetry.
  ///
  /// In es, this message translates to:
  /// **'Traducir'**
  String get translationRetry;

  /// No description provided for @showAsReceived.
  ///
  /// In es, this message translates to:
  /// **'Ver como lo recibe ({lang})'**
  String showAsReceived(String lang);

  /// No description provided for @langName.
  ///
  /// In es, this message translates to:
  /// **'{lang, select, es{español} tr{turco} en{inglés} other{{lang}}}'**
  String langName(String lang);

  /// No description provided for @copyText.
  ///
  /// In es, this message translates to:
  /// **'Copiar texto'**
  String get copyText;

  /// No description provided for @copied.
  ///
  /// In es, this message translates to:
  /// **'Copiado'**
  String get copied;

  /// No description provided for @deliveryQueued.
  ///
  /// In es, this message translates to:
  /// **'En cola · se envía al reconectar'**
  String get deliveryQueued;

  /// No description provided for @deliverySending.
  ///
  /// In es, this message translates to:
  /// **'Enviando…'**
  String get deliverySending;

  /// No description provided for @deliveryFailed.
  ///
  /// In es, this message translates to:
  /// **'No enviado'**
  String get deliveryFailed;

  /// No description provided for @sysQuoteAccepted.
  ///
  /// In es, this message translates to:
  /// **'Cotización {number} aceptada · pedido creado'**
  String sysQuoteAccepted(String number);

  /// No description provided for @sysQuoteDeclined.
  ///
  /// In es, this message translates to:
  /// **'Cotización {number} rechazada'**
  String sysQuoteDeclined(String number);

  /// No description provided for @sysOrderStatus.
  ///
  /// In es, this message translates to:
  /// **'Pedido: {status}'**
  String sysOrderStatus(String status);

  /// No description provided for @contextTitle.
  ///
  /// In es, this message translates to:
  /// **'Contexto'**
  String get contextTitle;

  /// No description provided for @contextProduct.
  ///
  /// In es, this message translates to:
  /// **'Producto consultado'**
  String get contextProduct;

  /// No description provided for @contextQuotes.
  ///
  /// In es, this message translates to:
  /// **'Cotizaciones'**
  String get contextQuotes;

  /// No description provided for @contextOrder.
  ///
  /// In es, this message translates to:
  /// **'Pedido en curso'**
  String get contextOrder;

  /// No description provided for @openContext.
  ///
  /// In es, this message translates to:
  /// **'Mostrar contexto'**
  String get openContext;

  /// No description provided for @closePane.
  ///
  /// In es, this message translates to:
  /// **'Cerrar panel'**
  String get closePane;

  /// No description provided for @previewQuote.
  ///
  /// In es, this message translates to:
  /// **'Cotización'**
  String get previewQuote;

  /// No description provided for @previewProduct.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get previewProduct;

  /// No description provided for @previewSystem.
  ///
  /// In es, this message translates to:
  /// **'Actualización del pedido'**
  String get previewSystem;

  /// No description provided for @previewImage.
  ///
  /// In es, this message translates to:
  /// **'Imagen'**
  String get previewImage;

  /// No description provided for @previewFile.
  ///
  /// In es, this message translates to:
  /// **'Archivo'**
  String get previewFile;

  /// No description provided for @today.
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In es, this message translates to:
  /// **'Ayer'**
  String get yesterday;

  /// No description provided for @unreadCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 sin leer} other{{count} sin leer}}'**
  String unreadCount(int count);

  /// No description provided for @quoteTitle.
  ///
  /// In es, this message translates to:
  /// **'Cotización {number}'**
  String quoteTitle(String number);

  /// No description provided for @quoteStatus.
  ///
  /// In es, this message translates to:
  /// **'{status, select, sent{Pendiente} accepted{Aceptada} declined{Rechazada} withdrawn{Retirada} expired{Vencida} other{{status}}}'**
  String quoteStatus(String status);

  /// No description provided for @colDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get colDescription;

  /// No description provided for @colQty.
  ///
  /// In es, this message translates to:
  /// **'Cant.'**
  String get colQty;

  /// No description provided for @colUnitPrice.
  ///
  /// In es, this message translates to:
  /// **'Precio'**
  String get colUnitPrice;

  /// No description provided for @colAmount.
  ///
  /// In es, this message translates to:
  /// **'Importe'**
  String get colAmount;

  /// No description provided for @quoteTotal.
  ///
  /// In es, this message translates to:
  /// **'Total {incoterm} {port}'**
  String quoteTotal(String incoterm, String port);

  /// No description provided for @quoteLead.
  ///
  /// In es, this message translates to:
  /// **'Producción'**
  String get quoteLead;

  /// No description provided for @quoteValid.
  ///
  /// In es, this message translates to:
  /// **'Válida hasta'**
  String get quoteValid;

  /// No description provided for @quotePayment.
  ///
  /// In es, this message translates to:
  /// **'Pago'**
  String get quotePayment;

  /// No description provided for @quoteVolume.
  ///
  /// In es, this message translates to:
  /// **'Volumen'**
  String get quoteVolume;

  /// No description provided for @quoteNotes.
  ///
  /// In es, this message translates to:
  /// **'Notas'**
  String get quoteNotes;

  /// No description provided for @quoteAccept.
  ///
  /// In es, this message translates to:
  /// **'Aceptar cotización'**
  String get quoteAccept;

  /// No description provided for @quoteDecline.
  ///
  /// In es, this message translates to:
  /// **'Rechazar'**
  String get quoteDecline;

  /// No description provided for @quoteAcceptTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Aceptar la cotización {number}?'**
  String quoteAcceptTitle(String number);

  /// No description provided for @quoteAcceptBody.
  ///
  /// In es, this message translates to:
  /// **'Se crea un pedido por {total} con {supplier}. El pago se hace fuera de la plataforma y aquí se registra.'**
  String quoteAcceptBody(String total, String supplier);

  /// No description provided for @quoteDeclineTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Rechazar la cotización {number}?'**
  String quoteDeclineTitle(String number);

  /// No description provided for @quoteDeclineBody.
  ///
  /// In es, this message translates to:
  /// **'El proveedor verá el rechazo y podrá enviar otra cotización.'**
  String get quoteDeclineBody;

  /// No description provided for @quoteAccepted.
  ///
  /// In es, this message translates to:
  /// **'Pedido creado'**
  String get quoteAccepted;

  /// No description provided for @viewOrder.
  ///
  /// In es, this message translates to:
  /// **'Ver pedido'**
  String get viewOrder;

  /// No description provided for @confirm.
  ///
  /// In es, this message translates to:
  /// **'Confirmar'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @ordersEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Sin pedidos todavía'**
  String get ordersEmptyTitle;

  /// No description provided for @ordersEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Cuando acepte una cotización, el pedido y su seguimiento aparecen aquí.'**
  String get ordersEmptyBody;

  /// No description provided for @orderStatus.
  ///
  /// In es, this message translates to:
  /// **'{status, select, confirmed{Confirmado} proforma_sent{Proforma enviada} payment_reported{Pago reportado} payment_confirmed{Pago confirmado} in_production{En producción} ready_to_ship{Listo para embarque} shipped{Embarcado} in_customs{En aduana} delivered{Entregado} cancelled{Cancelado} other{{status}}}'**
  String orderStatus(String status);

  /// No description provided for @orderStatusShort.
  ///
  /// In es, this message translates to:
  /// **'{status, select, confirmed{Confirmado} proforma_sent{Proforma} payment_reported{Pago rep.} payment_confirmed{Pago conf.} in_production{Producción} ready_to_ship{Listo} shipped{Embarcado} in_customs{Aduana} delivered{Entregado} cancelled{Cancelado} other{{status}}}'**
  String orderStatusShort(String status);

  /// No description provided for @orderNext.
  ///
  /// In es, this message translates to:
  /// **'{status, select, confirmed{El proveedor prepara la proforma.} proforma_sent{Revise la proforma y reporte el pago del anticipo.} payment_reported{El proveedor está verificando su pago.} payment_confirmed{Pago confirmado. Comienza la producción.} in_production{En producción. El proveedor avisa cuando esté listo para embarque.} ready_to_ship{Listo. Se carga en la próxima salida.} shipped{En tránsito. Confirme la recepción cuando retire la mercancía.} in_customs{En nacionalización. Confirme la recepción al retirar.} delivered{Entregado.} cancelled{Pedido cancelado.} other{}}'**
  String orderNext(String status);

  /// No description provided for @orderPaid.
  ///
  /// In es, this message translates to:
  /// **'Pagado {paid} de {total}'**
  String orderPaid(String paid, String total);

  /// No description provided for @orderItems.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get orderItems;

  /// No description provided for @orderPayments.
  ///
  /// In es, this message translates to:
  /// **'Pagos'**
  String get orderPayments;

  /// No description provided for @orderShipping.
  ///
  /// In es, this message translates to:
  /// **'Embarque'**
  String get orderShipping;

  /// No description provided for @orderHistory.
  ///
  /// In es, this message translates to:
  /// **'Historial'**
  String get orderHistory;

  /// No description provided for @vessel.
  ///
  /// In es, this message translates to:
  /// **'Buque'**
  String get vessel;

  /// No description provided for @blNumber.
  ///
  /// In es, this message translates to:
  /// **'BL'**
  String get blNumber;

  /// No description provided for @route.
  ///
  /// In es, this message translates to:
  /// **'Ruta'**
  String get route;

  /// No description provided for @reportPayment.
  ///
  /// In es, this message translates to:
  /// **'Reportar pago'**
  String get reportPayment;

  /// No description provided for @paymentMethod.
  ///
  /// In es, this message translates to:
  /// **'{method, select, zelle{Zelle} usdt{USDT} wire{Transferencia} cash_usd{Efectivo USD} other{Otro}}'**
  String paymentMethod(String method);

  /// No description provided for @paymentMethodLabel.
  ///
  /// In es, this message translates to:
  /// **'Método'**
  String get paymentMethodLabel;

  /// No description provided for @paymentAmount.
  ///
  /// In es, this message translates to:
  /// **'Monto en USD'**
  String get paymentAmount;

  /// No description provided for @paymentReference.
  ///
  /// In es, this message translates to:
  /// **'Referencia o número de operación'**
  String get paymentReference;

  /// No description provided for @paymentReported.
  ///
  /// In es, this message translates to:
  /// **'Pago reportado. El proveedor lo confirmará.'**
  String get paymentReported;

  /// No description provided for @paymentConfirmedOn.
  ///
  /// In es, this message translates to:
  /// **'confirmado {date}'**
  String paymentConfirmedOn(String date);

  /// No description provided for @paymentAwaiting.
  ///
  /// In es, this message translates to:
  /// **'por confirmar'**
  String get paymentAwaiting;

  /// No description provided for @confirmDelivery.
  ///
  /// In es, this message translates to:
  /// **'Confirmar recepción'**
  String get confirmDelivery;

  /// No description provided for @openConversation.
  ///
  /// In es, this message translates to:
  /// **'Abrir conversación'**
  String get openConversation;

  /// No description provided for @selectOrder.
  ///
  /// In es, this message translates to:
  /// **'Seleccione un pedido'**
  String get selectOrder;

  /// No description provided for @closedLabel.
  ///
  /// In es, this message translates to:
  /// **'cerrado'**
  String get closedLabel;

  /// No description provided for @transitDays.
  ///
  /// In es, this message translates to:
  /// **'{count} días de tránsito'**
  String transitDays(int count);

  /// No description provided for @share.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get share;

  /// No description provided for @rfqsTitle.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes de cotización'**
  String get rfqsTitle;

  /// No description provided for @rfqsLead.
  ///
  /// In es, this message translates to:
  /// **'Los proveedores no pueden escribirle primero: solo responden a solicitudes abiertas.'**
  String get rfqsLead;

  /// No description provided for @rfqNew.
  ///
  /// In es, this message translates to:
  /// **'Nueva solicitud'**
  String get rfqNew;

  /// No description provided for @rfqQuotes.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{sin cotizaciones} =1{1 cotización} other{{count} cotizaciones}}'**
  String rfqQuotes(int count);

  /// No description provided for @rfqTarget.
  ///
  /// In es, this message translates to:
  /// **'objetivo {price}'**
  String rfqTarget(String price);

  /// No description provided for @rfqNeededBy.
  ///
  /// In es, this message translates to:
  /// **'para el {date}'**
  String rfqNeededBy(String date);

  /// No description provided for @rfqVerifiedBuyer.
  ///
  /// In es, this message translates to:
  /// **'Comprador verificado'**
  String get rfqVerifiedBuyer;

  /// No description provided for @rfqMine.
  ///
  /// In es, this message translates to:
  /// **'Suya'**
  String get rfqMine;

  /// No description provided for @rfqExpires.
  ///
  /// In es, this message translates to:
  /// **'vence el {date}'**
  String rfqExpires(String date);

  /// No description provided for @rfqFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get rfqFilterAll;

  /// No description provided for @rfqFilterMine.
  ///
  /// In es, this message translates to:
  /// **'Mis solicitudes'**
  String get rfqFilterMine;

  /// No description provided for @rfqFormTitle.
  ///
  /// In es, this message translates to:
  /// **'Qué necesita'**
  String get rfqFormTitle;

  /// No description provided for @rfqFormTitleHint.
  ///
  /// In es, this message translates to:
  /// **'Ej.: Spaghetti 400 g, marca propia'**
  String get rfqFormTitleHint;

  /// No description provided for @rfqFormDetails.
  ///
  /// In es, this message translates to:
  /// **'Detalles: medidas, calidad, empaque'**
  String get rfqFormDetails;

  /// No description provided for @rfqFormQty.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get rfqFormQty;

  /// No description provided for @rfqFormUnit.
  ///
  /// In es, this message translates to:
  /// **'Unidad'**
  String get rfqFormUnit;

  /// No description provided for @rfqFormPort.
  ///
  /// In es, this message translates to:
  /// **'Puerto de destino'**
  String get rfqFormPort;

  /// No description provided for @rfqFormTarget.
  ///
  /// In es, this message translates to:
  /// **'Precio objetivo USD (opcional)'**
  String get rfqFormTarget;

  /// No description provided for @rfqPublish.
  ///
  /// In es, this message translates to:
  /// **'Publicar solicitud'**
  String get rfqPublish;

  /// No description provided for @rfqPublished.
  ///
  /// In es, this message translates to:
  /// **'Solicitud publicada. Los proveedores verificados ya pueden cotizar.'**
  String get rfqPublished;

  /// No description provided for @rfqFormInvalid.
  ///
  /// In es, this message translates to:
  /// **'Complete el título (mín. 4 caracteres) y una cantidad mayor que cero.'**
  String get rfqFormInvalid;

  /// No description provided for @selectRfq.
  ///
  /// In es, this message translates to:
  /// **'Seleccione una solicitud'**
  String get selectRfq;

  /// No description provided for @rfqDetails.
  ///
  /// In es, this message translates to:
  /// **'Detalles'**
  String get rfqDetails;

  /// No description provided for @rfqOriginal.
  ///
  /// In es, this message translates to:
  /// **'Publicada en {lang}'**
  String rfqOriginal(String lang);

  /// No description provided for @minutesAgo.
  ///
  /// In es, this message translates to:
  /// **'hace {count} min'**
  String minutesAgo(int count);

  /// No description provided for @hoursAgo.
  ///
  /// In es, this message translates to:
  /// **'hace {count} h'**
  String hoursAgo(int count);

  /// No description provided for @daysAgo.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{ayer} other{hace {count} días}}'**
  String daysAgo(int count);

  /// No description provided for @justNow.
  ///
  /// In es, this message translates to:
  /// **'ahora'**
  String get justNow;

  /// No description provided for @durationMinutes.
  ///
  /// In es, this message translates to:
  /// **'~{count} min'**
  String durationMinutes(int count);

  /// No description provided for @durationHours.
  ///
  /// In es, this message translates to:
  /// **'~{count} h'**
  String durationHours(String count);

  /// No description provided for @accountTitle.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get accountTitle;

  /// No description provided for @companyTitle.
  ///
  /// In es, this message translates to:
  /// **'Empresa'**
  String get companyTitle;

  /// No description provided for @profileTitle.
  ///
  /// In es, this message translates to:
  /// **'Usuario'**
  String get profileTitle;

  /// No description provided for @roleName.
  ///
  /// In es, this message translates to:
  /// **'{role, select, buyer{Comprador} supplier{Proveedor} admin{Administrador} other{{role}}}'**
  String roleName(String role);

  /// No description provided for @preferencesTitle.
  ///
  /// In es, this message translates to:
  /// **'Preferencias'**
  String get preferencesTitle;

  /// No description provided for @language.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In es, this message translates to:
  /// **'Tema'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In es, this message translates to:
  /// **'Sistema'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In es, this message translates to:
  /// **'Claro'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In es, this message translates to:
  /// **'Oscuro'**
  String get themeDark;

  /// No description provided for @defaultPort.
  ///
  /// In es, this message translates to:
  /// **'Puerto de destino predeterminado'**
  String get defaultPort;

  /// No description provided for @dataSaver.
  ///
  /// In es, this message translates to:
  /// **'Ahorro de datos'**
  String get dataSaver;

  /// No description provided for @dataSaverBody.
  ///
  /// In es, this message translates to:
  /// **'Imágenes pequeñas; las fotos se cargan al tocarlas.'**
  String get dataSaverBody;

  /// No description provided for @demoTitle.
  ///
  /// In es, this message translates to:
  /// **'Datos de demostración'**
  String get demoTitle;

  /// No description provided for @demoBody.
  ///
  /// In es, this message translates to:
  /// **'Esta versión funciona con datos de ejemplo. La conexión con el servidor se activa en la próxima entrega.'**
  String get demoBody;

  /// No description provided for @developerTitle.
  ///
  /// In es, this message translates to:
  /// **'Desarrollo'**
  String get developerTitle;

  /// No description provided for @simulateOffline.
  ///
  /// In es, this message translates to:
  /// **'Simular sin conexión'**
  String get simulateOffline;

  /// No description provided for @componentGallery.
  ///
  /// In es, this message translates to:
  /// **'Galería de componentes'**
  String get componentGallery;

  /// No description provided for @signOut.
  ///
  /// In es, this message translates to:
  /// **'Cerrar sesión'**
  String get signOut;

  /// No description provided for @ordersSummary.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 pedido activo} other{{count} pedidos activos}}'**
  String ordersSummary(int count);

  /// No description provided for @loading.
  ///
  /// In es, this message translates to:
  /// **'Cargando…'**
  String get loading;

  /// No description provided for @errorTitle.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar'**
  String get errorTitle;

  /// No description provided for @errorBody.
  ///
  /// In es, this message translates to:
  /// **'Revise su conexión e intente de nuevo.'**
  String get errorBody;

  /// No description provided for @errorOffline.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión. Intente de nuevo al reconectar.'**
  String get errorOffline;

  /// No description provided for @retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry;

  /// No description provided for @offlineBanner.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión · mostrando datos guardados'**
  String get offlineBanner;

  /// No description provided for @offlineQueued.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 mensaje en cola} other{{count} mensajes en cola}}'**
  String offlineQueued(int count);

  /// No description provided for @back.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get back;

  /// No description provided for @close.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get close;

  /// No description provided for @notFound.
  ///
  /// In es, this message translates to:
  /// **'No encontramos esta página.'**
  String get notFound;

  /// No description provided for @goHome.
  ///
  /// In es, this message translates to:
  /// **'Ir al mercado'**
  String get goHome;

  /// No description provided for @galleryTitle.
  ///
  /// In es, this message translates to:
  /// **'Galería de componentes'**
  String get galleryTitle;

  /// No description provided for @galleryButtons.
  ///
  /// In es, this message translates to:
  /// **'Botones'**
  String get galleryButtons;

  /// No description provided for @galleryInputs.
  ///
  /// In es, this message translates to:
  /// **'Campos y filtros'**
  String get galleryInputs;

  /// No description provided for @galleryStates.
  ///
  /// In es, this message translates to:
  /// **'Estados'**
  String get galleryStates;

  /// No description provided for @galleryPrice.
  ///
  /// In es, this message translates to:
  /// **'Precio y costo puesto'**
  String get galleryPrice;

  /// No description provided for @galleryLogistics.
  ///
  /// In es, this message translates to:
  /// **'Logística'**
  String get galleryLogistics;

  /// No description provided for @galleryCards.
  ///
  /// In es, this message translates to:
  /// **'Tarjetas'**
  String get galleryCards;

  /// No description provided for @galleryChat.
  ///
  /// In es, this message translates to:
  /// **'Conversación'**
  String get galleryChat;

  /// No description provided for @galleryOrder.
  ///
  /// In es, this message translates to:
  /// **'Seguimiento de pedido'**
  String get galleryOrder;

  /// No description provided for @sampleLabel.
  ///
  /// In es, this message translates to:
  /// **'Etiqueta'**
  String get sampleLabel;

  /// No description provided for @sampleDisabled.
  ///
  /// In es, this message translates to:
  /// **'Desactivado'**
  String get sampleDisabled;

  /// No description provided for @sampleOutline.
  ///
  /// In es, this message translates to:
  /// **'Secundario'**
  String get sampleOutline;

  /// No description provided for @sampleGhost.
  ///
  /// In es, this message translates to:
  /// **'Terciario'**
  String get sampleGhost;

  /// No description provided for @sampleDanger.
  ///
  /// In es, this message translates to:
  /// **'Rechazar'**
  String get sampleDanger;

  /// No description provided for @menuView.
  ///
  /// In es, this message translates to:
  /// **'Ver'**
  String get menuView;

  /// No description provided for @menuGo.
  ///
  /// In es, this message translates to:
  /// **'Ir'**
  String get menuGo;

  /// No description provided for @menuSearch.
  ///
  /// In es, this message translates to:
  /// **'Buscar'**
  String get menuSearch;

  /// No description provided for @menuToggleTheme.
  ///
  /// In es, this message translates to:
  /// **'Cambiar tema'**
  String get menuToggleTheme;

  /// No description provided for @rfqQuotesLabel.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{cotización} other{cotizaciones}}'**
  String rfqQuotesLabel(int count);

  /// No description provided for @menuWindow.
  ///
  /// In es, this message translates to:
  /// **'Ventana'**
  String get menuWindow;

  /// No description provided for @whatsapp.
  ///
  /// In es, this message translates to:
  /// **'WhatsApp'**
  String get whatsapp;

  /// No description provided for @factTarget.
  ///
  /// In es, this message translates to:
  /// **'Precio objetivo'**
  String get factTarget;

  /// No description provided for @factNeededBy.
  ///
  /// In es, this message translates to:
  /// **'Fecha requerida'**
  String get factNeededBy;

  /// No description provided for @factExpires.
  ///
  /// In es, this message translates to:
  /// **'Vence'**
  String get factExpires;

  /// No description provided for @emailLabel.
  ///
  /// In es, this message translates to:
  /// **'Correo'**
  String get emailLabel;

  /// No description provided for @phoneLabel.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get phoneLabel;

  /// No description provided for @locationLabel.
  ///
  /// In es, this message translates to:
  /// **'Ubicación'**
  String get locationLabel;

  /// No description provided for @bdFreightMissing.
  ///
  /// In es, this message translates to:
  /// **'sin tarifa de flete; total sin flete'**
  String get bdFreightMissing;

  /// No description provided for @lastUpdated.
  ///
  /// In es, this message translates to:
  /// **'Actualizado {when}'**
  String lastUpdated(String when);

  /// No description provided for @loadMore.
  ///
  /// In es, this message translates to:
  /// **'Cargar {count} más'**
  String loadMore(int count);

  /// No description provided for @photoCredit.
  ///
  /// In es, this message translates to:
  /// **'Foto: {author} · {license}'**
  String photoCredit(String author, String license);

  /// No description provided for @landedRange.
  ///
  /// In es, this message translates to:
  /// **'entre {low} y {high}'**
  String landedRange(String low, String high);

  /// No description provided for @dutyBasisHs.
  ///
  /// In es, this message translates to:
  /// **'Arancel según partida {prefix}'**
  String dutyBasisHs(String prefix);

  /// No description provided for @dutyBasisChapter.
  ///
  /// In es, this message translates to:
  /// **'Arancel según capítulo {chapter}'**
  String dutyBasisChapter(String chapter);

  /// No description provided for @dutyBasisDefault.
  ///
  /// In es, this message translates to:
  /// **'Arancel general estimado (sin dato para este código)'**
  String get dutyBasisDefault;

  /// No description provided for @dutyRange.
  ///
  /// In es, this message translates to:
  /// **'rango {low}–{high}'**
  String dutyRange(String low, String high);

  /// No description provided for @confidenceLevel.
  ///
  /// In es, this message translates to:
  /// **'{level, select, high{confianza alta} medium{confianza media} low{confianza baja} other{sin dato}}'**
  String confidenceLevel(String level);

  /// No description provided for @freightProxyNote.
  ///
  /// In es, this message translates to:
  /// **'Flete de referencia ({asOf}): no hay tarifas publicadas desde Turquía; el monto real puede variar.'**
  String freightProxyNote(String asOf);

  /// No description provided for @freightMissingNote.
  ///
  /// In es, this message translates to:
  /// **'Sin tarifa de flete para esta ruta: el total no incluye flete.'**
  String get freightMissingNote;

  /// No description provided for @retrySend.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retrySend;

  /// No description provided for @moreFromSupplier.
  ///
  /// In es, this message translates to:
  /// **'Más de este proveedor'**
  String get moreFromSupplier;

  /// No description provided for @customerSince.
  ///
  /// In es, this message translates to:
  /// **'Comprador'**
  String get customerSince;

  /// No description provided for @acctEditProfile.
  ///
  /// In es, this message translates to:
  /// **'Editar perfil'**
  String get acctEditProfile;

  /// No description provided for @acctFullName.
  ///
  /// In es, this message translates to:
  /// **'Nombre completo'**
  String get acctFullName;

  /// No description provided for @acctPhone.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get acctPhone;

  /// No description provided for @acctWhatsapp.
  ///
  /// In es, this message translates to:
  /// **'WhatsApp'**
  String get acctWhatsapp;

  /// No description provided for @acctPhoneHint.
  ///
  /// In es, this message translates to:
  /// **'+58 414 123 4567'**
  String get acctPhoneHint;

  /// No description provided for @acctPhoneHelp.
  ///
  /// In es, this message translates to:
  /// **'Formato internacional con código de país, p. ej. +58 414 123 4567.'**
  String get acctPhoneHelp;

  /// No description provided for @acctPhoneProblem.
  ///
  /// In es, this message translates to:
  /// **'{problem, select, notInternational{Empiece con + y el código de país} badCharacters{Use solo dígitos, espacios y +} tooShort{Número demasiado corto} tooLong{Número demasiado largo (máx. 15 dígitos)} other{Número no válido}}'**
  String acctPhoneProblem(String problem);

  /// No description provided for @acctNameRequired.
  ///
  /// In es, this message translates to:
  /// **'Escriba su nombre'**
  String get acctNameRequired;

  /// No description provided for @acctSave.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get acctSave;

  /// No description provided for @acctSaved.
  ///
  /// In es, this message translates to:
  /// **'Cambios guardados'**
  String get acctSaved;

  /// No description provided for @acctSyncFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar en su cuenta; el cambio quedó solo en este dispositivo.'**
  String get acctSyncFailed;

  /// No description provided for @acctSecurity.
  ///
  /// In es, this message translates to:
  /// **'Seguridad'**
  String get acctSecurity;

  /// No description provided for @acctChangePassword.
  ///
  /// In es, this message translates to:
  /// **'Cambiar contraseña'**
  String get acctChangePassword;

  /// No description provided for @acctNewPassword.
  ///
  /// In es, this message translates to:
  /// **'Nueva contraseña'**
  String get acctNewPassword;

  /// No description provided for @acctRepeatPassword.
  ///
  /// In es, this message translates to:
  /// **'Repita la contraseña'**
  String get acctRepeatPassword;

  /// No description provided for @acctPasswordShort.
  ///
  /// In es, this message translates to:
  /// **'Mínimo 8 caracteres'**
  String get acctPasswordShort;

  /// No description provided for @acctPasswordMismatch.
  ///
  /// In es, this message translates to:
  /// **'Las contraseñas no coinciden'**
  String get acctPasswordMismatch;

  /// No description provided for @acctPasswordChanged.
  ///
  /// In es, this message translates to:
  /// **'Contraseña actualizada'**
  String get acctPasswordChanged;

  /// No description provided for @acctShortcuts.
  ///
  /// In es, this message translates to:
  /// **'Mis listas'**
  String get acctShortcuts;

  /// No description provided for @acctStorage.
  ///
  /// In es, this message translates to:
  /// **'Almacenamiento'**
  String get acctStorage;

  /// No description provided for @acctImageCache.
  ///
  /// In es, this message translates to:
  /// **'Caché de imágenes'**
  String get acctImageCache;

  /// No description provided for @acctImageCacheBody.
  ///
  /// In es, this message translates to:
  /// **'{size} de {limit} como máximo; se borra lo menos usado.'**
  String acctImageCacheBody(String size, String limit);

  /// No description provided for @acctClearCache.
  ///
  /// In es, this message translates to:
  /// **'Vaciar caché'**
  String get acctClearCache;

  /// No description provided for @acctCacheCleared.
  ///
  /// In es, this message translates to:
  /// **'Se liberaron {size}'**
  String acctCacheCleared(String size);

  /// No description provided for @acctAbout.
  ///
  /// In es, this message translates to:
  /// **'Acerca de'**
  String get acctAbout;

  /// No description provided for @acctVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}'**
  String acctVersion(String version);

  /// No description provided for @acctDataSaverSynced.
  ///
  /// In es, this message translates to:
  /// **'Se guarda también en su cuenta.'**
  String get acctDataSaverSynced;

  /// No description provided for @acctWhatsappLabel.
  ///
  /// In es, this message translates to:
  /// **'WhatsApp'**
  String get acctWhatsappLabel;

  /// No description provided for @acctSignOutPendingTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Cerrar sesión?'**
  String get acctSignOutPendingTitle;

  /// No description provided for @acctSignOutPendingBody.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Hay 1 mensaje sin enviar en este dispositivo. Si cierra sesión, se perderá.} other{Hay {count} mensajes sin enviar en este dispositivo. Si cierra sesión, se perderán.}}'**
  String acctSignOutPendingBody(int count);

  /// No description provided for @authSignInTitle.
  ///
  /// In es, this message translates to:
  /// **'Entrar'**
  String get authSignInTitle;

  /// No description provided for @authSignInLead.
  ///
  /// In es, this message translates to:
  /// **'Para escribir a proveedores, pedir cotizaciones y seguir sus pedidos.'**
  String get authSignInLead;

  /// No description provided for @authEmail.
  ///
  /// In es, this message translates to:
  /// **'Correo'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get authPassword;

  /// No description provided for @authPasswordHint.
  ///
  /// In es, this message translates to:
  /// **'Mínimo 8 caracteres'**
  String get authPasswordHint;

  /// No description provided for @authSignIn.
  ///
  /// In es, this message translates to:
  /// **'Entrar'**
  String get authSignIn;

  /// No description provided for @authNoAccount.
  ///
  /// In es, this message translates to:
  /// **'¿No tiene cuenta?'**
  String get authNoAccount;

  /// No description provided for @authCreateAccount.
  ///
  /// In es, this message translates to:
  /// **'Crear cuenta'**
  String get authCreateAccount;

  /// No description provided for @authHaveAccount.
  ///
  /// In es, this message translates to:
  /// **'¿Ya tiene cuenta?'**
  String get authHaveAccount;

  /// No description provided for @authSignUpTitle.
  ///
  /// In es, this message translates to:
  /// **'Crear cuenta'**
  String get authSignUpTitle;

  /// No description provided for @authSignUpLead.
  ///
  /// In es, this message translates to:
  /// **'Una cuenta por empresa. Después le pedimos los datos de la empresa.'**
  String get authSignUpLead;

  /// No description provided for @authAccountType.
  ///
  /// In es, this message translates to:
  /// **'Tipo de cuenta'**
  String get authAccountType;

  /// No description provided for @authBuyerOption.
  ///
  /// In es, this message translates to:
  /// **'Comprador — Venezuela'**
  String get authBuyerOption;

  /// No description provided for @authBuyerHint.
  ///
  /// In es, this message translates to:
  /// **'Importo productos de Turquía'**
  String get authBuyerHint;

  /// No description provided for @authSupplierOption.
  ///
  /// In es, this message translates to:
  /// **'Proveedor — Türkiye'**
  String get authSupplierOption;

  /// No description provided for @authSupplierHint.
  ///
  /// In es, this message translates to:
  /// **'Exporto a Venezuela'**
  String get authSupplierHint;

  /// No description provided for @authOnboardingTitle.
  ///
  /// In es, this message translates to:
  /// **'Complete su registro'**
  String get authOnboardingTitle;

  /// No description provided for @authOnboardingLead.
  ///
  /// In es, this message translates to:
  /// **'Estos datos aparecen en sus cotizaciones, pedidos y mensajes.'**
  String get authOnboardingLead;

  /// No description provided for @authFullName.
  ///
  /// In es, this message translates to:
  /// **'Nombre y apellido'**
  String get authFullName;

  /// No description provided for @authCompanyName.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la empresa'**
  String get authCompanyName;

  /// No description provided for @authState.
  ///
  /// In es, this message translates to:
  /// **'Estado'**
  String get authState;

  /// No description provided for @authProvince.
  ///
  /// In es, this message translates to:
  /// **'Provincia (il)'**
  String get authProvince;

  /// No description provided for @authCity.
  ///
  /// In es, this message translates to:
  /// **'Ciudad'**
  String get authCity;

  /// No description provided for @authPhone.
  ///
  /// In es, this message translates to:
  /// **'Teléfono / WhatsApp'**
  String get authPhone;

  /// No description provided for @authFinish.
  ///
  /// In es, this message translates to:
  /// **'Guardar y continuar'**
  String get authFinish;

  /// No description provided for @authRequiredTitle.
  ///
  /// In es, this message translates to:
  /// **'Inicie sesión para continuar'**
  String get authRequiredTitle;

  /// No description provided for @authBrowse.
  ///
  /// In es, this message translates to:
  /// **'Seguir viendo el mercado'**
  String get authBrowse;

  /// No description provided for @authInvalidForm.
  ///
  /// In es, this message translates to:
  /// **'Revise el correo y la contraseña (mínimo 6 caracteres).'**
  String get authInvalidForm;

  /// No description provided for @authOnboardingInvalid.
  ///
  /// In es, this message translates to:
  /// **'Complete nombre y empresa (mínimo 2 caracteres).'**
  String get authOnboardingInvalid;

  /// No description provided for @authDemoAccounts.
  ///
  /// In es, this message translates to:
  /// **'Cuentas de prueba'**
  String get authDemoAccounts;

  /// No description provided for @authSignedInAs.
  ///
  /// In es, this message translates to:
  /// **'Sesión iniciada como {email}'**
  String authSignedInAs(String email);

  /// No description provided for @authMarketToday.
  ///
  /// In es, this message translates to:
  /// **'Hoy en el mercado'**
  String get authMarketToday;

  /// No description provided for @authSignUpInvalidForm.
  ///
  /// In es, this message translates to:
  /// **'Revise el correo y la contraseña (mínimo 8 caracteres).'**
  String get authSignUpInvalidForm;

  /// No description provided for @netRestored.
  ///
  /// In es, this message translates to:
  /// **'Conexión restablecida'**
  String get netRestored;

  /// No description provided for @netSending.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Enviando 1 mensaje…} other{Enviando {count} mensajes…}}'**
  String netSending(int count);

  /// No description provided for @netSent.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Se envió 1 mensaje} other{Se enviaron {count} mensajes}}'**
  String netSent(int count);

  /// No description provided for @errOffline.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión. Se reintentará al reconectar.'**
  String get errOffline;

  /// No description provided for @errTimeout.
  ///
  /// In es, this message translates to:
  /// **'El servidor tardó demasiado en responder.'**
  String get errTimeout;

  /// No description provided for @errRateLimited.
  ///
  /// In es, this message translates to:
  /// **'Demasiadas solicitudes seguidas. Espere un momento.'**
  String get errRateLimited;

  /// No description provided for @errNotAuthenticated.
  ///
  /// In es, this message translates to:
  /// **'Inicie sesión para continuar.'**
  String get errNotAuthenticated;

  /// No description provided for @errNotOnboarded.
  ///
  /// In es, this message translates to:
  /// **'Complete su registro para continuar.'**
  String get errNotOnboarded;

  /// No description provided for @errForbidden.
  ///
  /// In es, this message translates to:
  /// **'Su cuenta no tiene permiso para esta acción.'**
  String get errForbidden;

  /// No description provided for @errInvalidCredentials.
  ///
  /// In es, this message translates to:
  /// **'Correo o contraseña incorrectos.'**
  String get errInvalidCredentials;

  /// No description provided for @errEmailTaken.
  ///
  /// In es, this message translates to:
  /// **'Ya existe una cuenta con ese correo.'**
  String get errEmailTaken;

  /// No description provided for @errWeakPassword.
  ///
  /// In es, this message translates to:
  /// **'La contraseña debe tener al menos 6 caracteres.'**
  String get errWeakPassword;

  /// No description provided for @errInvalidEmail.
  ///
  /// In es, this message translates to:
  /// **'Revise el correo.'**
  String get errInvalidEmail;

  /// No description provided for @errAlreadyOnboarded.
  ///
  /// In es, this message translates to:
  /// **'Esta cuenta ya está registrada con otro tipo.'**
  String get errAlreadyOnboarded;

  /// No description provided for @errInvalidTransition.
  ///
  /// In es, this message translates to:
  /// **'Este paso ya no está disponible; el estado cambió.'**
  String get errInvalidTransition;

  /// No description provided for @errQuoteExpired.
  ///
  /// In es, this message translates to:
  /// **'La cotización venció.'**
  String get errQuoteExpired;

  /// No description provided for @errRfqClosed.
  ///
  /// In es, this message translates to:
  /// **'La solicitud ya no está abierta.'**
  String get errRfqClosed;

  /// No description provided for @errOrderNotPayable.
  ///
  /// In es, this message translates to:
  /// **'El pedido no admite pagos en este estado.'**
  String get errOrderNotPayable;

  /// No description provided for @errNoPrice.
  ///
  /// In es, this message translates to:
  /// **'El producto no tiene precios cargados.'**
  String get errNoPrice;

  /// No description provided for @errInvalidInput.
  ///
  /// In es, this message translates to:
  /// **'Revise los datos ingresados.'**
  String get errInvalidInput;

  /// No description provided for @errNotFound.
  ///
  /// In es, this message translates to:
  /// **'No encontramos lo que buscaba.'**
  String get errNotFound;

  /// No description provided for @errTranslationUnavailable.
  ///
  /// In es, this message translates to:
  /// **'Traducción no disponible.'**
  String get errTranslationUnavailable;

  /// No description provided for @errUnknown.
  ///
  /// In es, this message translates to:
  /// **'Algo salió mal. Intente de nuevo.'**
  String get errUnknown;

  /// No description provided for @errFileTooLarge.
  ///
  /// In es, this message translates to:
  /// **'El archivo supera 25 MB. Reduzca el tamaño o envíe un PDF más liviano.'**
  String get errFileTooLarge;

  /// No description provided for @errUnsupportedFile.
  ///
  /// In es, this message translates to:
  /// **'Formato no admitido. Use PDF, JPG, PNG o WebP.'**
  String get errUnsupportedFile;

  /// No description provided for @errUploadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo subir el archivo. Reintente.'**
  String get errUploadFailed;

  /// No description provided for @errOrderNotDelivered.
  ///
  /// In es, this message translates to:
  /// **'Solo puede calificar un pedido entregado.'**
  String get errOrderNotDelivered;

  /// No description provided for @errAlreadyReviewed.
  ///
  /// In es, this message translates to:
  /// **'Este pedido ya tiene su calificación.'**
  String get errAlreadyReviewed;

  /// No description provided for @errAlreadyRequested.
  ///
  /// In es, this message translates to:
  /// **'Su solicitud de verificación ya está en curso o la empresa ya está verificada.'**
  String get errAlreadyRequested;

  /// No description provided for @errMissingCompanyDetails.
  ///
  /// In es, this message translates to:
  /// **'Complete la razón social y el número fiscal (en el panel web) antes de solicitar la verificación.'**
  String get errMissingCompanyDetails;

  /// No description provided for @errSamePassword.
  ///
  /// In es, this message translates to:
  /// **'La nueva contraseña debe ser distinta de la actual.'**
  String get errSamePassword;

  /// No description provided for @favTitle.
  ///
  /// In es, this message translates to:
  /// **'Favoritos'**
  String get favTitle;

  /// No description provided for @favAdd.
  ///
  /// In es, this message translates to:
  /// **'Guardar en favoritos'**
  String get favAdd;

  /// No description provided for @favRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar de favoritos'**
  String get favRemove;

  /// No description provided for @favCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 producto guardado} other{{count} productos guardados}}'**
  String favCount(int count);

  /// No description provided for @favEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no tiene favoritos'**
  String get favEmpty;

  /// No description provided for @favEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Toque el marcador en un producto para guardarlo aquí y comparar después.'**
  String get favEmptyBody;

  /// No description provided for @favGoMarket.
  ///
  /// In es, this message translates to:
  /// **'Ir al mercado'**
  String get favGoMarket;

  /// No description provided for @favFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo actualizar sus favoritos.'**
  String get favFailed;

  /// Navlun dökümü: tam 40HC konteynerler + artan hacim parsiyel yük (LCL). Tahmindir; gönderimi firmalar ayarlar.
  ///
  /// In es, this message translates to:
  /// **'{count} × 40HC completo + {cbm} LCL'**
  String bdFreightMixed(int count, String cbm);

  /// Dökümde navlun satırının altındaki not: navlun platform hizmeti değil, alıcı ile tedarikçinin kendi ayarlayacağı gönderim için tahmin (7 Ara 2026). Web ile aynı metin.
  ///
  /// In es, this message translates to:
  /// **'Flete estimado; el envío lo coordinan comprador y proveedor.'**
  String get bdFreightEstimate;

  /// No description provided for @notifTitle.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones'**
  String get notifTitle;

  /// No description provided for @notifBellUnread.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Notificaciones, 1 sin leer} other{Notificaciones, {count} sin leer}}'**
  String notifBellUnread(int count);

  /// No description provided for @notifMarkAll.
  ///
  /// In es, this message translates to:
  /// **'Marcar todas como leídas'**
  String get notifMarkAll;

  /// No description provided for @notifEmpty.
  ///
  /// In es, this message translates to:
  /// **'No tiene notificaciones'**
  String get notifEmpty;

  /// No description provided for @notifEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Aquí verá cotizaciones, cambios de estado de pedidos, pagos y la verificación de su empresa.'**
  String get notifEmptyBody;

  /// No description provided for @notifClose.
  ///
  /// In es, this message translates to:
  /// **'Cerrar notificaciones'**
  String get notifClose;

  /// No description provided for @notifSupplierWord.
  ///
  /// In es, this message translates to:
  /// **'un proveedor'**
  String get notifSupplierWord;

  /// No description provided for @notifBuyerWord.
  ///
  /// In es, this message translates to:
  /// **'un comprador'**
  String get notifBuyerWord;

  /// No description provided for @notifQuoteReceivedTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva cotización de {who}'**
  String notifQuoteReceivedTitle(String who);

  /// No description provided for @notifRfqQuoteTitle.
  ///
  /// In es, this message translates to:
  /// **'{who} cotizó su solicitud'**
  String notifRfqQuoteTitle(String who);

  /// No description provided for @notifQuoteAcceptedTitle.
  ///
  /// In es, this message translates to:
  /// **'{who} aceptó su cotización'**
  String notifQuoteAcceptedTitle(String who);

  /// No description provided for @notifQuoteDeclinedTitle.
  ///
  /// In es, this message translates to:
  /// **'{who} rechazó su cotización'**
  String notifQuoteDeclinedTitle(String who);

  /// No description provided for @notifOrderStatusTitle.
  ///
  /// In es, this message translates to:
  /// **'Pedido {number}: {status}'**
  String notifOrderStatusTitle(String number, String status);

  /// No description provided for @notifOrderStatusNoNumber.
  ///
  /// In es, this message translates to:
  /// **'Su pedido: {status}'**
  String notifOrderStatusNoNumber(String status);

  /// No description provided for @notifOrderUpdated.
  ///
  /// In es, this message translates to:
  /// **'Pedido {number} actualizado'**
  String notifOrderUpdated(String number);

  /// No description provided for @notifOrderUpdatedPlain.
  ///
  /// In es, this message translates to:
  /// **'Su pedido se actualizó'**
  String get notifOrderUpdatedPlain;

  /// No description provided for @notifPaymentReported.
  ///
  /// In es, this message translates to:
  /// **'Pago reportado: {amount}'**
  String notifPaymentReported(String amount);

  /// No description provided for @notifPaymentReportedPlain.
  ///
  /// In es, this message translates to:
  /// **'Pago reportado'**
  String get notifPaymentReportedPlain;

  /// No description provided for @notifPaymentConfirmed.
  ///
  /// In es, this message translates to:
  /// **'Pago confirmado: {amount}'**
  String notifPaymentConfirmed(String amount);

  /// No description provided for @notifPaymentConfirmedPlain.
  ///
  /// In es, this message translates to:
  /// **'Pago confirmado'**
  String get notifPaymentConfirmedPlain;

  /// No description provided for @notifVerificationVerified.
  ///
  /// In es, this message translates to:
  /// **'Su empresa fue verificada'**
  String get notifVerificationVerified;

  /// No description provided for @notifVerificationRejected.
  ///
  /// In es, this message translates to:
  /// **'Verificación rechazada'**
  String get notifVerificationRejected;

  /// No description provided for @notifVerificationPending.
  ///
  /// In es, this message translates to:
  /// **'Verificación en revisión'**
  String get notifVerificationPending;

  /// No description provided for @notifVerificationOther.
  ///
  /// In es, this message translates to:
  /// **'Estado de verificación actualizado'**
  String get notifVerificationOther;

  /// No description provided for @notifUnknownTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva notificación'**
  String get notifUnknownTitle;

  /// No description provided for @notifTotal.
  ///
  /// In es, this message translates to:
  /// **'Total {amount}'**
  String notifTotal(String amount);

  /// No description provided for @notifRfqRef.
  ///
  /// In es, this message translates to:
  /// **'Solicitud: {title}'**
  String notifRfqRef(String title);

  /// No description provided for @notifOrderRef.
  ///
  /// In es, this message translates to:
  /// **'Pedido {number}'**
  String notifOrderRef(String number);

  /// No description provided for @notifNote.
  ///
  /// In es, this message translates to:
  /// **'Nota: {note}'**
  String notifNote(String note);

  /// No description provided for @notifOpenFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo marcar como leída. Intente de nuevo.'**
  String get notifOpenFailed;

  /// No description provided for @orderFlowNeedsYou.
  ///
  /// In es, this message translates to:
  /// **'Requieren su acción'**
  String get orderFlowNeedsYou;

  /// No description provided for @orderFlowOthers.
  ///
  /// In es, this message translates to:
  /// **'Otros pedidos'**
  String get orderFlowOthers;

  /// No description provided for @orderFlowNextSupplier.
  ///
  /// In es, this message translates to:
  /// **'{status, select, confirmed{Envíe la proforma para que el comprador pague el anticipo.} proforma_sent{Esperando el pago del comprador.} payment_reported{El comprador reportó un pago: verifíquelo y confírmelo.} payment_confirmed{Pago confirmado. Inicie la producción.} in_production{En producción. Avise cuando esté listo para embarque.} ready_to_ship{Registre el embarque: buque, BL y documento.} shipped{En tránsito. Marque cuando llegue a aduana.} in_customs{En nacionalización. El comprador confirma la recepción.} delivered{Entregado.} cancelled{Pedido cancelado.} other{}}'**
  String orderFlowNextSupplier(String status);

  /// No description provided for @orderFlowSendProforma.
  ///
  /// In es, this message translates to:
  /// **'Enviar proforma'**
  String get orderFlowSendProforma;

  /// No description provided for @orderFlowConfirmPayment.
  ///
  /// In es, this message translates to:
  /// **'Confirmar pago'**
  String get orderFlowConfirmPayment;

  /// No description provided for @orderFlowStartProduction.
  ///
  /// In es, this message translates to:
  /// **'Iniciar producción'**
  String get orderFlowStartProduction;

  /// No description provided for @orderFlowReadyToShip.
  ///
  /// In es, this message translates to:
  /// **'Listo para embarque'**
  String get orderFlowReadyToShip;

  /// No description provided for @orderFlowMarkShipped.
  ///
  /// In es, this message translates to:
  /// **'Registrar embarque'**
  String get orderFlowMarkShipped;

  /// No description provided for @orderFlowMarkCustoms.
  ///
  /// In es, this message translates to:
  /// **'Llegó a aduana'**
  String get orderFlowMarkCustoms;

  /// No description provided for @orderFlowReportMore.
  ///
  /// In es, this message translates to:
  /// **'Reportar otro pago'**
  String get orderFlowReportMore;

  /// No description provided for @orderFlowReview.
  ///
  /// In es, this message translates to:
  /// **'Calificar al proveedor'**
  String get orderFlowReview;

  /// No description provided for @orderFlowCancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar pedido'**
  String get orderFlowCancel;

  /// No description provided for @orderFlowCancelTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Cancelar el pedido {number}?'**
  String orderFlowCancelTitle(String number);

  /// No description provided for @orderFlowCancelBody.
  ///
  /// In es, this message translates to:
  /// **'Solo es posible antes del embarque. La otra parte verá el motivo.'**
  String get orderFlowCancelBody;

  /// No description provided for @orderFlowCancelReason.
  ///
  /// In es, this message translates to:
  /// **'Motivo (obligatorio)'**
  String get orderFlowCancelReason;

  /// No description provided for @orderFlowCancelReasonRequired.
  ///
  /// In es, this message translates to:
  /// **'Escriba el motivo de la cancelación.'**
  String get orderFlowCancelReasonRequired;

  /// No description provided for @orderFlowCancelledNote.
  ///
  /// In es, this message translates to:
  /// **'Motivo: {note}'**
  String orderFlowCancelledNote(String note);

  /// No description provided for @orderFlowAdvanceBody.
  ///
  /// In es, this message translates to:
  /// **'El pedido pasa a «{status}». La otra parte recibe un aviso.'**
  String orderFlowAdvanceBody(String status);

  /// No description provided for @orderFlowUpdated.
  ///
  /// In es, this message translates to:
  /// **'Pedido actualizado.'**
  String get orderFlowUpdated;

  /// No description provided for @orderFlowNote.
  ///
  /// In es, this message translates to:
  /// **'Nota (opcional)'**
  String get orderFlowNote;

  /// No description provided for @orderFlowDocProforma.
  ///
  /// In es, this message translates to:
  /// **'Proforma (PDF o imagen)'**
  String get orderFlowDocProforma;

  /// No description provided for @orderFlowDocProof.
  ///
  /// In es, this message translates to:
  /// **'Comprobante de pago (opcional)'**
  String get orderFlowDocProof;

  /// No description provided for @orderFlowDocShipping.
  ///
  /// In es, this message translates to:
  /// **'BL o documento de embarque (opcional)'**
  String get orderFlowDocShipping;

  /// No description provided for @orderFlowDocRequired.
  ///
  /// In es, this message translates to:
  /// **'Adjunte la proforma.'**
  String get orderFlowDocRequired;

  /// No description provided for @orderFlowShipRequired.
  ///
  /// In es, this message translates to:
  /// **'Indique buque y número de BL.'**
  String get orderFlowShipRequired;

  /// No description provided for @orderFlowVessel.
  ///
  /// In es, this message translates to:
  /// **'Buque'**
  String get orderFlowVessel;

  /// No description provided for @orderFlowBl.
  ///
  /// In es, this message translates to:
  /// **'Número de BL'**
  String get orderFlowBl;

  /// No description provided for @orderFlowPick.
  ///
  /// In es, this message translates to:
  /// **'Elegir archivo'**
  String get orderFlowPick;

  /// No description provided for @orderFlowReplace.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get orderFlowReplace;

  /// No description provided for @orderFlowFileHint.
  ///
  /// In es, this message translates to:
  /// **'PDF, JPG, PNG o WebP · hasta 25 MB. Las fotos se reducen a 1600 px.'**
  String get orderFlowFileHint;

  /// No description provided for @orderFlowUploading.
  ///
  /// In es, this message translates to:
  /// **'Subiendo… {pct}'**
  String orderFlowUploading(String pct);

  /// No description provided for @orderFlowRetry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get orderFlowRetry;

  /// No description provided for @orderFlowBalance.
  ///
  /// In es, this message translates to:
  /// **'Saldo {amount}'**
  String orderFlowBalance(String amount);

  /// No description provided for @orderFlowConfirmPaymentTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Confirmar el pago de {amount}?'**
  String orderFlowConfirmPaymentTitle(String amount);

  /// No description provided for @orderFlowConfirmPaymentBody.
  ///
  /// In es, this message translates to:
  /// **'Confírmelo solo si el dinero ya está en su cuenta.'**
  String get orderFlowConfirmPaymentBody;

  /// No description provided for @orderFlowPaymentConfirmed.
  ///
  /// In es, this message translates to:
  /// **'Pago confirmado.'**
  String get orderFlowPaymentConfirmed;

  /// No description provided for @orderFlowViewProof.
  ///
  /// In es, this message translates to:
  /// **'Ver comprobante'**
  String get orderFlowViewProof;

  /// No description provided for @orderFlowDocuments.
  ///
  /// In es, this message translates to:
  /// **'Documentos'**
  String get orderFlowDocuments;

  /// No description provided for @orderFlowNoDocuments.
  ///
  /// In es, this message translates to:
  /// **'Sin documentos todavía.'**
  String get orderFlowNoDocuments;

  /// No description provided for @orderFlowDocKind.
  ///
  /// In es, this message translates to:
  /// **'{status, select, proforma_sent{Proforma} payment_reported{Comprobante de pago} shipped{Documento de embarque} other{Documento}}'**
  String orderFlowDocKind(String status);

  /// No description provided for @orderFlowOpen.
  ///
  /// In es, this message translates to:
  /// **'Abrir'**
  String get orderFlowOpen;

  /// No description provided for @orderFlowDocOpenFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir el documento.'**
  String get orderFlowDocOpenFailed;

  /// No description provided for @orderFlowRating.
  ///
  /// In es, this message translates to:
  /// **'Calificación'**
  String get orderFlowRating;

  /// No description provided for @orderFlowRatingRequired.
  ///
  /// In es, this message translates to:
  /// **'Elija de 1 a 5 estrellas.'**
  String get orderFlowRatingRequired;

  /// No description provided for @orderFlowStars.
  ///
  /// In es, this message translates to:
  /// **'{n} de 5'**
  String orderFlowStars(int n);

  /// No description provided for @orderFlowComment.
  ///
  /// In es, this message translates to:
  /// **'Comentario (opcional)'**
  String get orderFlowComment;

  /// No description provided for @orderFlowSendReview.
  ///
  /// In es, this message translates to:
  /// **'Enviar calificación'**
  String get orderFlowSendReview;

  /// No description provided for @orderFlowReviewed.
  ///
  /// In es, this message translates to:
  /// **'Su calificación: {n} de 5'**
  String orderFlowReviewed(int n);

  /// No description provided for @productSampleRequest.
  ///
  /// In es, this message translates to:
  /// **'Solicitar muestra'**
  String get productSampleRequest;

  /// No description provided for @productSampleDraft.
  ///
  /// In es, this message translates to:
  /// **'Quisiera solicitar una muestra de {product}. ¿Cuál es el costo de la muestra y del envío a Venezuela, y en cuánto tiempo llegaría?'**
  String productSampleDraft(String product);

  /// No description provided for @quoteFormTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva cotización'**
  String get quoteFormTitle;

  /// No description provided for @quoteFormSend.
  ///
  /// In es, this message translates to:
  /// **'Enviar cotización'**
  String get quoteFormSend;

  /// No description provided for @quoteFormSent.
  ///
  /// In es, this message translates to:
  /// **'Cotización enviada.'**
  String get quoteFormSent;

  /// No description provided for @quoteFormItems.
  ///
  /// In es, this message translates to:
  /// **'Productos y líneas'**
  String get quoteFormItems;

  /// No description provided for @quoteFormAddLine.
  ///
  /// In es, this message translates to:
  /// **'Agregar línea'**
  String get quoteFormAddLine;

  /// No description provided for @quoteFormFreeLine.
  ///
  /// In es, this message translates to:
  /// **'Línea libre'**
  String get quoteFormFreeLine;

  /// No description provided for @quoteFormRemoveLine.
  ///
  /// In es, this message translates to:
  /// **'Quitar línea'**
  String get quoteFormRemoveLine;

  /// No description provided for @quoteFormUnit.
  ///
  /// In es, this message translates to:
  /// **'Unidad'**
  String get quoteFormUnit;

  /// No description provided for @quoteFormCbm.
  ///
  /// In es, this message translates to:
  /// **'m³'**
  String get quoteFormCbm;

  /// No description provided for @quoteFormNoProducts.
  ///
  /// In es, this message translates to:
  /// **'Aún no tiene productos cargados; use líneas libres.'**
  String get quoteFormNoProducts;

  /// No description provided for @quoteFormUseTier.
  ///
  /// In es, this message translates to:
  /// **'Usar precio de escala {price}'**
  String quoteFormUseTier(String price);

  /// No description provided for @quoteFormBelowMoq.
  ///
  /// In es, this message translates to:
  /// **'Debajo del mínimo ({moq})'**
  String quoteFormBelowMoq(String moq);

  /// No description provided for @quoteFormTerms.
  ///
  /// In es, this message translates to:
  /// **'Condiciones'**
  String get quoteFormTerms;

  /// No description provided for @quoteFormIncoterm.
  ///
  /// In es, this message translates to:
  /// **'Incoterm'**
  String get quoteFormIncoterm;

  /// No description provided for @quoteFormOrigin.
  ///
  /// In es, this message translates to:
  /// **'Puerto de salida'**
  String get quoteFormOrigin;

  /// No description provided for @quoteFormDest.
  ///
  /// In es, this message translates to:
  /// **'Puerto de destino'**
  String get quoteFormDest;

  /// No description provided for @quoteFormFreight.
  ///
  /// In es, this message translates to:
  /// **'Flete marítimo USD'**
  String get quoteFormFreight;

  /// No description provided for @quoteFormLead.
  ///
  /// In es, this message translates to:
  /// **'Producción (días)'**
  String get quoteFormLead;

  /// No description provided for @quoteFormValidDays.
  ///
  /// In es, this message translates to:
  /// **'Válida por (días)'**
  String get quoteFormValidDays;

  /// No description provided for @quoteFormValidUntil.
  ///
  /// In es, this message translates to:
  /// **'hasta el {date}'**
  String quoteFormValidUntil(String date);

  /// No description provided for @quoteFormPayment.
  ///
  /// In es, this message translates to:
  /// **'Forma de pago'**
  String get quoteFormPayment;

  /// No description provided for @quoteFormPaymentOther.
  ///
  /// In es, this message translates to:
  /// **'Escriba la forma de pago'**
  String get quoteFormPaymentOther;

  /// No description provided for @quoteFormPreset.
  ///
  /// In es, this message translates to:
  /// **'{key, select, adv30bl70{30 % de anticipo, 70 % contra copia del BL} adv50{50 % de anticipo, 50 % antes del embarque} adv100{100 % por adelantado} lc{Carta de crédito a la vista} cad{Pago contra documentos (CAD)} other{Otra}}'**
  String quoteFormPreset(String key);

  /// No description provided for @quoteFormNotes.
  ///
  /// In es, this message translates to:
  /// **'Notas para el comprador'**
  String get quoteFormNotes;

  /// No description provided for @quoteFormLinkRfq.
  ///
  /// In es, this message translates to:
  /// **'Solicitud vinculada'**
  String get quoteFormLinkRfq;

  /// No description provided for @quoteFormNoRfq.
  ///
  /// In es, this message translates to:
  /// **'Sin vincular'**
  String get quoteFormNoRfq;

  /// No description provided for @quoteFormRfqAsked.
  ///
  /// In es, this message translates to:
  /// **'Pidió {qty} · {port}'**
  String quoteFormRfqAsked(String qty, String port);

  /// No description provided for @quoteFormFill.
  ///
  /// In es, this message translates to:
  /// **'{pct} de un 40HC'**
  String quoteFormFill(String pct);

  /// No description provided for @quoteFormErrNoItems.
  ///
  /// In es, this message translates to:
  /// **'Agregue al menos una línea.'**
  String get quoteFormErrNoItems;

  /// No description provided for @quoteFormErrLine.
  ///
  /// In es, this message translates to:
  /// **'Revise la línea {line}: descripción, cantidad y precio.'**
  String quoteFormErrLine(int line);

  /// No description provided for @quoteFormErrFreight.
  ///
  /// In es, this message translates to:
  /// **'Indique el flete para CFR/CIF.'**
  String get quoteFormErrFreight;

  /// No description provided for @quoteFormErrDest.
  ///
  /// In es, this message translates to:
  /// **'Elija el puerto de destino.'**
  String get quoteFormErrDest;

  /// No description provided for @quoteFormErrValid.
  ///
  /// In es, this message translates to:
  /// **'La validez no puede ser anterior a hoy.'**
  String get quoteFormErrValid;

  /// No description provided for @quoteFormErrLead.
  ///
  /// In es, this message translates to:
  /// **'Indique los días de producción.'**
  String get quoteFormErrLead;

  /// No description provided for @quoteFormErrPayment.
  ///
  /// In es, this message translates to:
  /// **'Indique la forma de pago.'**
  String get quoteFormErrPayment;

  /// No description provided for @quoteFlowFreight.
  ///
  /// In es, this message translates to:
  /// **'Flete'**
  String get quoteFlowFreight;

  /// No description provided for @quoteFlowWithdraw.
  ///
  /// In es, this message translates to:
  /// **'Retirar cotización'**
  String get quoteFlowWithdraw;

  /// No description provided for @quoteFlowWithdrawTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Retirar la cotización {number}?'**
  String quoteFlowWithdrawTitle(String number);

  /// No description provided for @quoteFlowWithdrawBody.
  ///
  /// In es, this message translates to:
  /// **'El comprador verá que la retiró. Puede enviar otra después.'**
  String get quoteFlowWithdrawBody;

  /// No description provided for @quoteFlowSysWithdrawn.
  ///
  /// In es, this message translates to:
  /// **'Cotización {number} retirada'**
  String quoteFlowSysWithdrawn(String number);

  /// No description provided for @rfqFlowQuote.
  ///
  /// In es, this message translates to:
  /// **'Cotizar'**
  String get rfqFlowQuote;

  /// No description provided for @rfqFlowQuoteAgain.
  ///
  /// In es, this message translates to:
  /// **'Enviar otra cotización'**
  String get rfqFlowQuoteAgain;

  /// No description provided for @rfqFlowQuoted.
  ///
  /// In es, this message translates to:
  /// **'Cotizada'**
  String get rfqFlowQuoted;

  /// No description provided for @rfqFlowQuotedHint.
  ///
  /// In es, this message translates to:
  /// **'Ya envió una cotización a esta solicitud.'**
  String get rfqFlowQuotedHint;

  /// No description provided for @rfqFlowCardTitle.
  ///
  /// In es, this message translates to:
  /// **'Solicitud de cotización'**
  String get rfqFlowCardTitle;

  /// No description provided for @rfqsEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'No hay solicitudes abiertas'**
  String get rfqsEmptyTitle;

  /// No description provided for @rfqFormNumberInvalid.
  ///
  /// In es, this message translates to:
  /// **'Revise los números: coma para decimales (2,5) y punto para miles (1.000).'**
  String get rfqFormNumberInvalid;

  /// No description provided for @rfqStatus.
  ///
  /// In es, this message translates to:
  /// **'{status, select, open{Abierta} awarded{Adjudicada} closed{Cerrada} expired{Vencida} other{{status}}}'**
  String rfqStatus(String status);

  /// No description provided for @errAmountOverBalance.
  ///
  /// In es, this message translates to:
  /// **'El monto supera el saldo pendiente en más de 10 %.'**
  String get errAmountOverBalance;

  /// No description provided for @errFreightNotAllowed.
  ///
  /// In es, this message translates to:
  /// **'Con FOB o EXW el flete lo paga el comprador: no indique flete.'**
  String get errFreightNotAllowed;

  /// No description provided for @errReauthNeeded.
  ///
  /// In es, this message translates to:
  /// **'Por seguridad, cierre sesión y vuelva a entrar; luego cambie la contraseña.'**
  String get errReauthNeeded;

  /// No description provided for @navMyProducts.
  ///
  /// In es, this message translates to:
  /// **'Mis productos'**
  String get navMyProducts;

  /// No description provided for @supplierStatusActive.
  ///
  /// In es, this message translates to:
  /// **'Publicado'**
  String get supplierStatusActive;

  /// No description provided for @supplierStatusPaused.
  ///
  /// In es, this message translates to:
  /// **'Pausado'**
  String get supplierStatusPaused;

  /// No description provided for @supplierStatusDraft.
  ///
  /// In es, this message translates to:
  /// **'Borrador'**
  String get supplierStatusDraft;

  /// No description provided for @supplierOpenWebPanel.
  ///
  /// In es, this message translates to:
  /// **'Abrir panel web'**
  String get supplierOpenWebPanel;

  /// No description provided for @supplierWebPanelProducts.
  ///
  /// In es, this message translates to:
  /// **'Nuevos productos, fotos y textos se cargan desde el panel web.'**
  String get supplierWebPanelProducts;

  /// No description provided for @supplierWebPanelCompany.
  ///
  /// In es, this message translates to:
  /// **'Los datos de la empresa, el logo y la portada se editan desde el panel web.'**
  String get supplierWebPanelCompany;

  /// No description provided for @supplierTierQtyInvalid.
  ///
  /// In es, this message translates to:
  /// **'Cantidad inválida'**
  String get supplierTierQtyInvalid;

  /// No description provided for @supplierTierPriceInvalid.
  ///
  /// In es, this message translates to:
  /// **'Precio inválido'**
  String get supplierTierPriceInvalid;

  /// No description provided for @supplierTierOrderQty.
  ///
  /// In es, this message translates to:
  /// **'La cantidad debe ser mayor que la del tramo anterior'**
  String get supplierTierOrderQty;

  /// No description provided for @supplierTierOrderPrice.
  ///
  /// In es, this message translates to:
  /// **'El precio debe ser menor que el del tramo anterior'**
  String get supplierTierOrderPrice;

  /// No description provided for @supplierTierFirstMoq.
  ///
  /// In es, this message translates to:
  /// **'El primer tramo debe empezar en el pedido mínimo'**
  String get supplierTierFirstMoq;

  /// No description provided for @supplierTierQtyHint.
  ///
  /// In es, this message translates to:
  /// **'Desde ({unit})'**
  String supplierTierQtyHint(String unit);

  /// No description provided for @supplierTierPriceHint.
  ///
  /// In es, this message translates to:
  /// **'USD / unidad'**
  String get supplierTierPriceHint;

  /// No description provided for @supplierTierRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar tramo'**
  String get supplierTierRemove;

  /// No description provided for @supplierMoqLabel.
  ///
  /// In es, this message translates to:
  /// **'Pedido mínimo ({unit})'**
  String supplierMoqLabel(String unit);

  /// No description provided for @supplierMoqInvalid.
  ///
  /// In es, this message translates to:
  /// **'Indique una cantidad mayor que 0'**
  String get supplierMoqInvalid;

  /// No description provided for @supplierLeadTimeLabel.
  ///
  /// In es, this message translates to:
  /// **'Plazo de producción (días)'**
  String get supplierLeadTimeLabel;

  /// No description provided for @supplierLeadTimeInvalid.
  ///
  /// In es, this message translates to:
  /// **'Días enteros entre 0 y 365'**
  String get supplierLeadTimeInvalid;

  /// No description provided for @supplierTiersTitle.
  ///
  /// In es, this message translates to:
  /// **'Precio por cantidad (FOB)'**
  String get supplierTiersTitle;

  /// No description provided for @supplierTiersHint.
  ///
  /// In es, this message translates to:
  /// **'Cantidad creciente, precio decreciente. El primer tramo es el pedido mínimo.'**
  String get supplierTiersHint;

  /// No description provided for @supplierTierQtyCol.
  ///
  /// In es, this message translates to:
  /// **'Desde'**
  String get supplierTierQtyCol;

  /// No description provided for @supplierTierPriceCol.
  ///
  /// In es, this message translates to:
  /// **'FOB USD / unidad'**
  String get supplierTierPriceCol;

  /// No description provided for @supplierTierNeedOne.
  ///
  /// In es, this message translates to:
  /// **'Agregue al menos un tramo de precio'**
  String get supplierTierNeedOne;

  /// No description provided for @supplierTierTooMany.
  ///
  /// In es, this message translates to:
  /// **'Máximo {count} tramos'**
  String supplierTierTooMany(int count);

  /// No description provided for @supplierTierAdd.
  ///
  /// In es, this message translates to:
  /// **'Agregar tramo'**
  String get supplierTierAdd;

  /// No description provided for @supplierTierCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{sin precios} =1{1 tramo} other{{count} tramos}}'**
  String supplierTierCount(int count);

  /// No description provided for @supplierNotSavedKept.
  ///
  /// In es, this message translates to:
  /// **'Sus cambios siguen en el formulario.'**
  String get supplierNotSavedKept;

  /// No description provided for @supplierSaved.
  ///
  /// In es, this message translates to:
  /// **'Guardado'**
  String get supplierSaved;

  /// No description provided for @supplierUnsaved.
  ///
  /// In es, this message translates to:
  /// **'Cambios sin guardar'**
  String get supplierUnsaved;

  /// No description provided for @supplierSaveTerms.
  ///
  /// In es, this message translates to:
  /// **'Guardar precios'**
  String get supplierSaveTerms;

  /// No description provided for @supplierDiscardTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar los cambios?'**
  String get supplierDiscardTitle;

  /// No description provided for @supplierDiscardBody.
  ///
  /// In es, this message translates to:
  /// **'Los precios y plazos editados no se guardaron.'**
  String get supplierDiscardBody;

  /// No description provided for @supplierDiscard.
  ///
  /// In es, this message translates to:
  /// **'Descartar'**
  String get supplierDiscard;

  /// No description provided for @supplierChangedActive.
  ///
  /// In es, this message translates to:
  /// **'Producto publicado: ya aparece en el mercado.'**
  String get supplierChangedActive;

  /// No description provided for @supplierChangedPaused.
  ///
  /// In es, this message translates to:
  /// **'Producto pausado: ya no aparece en el mercado.'**
  String get supplierChangedPaused;

  /// No description provided for @supplierChangedDraft.
  ///
  /// In es, this message translates to:
  /// **'Producto pasado a borrador.'**
  String get supplierChangedDraft;

  /// No description provided for @supplierEditTerms.
  ///
  /// In es, this message translates to:
  /// **'Editar precios y plazos'**
  String get supplierEditTerms;

  /// No description provided for @supplierActionPause.
  ///
  /// In es, this message translates to:
  /// **'Pausar'**
  String get supplierActionPause;

  /// No description provided for @supplierActionPublish.
  ///
  /// In es, this message translates to:
  /// **'Publicar'**
  String get supplierActionPublish;

  /// No description provided for @supplierViewInMarket.
  ///
  /// In es, this message translates to:
  /// **'Ver en el mercado'**
  String get supplierViewInMarket;

  /// No description provided for @supplierSearchHint.
  ///
  /// In es, this message translates to:
  /// **'Buscar por título o código SA'**
  String get supplierSearchHint;

  /// No description provided for @supplierClearSearch.
  ///
  /// In es, this message translates to:
  /// **'Borrar búsqueda'**
  String get supplierClearSearch;

  /// No description provided for @supplierFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get supplierFilterAll;

  /// No description provided for @supplierEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Todavía no tiene productos'**
  String get supplierEmptyTitle;

  /// No description provided for @supplierEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Cargue el primero desde el panel web; aquí podrá publicarlo, pausarlo y ajustar precios.'**
  String get supplierEmptyBody;

  /// No description provided for @supplierEmptyFilter.
  ///
  /// In es, this message translates to:
  /// **'Ningún producto coincide con el filtro'**
  String get supplierEmptyFilter;

  /// No description provided for @supplierCompanyProfile.
  ///
  /// In es, this message translates to:
  /// **'Perfil de empresa'**
  String get supplierCompanyProfile;

  /// No description provided for @supplierWarnNoPrice.
  ///
  /// In es, this message translates to:
  /// **'Sin precios'**
  String get supplierWarnNoPrice;

  /// No description provided for @supplierWarnNoPacking.
  ///
  /// In es, this message translates to:
  /// **'Sin empaque: sin flete'**
  String get supplierWarnNoPacking;

  /// No description provided for @supplierWarnMissingLangs.
  ///
  /// In es, this message translates to:
  /// **'Falta {langs}'**
  String supplierWarnMissingLangs(String langs);

  /// No description provided for @supplierChangeStatus.
  ///
  /// In es, this message translates to:
  /// **'Estado: {status}. Cambiar'**
  String supplierChangeStatus(String status);

  /// No description provided for @supplierColProduct.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get supplierColProduct;

  /// No description provided for @supplierColStatus.
  ///
  /// In es, this message translates to:
  /// **'Estado'**
  String get supplierColStatus;

  /// No description provided for @supplierColMoq.
  ///
  /// In es, this message translates to:
  /// **'Pedido mín.'**
  String get supplierColMoq;

  /// No description provided for @supplierColFob.
  ///
  /// In es, this message translates to:
  /// **'FOB (MOQ → mejor)'**
  String get supplierColFob;

  /// No description provided for @supplierColLead.
  ///
  /// In es, this message translates to:
  /// **'Plazo'**
  String get supplierColLead;

  /// No description provided for @supplierFobPort.
  ///
  /// In es, this message translates to:
  /// **'Puerto de salida'**
  String get supplierFobPort;

  /// No description provided for @supplierHsCode.
  ///
  /// In es, this message translates to:
  /// **'Código SA'**
  String get supplierHsCode;

  /// No description provided for @supplierPacking.
  ///
  /// In es, this message translates to:
  /// **'Empaque (ud/caja · m³)'**
  String get supplierPacking;

  /// No description provided for @supplierUpdated.
  ///
  /// In es, this message translates to:
  /// **'Actualizado'**
  String get supplierUpdated;

  /// No description provided for @supplierOverviewTitle.
  ///
  /// In es, this message translates to:
  /// **'Su catálogo'**
  String get supplierOverviewTitle;

  /// No description provided for @supplierOverviewBody.
  ///
  /// In es, this message translates to:
  /// **'Elija un producto para ajustar pedido mínimo, plazo y precios por cantidad.'**
  String get supplierOverviewBody;

  /// No description provided for @supplierOverviewMissingLangs.
  ///
  /// In es, this message translates to:
  /// **'Con traducción pendiente'**
  String get supplierOverviewMissingLangs;

  /// No description provided for @supplierOverviewKeys.
  ///
  /// In es, this message translates to:
  /// **'Teclado: ↑ ↓ para elegir · clic derecho para más acciones · Esc cierra'**
  String get supplierOverviewKeys;

  /// No description provided for @supplierStorefront.
  ///
  /// In es, this message translates to:
  /// **'Vitrina del proveedor'**
  String get supplierStorefront;

  /// No description provided for @supplierFactExportSince.
  ///
  /// In es, this message translates to:
  /// **'Exporta desde'**
  String get supplierFactExportSince;

  /// No description provided for @supplierFactFounded.
  ///
  /// In es, this message translates to:
  /// **'Fundada'**
  String get supplierFactFounded;

  /// No description provided for @supplierFactEmployees.
  ///
  /// In es, this message translates to:
  /// **'Empleados'**
  String get supplierFactEmployees;

  /// No description provided for @supplierFactPort.
  ///
  /// In es, this message translates to:
  /// **'Puerto principal'**
  String get supplierFactPort;

  /// No description provided for @supplierFactProducts.
  ///
  /// In es, this message translates to:
  /// **'Productos publicados'**
  String get supplierFactProducts;

  /// No description provided for @supplierFactLead.
  ///
  /// In es, this message translates to:
  /// **'Plazo más corto'**
  String get supplierFactLead;

  /// No description provided for @supplierAboutOriginal.
  ///
  /// In es, this message translates to:
  /// **'Texto original en {lang}; sin traducción.'**
  String supplierAboutOriginal(String lang);

  /// No description provided for @supplierContact.
  ///
  /// In es, this message translates to:
  /// **'Contactar'**
  String get supplierContact;

  /// No description provided for @supplierReviewsTitle.
  ///
  /// In es, this message translates to:
  /// **'Evaluaciones'**
  String get supplierReviewsTitle;

  /// No description provided for @supplierReviewsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Solo los compradores con pedido entregado pueden evaluar. Aún no hay evaluaciones.'**
  String get supplierReviewsEmpty;

  /// No description provided for @supplierProductsTitle.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get supplierProductsTitle;

  /// No description provided for @supplierProductsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Este proveedor no tiene productos publicados.'**
  String get supplierProductsEmpty;

  /// No description provided for @supplierPublicSection.
  ///
  /// In es, this message translates to:
  /// **'Datos públicos'**
  String get supplierPublicSection;

  /// No description provided for @supplierPublicHint.
  ///
  /// In es, this message translates to:
  /// **'Se muestran en su vitrina.'**
  String get supplierPublicHint;

  /// No description provided for @supplierFieldName.
  ///
  /// In es, this message translates to:
  /// **'Nombre comercial'**
  String get supplierFieldName;

  /// No description provided for @supplierFieldPlace.
  ///
  /// In es, this message translates to:
  /// **'Ubicación'**
  String get supplierFieldPlace;

  /// No description provided for @supplierFieldCerts.
  ///
  /// In es, this message translates to:
  /// **'Certificados'**
  String get supplierFieldCerts;

  /// No description provided for @supplierFieldWebsite.
  ///
  /// In es, this message translates to:
  /// **'Sitio web'**
  String get supplierFieldWebsite;

  /// No description provided for @supplierFieldAbout.
  ///
  /// In es, this message translates to:
  /// **'Acerca de la empresa'**
  String get supplierFieldAbout;

  /// No description provided for @supplierSeeStorefront.
  ///
  /// In es, this message translates to:
  /// **'Ver mi vitrina'**
  String get supplierSeeStorefront;

  /// No description provided for @supplierPrivateSection.
  ///
  /// In es, this message translates to:
  /// **'Datos fiscales'**
  String get supplierPrivateSection;

  /// No description provided for @supplierPrivateHint.
  ///
  /// In es, this message translates to:
  /// **'No es público: solo lo ven usted y el equipo de verificación.'**
  String get supplierPrivateHint;

  /// No description provided for @supplierFieldLegalName.
  ///
  /// In es, this message translates to:
  /// **'Razón social'**
  String get supplierFieldLegalName;

  /// No description provided for @supplierFieldTaxIdTr.
  ///
  /// In es, this message translates to:
  /// **'Número fiscal (VKN)'**
  String get supplierFieldTaxIdTr;

  /// No description provided for @supplierFieldTaxIdVe.
  ///
  /// In es, this message translates to:
  /// **'RIF'**
  String get supplierFieldTaxIdVe;

  /// No description provided for @supplierFieldAddress.
  ///
  /// In es, this message translates to:
  /// **'Dirección fiscal'**
  String get supplierFieldAddress;

  /// No description provided for @supplierVerifTitle.
  ///
  /// In es, this message translates to:
  /// **'Verificación'**
  String get supplierVerifTitle;

  /// No description provided for @supplierVerifVerified.
  ///
  /// In es, this message translates to:
  /// **'Empresa verificada: su vitrina muestra la insignia.'**
  String get supplierVerifVerified;

  /// No description provided for @supplierVerifPending.
  ///
  /// In es, this message translates to:
  /// **'Solicitud enviada el {date}. El equipo revisa razón social y número fiscal.'**
  String supplierVerifPending(String date);

  /// No description provided for @supplierVerifRejected.
  ///
  /// In es, this message translates to:
  /// **'La verificación fue rechazada. Corrija los datos y vuelva a solicitarla.'**
  String get supplierVerifRejected;

  /// No description provided for @supplierVerifNone.
  ///
  /// In es, this message translates to:
  /// **'Sin verificar. Los compradores ven la insignia de verificación en su vitrina y productos.'**
  String get supplierVerifNone;

  /// No description provided for @supplierVerifAdminNote.
  ///
  /// In es, this message translates to:
  /// **'Motivo: {note}'**
  String supplierVerifAdminNote(String note);

  /// No description provided for @supplierVerifNoteLabel.
  ///
  /// In es, this message translates to:
  /// **'Nota para el equipo (opcional)'**
  String get supplierVerifNoteLabel;

  /// No description provided for @supplierVerifNoteHint.
  ///
  /// In es, this message translates to:
  /// **'Ej.: registro mercantil adjunto por correo'**
  String get supplierVerifNoteHint;

  /// No description provided for @supplierVerifRequest.
  ///
  /// In es, this message translates to:
  /// **'Solicitar verificación'**
  String get supplierVerifRequest;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'es', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'es':
      return L10nEs();
    case 'tr':
      return L10nTr();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
