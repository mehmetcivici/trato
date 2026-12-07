/// Şemadaki Postgres enum'larının birebir karşılıkları. `wire` değeri
/// veritabanındaki yazımdır; Dart adı yalnız kod içindir.
library;

T _byWire<T extends Enum>(List<T> values, String wire, String Function(T) w) =>
    values.firstWhere((v) => w(v) == wire, orElse: () => throw ArgumentError('Bilinmeyen değer: $wire'));

enum AccountRole {
  buyer('buyer'),
  supplier('supplier'),
  admin('admin');

  const AccountRole(this.wire);
  final String wire;
  static AccountRole parse(String s) => _byWire(values, s, (v) => v.wire);
}

enum Verification {
  none('none'),
  pending('pending'),
  verified('verified'),
  rejected('rejected');

  const Verification(this.wire);
  final String wire;
  static Verification parse(String? s) => s == null ? none : _byWire(values, s, (v) => v.wire);
}

enum RfqStatus {
  open('open'),
  awarded('awarded'),
  closed('closed'),
  expired('expired');

  const RfqStatus(this.wire);
  final String wire;
  static RfqStatus parse(String s) => _byWire(values, s, (v) => v.wire);
}

enum MessageKind {
  text('text'),
  image('image'),
  file('file'),
  product('product'),
  rfq('rfq'),
  quote('quote'),
  system('system');

  const MessageKind(this.wire);
  final String wire;
  static MessageKind parse(String s) => _byWire(values, s, (v) => v.wire);
}

enum QuoteStatus {
  sent('sent'),
  accepted('accepted'),
  declined('declined'),
  withdrawn('withdrawn'),
  expired('expired');

  const QuoteStatus(this.wire);
  final String wire;
  static QuoteStatus parse(String s) => _byWire(values, s, (v) => v.wire);
}

enum Incoterm {
  exw('EXW'),
  fob('FOB'),
  cfr('CFR'),
  cif('CIF');

  const Incoterm(this.wire);
  final String wire;
  static Incoterm parse(String s) => _byWire(values, s, (v) => v.wire);
}

/// Sipariş durumları, çizelgedeki sırayla. `cancelled` çizelge dışıdır.
enum OrderStatus {
  confirmed('confirmed'),
  proformaSent('proforma_sent'),
  paymentReported('payment_reported'),
  paymentConfirmed('payment_confirmed'),
  inProduction('in_production'),
  readyToShip('ready_to_ship'),
  shipped('shipped'),
  inCustoms('in_customs'),
  delivered('delivered'),
  cancelled('cancelled');

  const OrderStatus(this.wire);
  final String wire;
  static OrderStatus parse(String s) => _byWire(values, s, (v) => v.wire);

  /// Çizelgede gösterilen duraklar.
  static const List<OrderStatus> timeline = [
    confirmed,
    proformaSent,
    paymentReported,
    paymentConfirmed,
    inProduction,
    readyToShip,
    shipped,
    inCustoms,
    delivered,
  ];

  int get step => timeline.indexOf(this);
}

enum PaymentMethod {
  zelle('zelle'),
  usdt('usdt'),
  wire_('wire'),
  cashUsd('cash_usd'),
  other('other');

  const PaymentMethod(this.wire);
  final String wire;
  static PaymentMethod parse(String s) => _byWire(values, s, (v) => v.wire);
}

/// Yalnız istemcide: mesajın gönderim durumu (çevrimdışı kuyruk).
enum Delivery { sent, queued, sending, failed }
