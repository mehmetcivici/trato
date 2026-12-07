@Tags(['integration'])
library;

// Teklif → sipariş → ödeme → sevkiyat → teslim → değerlendirme: gerçek yerel
// Supabase'e (593xx) karşı uçtan uca, iki ayrı oturumla (alıcı + tedarikçi).
//
//   flutter test test/integration/orders_flow_integration_test.dart --tags integration --dart-define=INTEGRATION=true
//
// Her adımda durum/tutar/olay kaydı ve KARŞI TARAFTA Realtime ile gelen güncelleme
// doğrulanır (karşı tarafın deposu hiçbir yazma yapmaz; akışı yalnız Realtime tazeler).
// Benzersiz kullanıcılar açılır; demo verisine yazılmaz. Talep testin içinde kabul
// edilince `awarded` olur ve açık panodan düşer. `supabase db reset` çalıştırılmaz.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/data/supabase/supabase_backend.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/features/orders/doc_picker.dart';

const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:59321');
const _key = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH',
);
const _enabled = bool.fromEnvironment('INTEGRATION');

final _run = 'o${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
final _backends = <SupabaseBackend>[];
late JsonCache _cache;
bool _up = false;

Future<SupabaseBackend> _newUser(AccountRole role, String name) async {
  final b = SupabaseBackend(
    client: SupabaseClient(
      _url,
      _key,
      authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    ),
    cache: _cache,
    outboxStore: MemoryOutboxStore(),
    webBaseUrl: 'http://127.0.0.1:9',
    timeout: const Duration(seconds: 20),
  );
  _backends.add(b);
  await b.signUp(email: 'it-$_run-${role.wire}@trato.test', password: 'Prueba2026!');
  await b.completeOnboarding(
    role: role,
    fullName: '$name $_run',
    companyName: '$name IT $_run',
    region: role == AccountRole.buyer ? 'Lara' : 'Mersin',
    city: role == AccountRole.buyer ? 'Barquisimeto' : 'Tarsus',
    locale: role == AccountRole.buyer ? 'es' : 'tr',
  );
  return b;
}

/// Akışta koşul sağlanana kadar bekler (Realtime gecikmesi dahil).
Future<T> _until<T>(Stream<T> s, bool Function(T) ok, {int seconds = 20}) =>
    s.firstWhere(ok).timeout(Duration(seconds: seconds));

Matcher _code(String code) => throwsA(isA<RepoException>().having((e) => e.code, 'code', code));

void _skip() => markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    _cache = JsonCache(await SharedPreferences.getInstance());
    if (!_enabled) return;
    try {
      final s = await Socket.connect('127.0.0.1', Uri.parse(_url).port, timeout: const Duration(seconds: 2));
      s.destroy();
      _up = true;
    } catch (_) {}
  });

  tearDownAll(() async {
    for (final b in _backends) {
      await b.dispose();
    }
  });

  late SupabaseBackend buyer;
  late SupabaseBackend supplier;
  late String productId;
  late String rfqId;
  late String conv;
  late String quoteId;
  late String orderId;
  late double total;
  final log = <String>[];

  test('1 · kullanıcılar + tedarikçiye test ürünü (taslak, iki kademe)', () async {
    if (!_up) return _skip();
    buyer = await _newUser(AccountRole.buyer, 'Comprador');
    supplier = await _newUser(AccountRole.supplier, 'Proveedor');
    final cat = await supplier.client.from('categories').select('id').limit(1).single();
    final p = await supplier.client
        .from('products')
        .insert({
          'company_id': supplier.context.account!.companyId,
          'category_id': cat['id'],
          'slug': 'it-termo-$_run',
          'title': {'es': 'Termo IT $_run', 'tr': 'Termos IT $_run'},
          'unit': 'pcs',
          'moq': 500,
          'fob_port': 'TRMER',
          'lead_time_days': 21,
          'units_per_carton': 24,
          'carton_cbm': 0.085,
          'status': 'draft', // pazarda görünmez
        })
        .select('id')
        .single();
    productId = p['id'] as String;
    await supplier.client.from('price_tiers').insert([
      {'product_id': productId, 'min_qty': 500, 'unit_price_usd': 4.10},
      {'product_id': productId, 'min_qty': 1000, 'unit_price_usd': 3.85},
    ]);
    final mine = await supplier.quotableProducts();
    final qp = mine.singleWhere((x) => x.id == productId);
    expect(qp.priceFor(1200), 3.85, reason: 'kademe: 1.200 ≥ 1.000');
    expect(qp.priceFor(600), 4.10);
    expect(qp.cbmFor(1200), closeTo(4.25, 1e-9), reason: 'ceil(1200/24)=50 koli × 0,085');
    log.add('kullanıcılar + ürün');
  });

  test('2 · alıcı talep açar → tedarikçi talepten konuşma açar (kind=rfq, tekrar çağrı aynı konuşma)', () async {
    if (!_up) return _skip();
    final r = await buyer.create(
      title: 'Termo 1 L IT $_run',
      details: 'Prueba de integración',
      qty: 1200,
      unit: 'pcs',
      destPort: 'VEPBL',
    );
    rfqId = r.id;
    final board = await _until(supplier.watchRfqBoard(), (f) => !f.fromCache && f.value.any((x) => x.id == rfqId));
    expect(board.value.firstWhere((x) => x.id == rfqId).quotedByMe, isFalse);

    conv = await supplier.startConversationFromRfq(rfqId, lang: 'tr');
    expect(await supplier.startConversationFromRfq(rfqId, lang: 'tr'), conv);
    final msgs = await supplier.watchMessages(conv).first;
    expect(msgs.where((m) => m.kind == MessageKind.rfq && m.rfqId == rfqId), hasLength(1));
    final asSeen = await supplier.rfqById(rfqId);
    expect(asSeen?.title, contains('IT $_run'), reason: 'karşı taraf talebi okuyabilir');
    expect((await supplier.openRfqsForConversation(conv)).map((x) => x.id), contains(rfqId));
    log.add('talep → konuşma');
  });

  test('3 · teklif gönder (ürün + serbest kalem, CFR, talebe bağlı) → alıcıya Realtime', () async {
    if (!_up) return _skip();
    final buyerMsgs = buyer.watchMessages(conv).asBroadcastStream();
    await buyerMsgs.first;

    final draft = QuoteDraft(
      incoterm: Incoterm.cfr,
      originPort: 'TRMER',
      destPort: 'VEPBL',
      leadTimeDays: 21,
      validUntil: DateTime.now().add(const Duration(days: 14)),
      paymentTerms: '30 % de anticipo, 70 % contra copia del BL',
      freightUsd: 500,
      rfqId: rfqId,
      items: [
        QuoteDraftItem(productId: productId, description: 'Termo IT', qty: 1200, unit: 'pcs', unitPriceUsd: 3.85),
        const QuoteDraftItem(description: 'Caja exhibidora', qty: 100, unit: 'pcs', unitPriceUsd: 1.6, cbm: 1.5),
      ],
    );
    total = draft.totalUsd;
    expect(total, 4620 + 160 + 500);
    quoteId = await supplier.sendQuote(conv, draft);

    final got = await _until(buyerMsgs, (l) => l.any((m) => m.kind == MessageKind.quote && m.quoteId == quoteId));
    expect(got.where((m) => m.quoteId == quoteId && m.kind == MessageKind.quote), hasLength(1));
    final q = await buyer.watchQuote(quoteId).first;
    expect(q.status, QuoteStatus.sent);
    expect(q.totalUsd, total, reason: 'Σ round(qty×fiyat) + navlun = istemci hesabı');
    expect(q.totalCbm, closeTo(4.25 + 1.5, 1e-6), reason: 'ürün m³ sunucuda paketlemeden');
    expect(q.rfqId, rfqId);

    final board = await _until(
      supplier.watchRfqBoard(),
      (f) => !f.fromCache && f.value.any((x) => x.id == rfqId && x.quotedByMe),
    );
    expect(board.value.firstWhere((x) => x.id == rfqId).quoteCount, 1);
    log.add('teklif $total USD');
  });

  test('4 · yetki/geçersiz eylem kodları', () async {
    if (!_up) return _skip();
    await expectLater(buyer.withdrawQuote(quoteId), _code('not_supplier'));
    await expectLater(
      supplier.sendQuote(
        conv,
        QuoteDraft(
          incoterm: Incoterm.fob,
          originPort: 'TRMER',
          leadTimeDays: 10,
          validUntil: DateTime.now().subtract(const Duration(days: 2)),
          paymentTerms: 'x',
          items: const [QuoteDraftItem(description: 'x', qty: 1, unit: 'pcs', unitPriceUsd: 1)],
        ),
      ),
      _code('invalid_valid_until'),
    );
  });

  test('5 · alıcı kabul eder → sipariş confirmed; tedarikçide Realtime; geçersiz geçişler', () async {
    if (!_up) return _skip();
    final supplierOrders = supplier.watchOrders().asBroadcastStream();
    await supplierOrders.first;
    orderId = (await buyer.respondQuote(quoteId, accept: true))!;
    final list = await _until(supplierOrders, (l) => l.any((o) => o.id == orderId));
    final o = list.firstWhere((o) => o.id == orderId);
    expect(o.status, OrderStatus.confirmed);
    expect(o.totalUsd, total);
    expect(o.buyer?.name, contains('Comprador IT'));

    await expectLater(supplier.advanceOrder(orderId, OrderStatus.inProduction), _code('invalid_transition'));
    await expectLater(buyer.advanceOrder(orderId, OrderStatus.proformaSent), _code('invalid_transition'));
    await expectLater(buyer.advanceOrder(orderId, OrderStatus.delivered), _code('invalid_transition'));
    await expectLater(
      buyer.reportPaymentWithProof(orderId: orderId, method: PaymentMethod.zelle, amountUsd: 10, reference: 'x'),
      _code('order_not_payable'),
    );
    final board = await _until(buyer.watchRfqBoard(), (f) => !f.fromCache);
    expect(board.value.any((x) => x.id == rfqId), isFalse, reason: 'kabul → talep awarded, panodan düştü');
    log.add('sipariş ${o.number}');
  });

  test('6 · proforma: PDF yükle (ilerleme) → proforma_sent; alıcıda Realtime; imzalı adres açılır', () async {
    if (!_up) return _skip();
    final buyerOrder = buyer.watchOrder(orderId).asBroadcastStream();
    await buyerOrder.first;
    final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n'));
    final progress = <double>[];
    final path = await supplier.uploadOrderDoc(
      orderId,
      UploadFile(bytes: pdf, name: 'Proforma PI-$_run.pdf', mime: 'application/pdf'),
      onProgress: progress.add,
    );
    expect(path, startsWith('$orderId/'));
    expect(progress.last, 1.0);
    await supplier.advanceOrder(orderId, OrderStatus.proformaSent, note: 'PI-$_run', attachmentPath: path);

    final o = await _until(buyerOrder, (o) => o.status == OrderStatus.proformaSent);
    expect(o.events.last.attachmentPath, path);
    expect(o.events.last.note, 'PI-$_run');
    final url = await buyer.orderDocUrl(path);
    final http = HttpClient();
    final res = await (await http.getUrl(url)).close();
    final body = await res.fold<List<int>>([], (a, b) => a..addAll(b));
    http.close();
    expect(res.statusCode, 200);
    expect(body, pdf);
    log.add('proforma');
  });

  test('7 · ödeme bildirimi: dekont (2000 px foto → ≤1600 px JPEG) → payment_reported; tedarikçide Realtime', () async {
    if (!_up) return _skip();
    final supplierOrder = supplier.watchOrder(orderId).asBroadcastStream();
    await supplierOrder.first;
    final photo = Uint8List.fromList(img.encodePng(img.Image(width: 2000, height: 1200)));
    final prepared = await prepareDoc(photo, 'comprobante zelle.png');
    expect(prepared.mime, 'image/jpeg');
    final dec = img.decodeJpg(prepared.bytes)!;
    expect(dec.width, 1600);
    expect(dec.height, 960);
    final proof = await buyer.uploadOrderDoc(orderId, prepared);
    final amount = (total * 0.3 * 100).round() / 100;
    await buyer.reportPaymentWithProof(
      orderId: orderId,
      method: PaymentMethod.zelle,
      amountUsd: amount,
      reference: 'ZL-$_run',
      proofPath: proof,
    );
    final o = await _until(supplierOrder, (o) => o.status == OrderStatus.paymentReported);
    expect(o.pendingPayments.single.amountUsd, amount);
    expect(o.pendingPayments.single.proofPath, proof);
    expect(o.paidUsd, 0);
    log.add('ödeme bildirildi $amount');
  });

  test(
    '8 · tedarikçi ödemeyi onaylar → payment_confirmed, paid_usd; alıcıda Realtime; ikinci onay reddedilir',
    () async {
      if (!_up) return _skip();
      final buyerOrder = buyer.watchOrder(orderId).asBroadcastStream();
      await buyerOrder.first;
      final pay = (await supplier.watchOrder(orderId).first).pendingPayments.single;
      await supplier.confirmPayment(pay.id);
      final o = await _until(buyerOrder, (o) => o.status == OrderStatus.paymentConfirmed);
      expect(o.paidUsd, pay.amountUsd);
      expect(o.balanceUsd, closeTo(total - pay.amountUsd, 0.001));
      expect(o.pendingPayments, isEmpty);
      await expectLater(supplier.confirmPayment(pay.id), _code('payment_already_confirmed'));
      log.add('ödeme onaylandı');
    },
  );

  test('9 · üretim → hazır → yüklendi (gemi + BL + belge) → gümrükte; her adım alıcıda Realtime', () async {
    if (!_up) return _skip();
    final buyerOrder = buyer.watchOrder(orderId).asBroadcastStream();
    await buyerOrder.first;
    // Başka siparişin klasörü reddedilir (geçiş geçerli, ek yolu değil).
    await expectLater(
      supplier.advanceOrder(
        orderId,
        OrderStatus.inProduction,
        attachmentPath: '00000000-0000-0000-0000-000000000000/x.pdf',
      ),
      _code('invalid_attachment'),
    );
    await supplier.advanceOrder(orderId, OrderStatus.inProduction, note: 'Lote IT');
    await _until(buyerOrder, (o) => o.status == OrderStatus.inProduction);
    await supplier.advanceOrder(orderId, OrderStatus.readyToShip);
    await _until(buyerOrder, (o) => o.status == OrderStatus.readyToShip);
    final bl = await supplier.uploadOrderDoc(
      orderId,
      UploadFile(bytes: Uint8List.fromList(utf8.encode('%PDF-1.4\n%%EOF\n')), name: 'BL.pdf', mime: 'application/pdf'),
    );
    await supplier.advanceOrder(
      orderId,
      OrderStatus.shipped,
      attachmentPath: bl,
      vessel: 'MV Prueba $_run',
      blNumber: 'BL-$_run',
    );
    final shipped = await _until(buyerOrder, (o) => o.status == OrderStatus.shipped);
    expect(shipped.vessel, 'MV Prueba $_run');
    expect(shipped.blNumber, 'BL-$_run');
    // Yüklemeden sonra iptal yok.
    await expectLater(buyer.advanceOrder(orderId, OrderStatus.cancelled, note: 'x'), _code('invalid_transition'));
    await supplier.advanceOrder(orderId, OrderStatus.inCustoms);
    await _until(buyerOrder, (o) => o.status == OrderStatus.inCustoms);
    log.add('sevkiyat');
  });

  test('10 · alıcı teslim aldı → delivered (tedarikçide Realtime) → değerlendirme; olay kaydı tam', () async {
    if (!_up) return _skip();
    final supplierOrder = supplier.watchOrder(orderId).asBroadcastStream();
    await supplierOrder.first;
    await expectLater(buyer.submitReview(orderId, rating: 5), _code('order_not_delivered'));
    await buyer.advanceOrder(orderId, OrderStatus.delivered);
    await _until(supplierOrder, (o) => o.status == OrderStatus.delivered);
    await expectLater(buyer.submitReview(orderId, rating: 9), _code('invalid_rating'));
    await buyer.submitReview(orderId, rating: 5, comment: 'Todo bien ($_run)');
    final o = await buyer.watchOrder(orderId).first;
    expect(o.review?.rating, 5);
    await expectLater(buyer.submitReview(orderId, rating: 4), _code('already_reviewed'));
    expect(o.events.map((e) => e.status), OrderStatus.timeline, reason: 'confirmed … delivered, her durumda bir olay');
    log.add('teslim + değerlendirme');
  });

  test('11 · iptal akışı: ikinci teklif → kabul → alıcı notla iptal → tedarikçide Realtime; sonra geçiş yok', () async {
    if (!_up) return _skip();
    final q2 = await supplier.sendQuote(
      conv,
      QuoteDraft(
        incoterm: Incoterm.fob,
        originPort: 'TRMER',
        leadTimeDays: 10,
        validUntil: DateTime.now().add(const Duration(days: 5)),
        paymentTerms: '100 % por adelantado',
        items: const [QuoteDraftItem(description: 'Muestras', qty: 10, unit: 'pcs', unitPriceUsd: 5)],
      ),
    );
    final o2 = (await buyer.respondQuote(q2, accept: true))!;
    final supplierOrder = supplier.watchOrder(o2).asBroadcastStream();
    await supplierOrder.first;
    await buyer.advanceOrder(o2, OrderStatus.cancelled, note: 'Cambio de plan');
    final o = await _until(supplierOrder, (o) => o.status == OrderStatus.cancelled);
    expect(o.events.last.note, 'Cambio de plan');
    await expectLater(supplier.advanceOrder(o2, OrderStatus.proformaSent), _code('invalid_transition'));
    log.add('iptal');
    // ignore: avoid_print
    print('akış: ${log.join(' → ')}');
  });
}
