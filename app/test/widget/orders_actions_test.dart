import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/features/orders/doc_picker.dart';
import 'package:trato/features/orders/order_actions.dart';

import '../helpers.dart';

Order _order(OrderStatus s, {List<Payment> payments = const [], double paid = 0, OrderReview? review}) => Order(
  id: 'o',
  number: 'TRT-26-000001',
  quoteId: 'q',
  conversationId: 'c',
  supplier: SupplierSummary.fromJson(const {'id': 's', 'name': 'S', 'slug': 's'}),
  status: s,
  totalUsd: 1000,
  paidUsd: paid,
  createdAt: DateTime(2026, 12, 1),
  updatedAt: DateTime(2026, 12, 1),
  quote: Quote.fromJson({
    'id': 'q-000000',
    'conversation_id': 'c',
    'status': 'accepted',
    'incoterm': 'FOB',
    'origin_port': 'TRMER',
    'lead_time_days': 10,
    'valid_until': '2026-12-31',
    'total_usd': 1000,
    'total_cbm': 1,
    'created_at': '2026-12-01T10:00:00',
  }),
  payments: payments,
  review: review,
);

Payment _pay({bool confirmed = false}) => Payment(
  id: 'p',
  method: PaymentMethod.zelle,
  amountUsd: 300,
  reference: 'r',
  reportedAt: DateTime(2026, 12, 2),
  confirmedAt: confirmed ? DateTime(2026, 12, 3) : null,
);

void main() {
  group('role göre görünen eylemler (web flow.ts ile aynı tablo)', () {
    List<OrderAction> sup(Order o) => orderActionsFor(supplier: true, order: o);
    List<OrderAction> buy(Order o) => orderActionsFor(supplier: false, order: o);

    test('tedarikçi', () {
      expect(sup(_order(OrderStatus.confirmed)), [OrderAction.sendProforma, OrderAction.cancel]);
      expect(sup(_order(OrderStatus.proformaSent)), [OrderAction.cancel]);
      expect(sup(_order(OrderStatus.paymentReported, payments: [_pay()])), [
        OrderAction.confirmPayment,
        OrderAction.cancel,
      ]);
      expect(sup(_order(OrderStatus.paymentConfirmed, payments: [_pay(confirmed: true)], paid: 300)), [
        OrderAction.startProduction,
        OrderAction.cancel,
      ]);
      expect(sup(_order(OrderStatus.inProduction)), [OrderAction.readyToShip, OrderAction.cancel]);
      expect(sup(_order(OrderStatus.readyToShip)), [OrderAction.markShipped, OrderAction.cancel]);
      expect(sup(_order(OrderStatus.shipped)), [OrderAction.markCustoms]);
      expect(sup(_order(OrderStatus.inCustoms)), isEmpty);
      expect(sup(_order(OrderStatus.delivered)), isEmpty);
      expect(sup(_order(OrderStatus.cancelled, payments: [_pay()])), isEmpty);
    });

    test('alıcı', () {
      expect(buy(_order(OrderStatus.confirmed)), [OrderAction.cancel]);
      expect(buy(_order(OrderStatus.proformaSent)), [OrderAction.reportPayment, OrderAction.cancel]);
      expect(buy(_order(OrderStatus.paymentReported, payments: [_pay()])), [
        OrderAction.reportMorePayment,
        OrderAction.cancel,
      ]);
      expect(buy(_order(OrderStatus.inProduction, paid: 1000)), [OrderAction.cancel], reason: 'saldo yok');
      expect(buy(_order(OrderStatus.shipped, paid: 1000)), [OrderAction.confirmDelivery]);
      expect(buy(_order(OrderStatus.inCustoms, paid: 1000)), [OrderAction.confirmDelivery]);
      expect(buy(_order(OrderStatus.delivered, paid: 1000)), [OrderAction.review]);
      expect(
        buy(
          _order(
            OrderStatus.delivered,
            review: OrderReview(rating: 5, comment: '', createdAt: DateTime(2026)),
          ),
        ),
        isEmpty,
      );
    });

    test('eylem bekleyen siparişler', () {
      expect(needsMyAction(supplier: true, order: _order(OrderStatus.proformaSent)), isFalse);
      expect(needsMyAction(supplier: true, order: _order(OrderStatus.paymentReported, payments: [_pay()])), isTrue);
      expect(needsMyAction(supplier: false, order: _order(OrderStatus.proformaSent)), isTrue);
      expect(needsMyAction(supplier: false, order: _order(OrderStatus.inProduction)), isFalse);
    });
  });

  testWidgets('tedarikçi: sipariş detayında yalnız tedarikçi eylemleri; ödeme onayı → durum değişir', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/pedidos/o-130', auth: AuthStart.supplier);
    try {
      expect(find.text('Requieren su acción · 2'), findsOneWidget);
      expect(find.text('Distribuidora Los Llanos'), findsWidgets);
      expect(find.byKey(const ValueKey('order-action-confirmPayment')), findsOneWidget);
      expect(find.byKey(const ValueKey('order-action-reportPayment')), findsNothing);
      expect(find.byKey(const ValueKey('order-action-confirmDelivery')), findsNothing);
      expect(find.text('Ver comprobante'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('order-action-confirmPayment')));
      await settle(tester);
      expect(find.text('¿Confirmar el pago de \$2961,00?'.replaceAll('2961', '2.961')), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Confirmar pago')));
      await settle(tester);
      expect(find.text('Pago confirmado'), findsWidgets);
      expect(find.byKey(const ValueKey('order-action-startProduction')), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('alıcı: proforma_sent → ödeme bildir (dekont yüklenir, ilerleme) → Pago reportado', (tester) async {
    DocPicker.override = () async => (Uint8List.fromList('%PDF-1.4 test'.codeUnits), 'comprobante.pdf');
    final app = await pumpApp(tester, form: Device.phone, location: '/pedidos/o-121');
    try {
      expect(find.byKey(const ValueKey('order-action-reportPayment')), findsOneWidget);
      expect(find.byKey(const ValueKey('order-action-confirmPayment')), findsNothing);
      expect(find.byKey(const ValueKey('order-action-sendProforma')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('order-action-reportPayment')));
      await settle(tester);
      // İlk yükleme bağlantı hatasıyla düşer → net hata + Reintentar.
      app.backend.debugFailNextUpload = 'offline';
      await tester.tap(find.text('Elegir archivo'));
      await settle(tester);
      expect(find.text('Sin conexión. Se reintentará al reconectar.'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await settle(tester);
      expect(find.textContaining('comprobante.pdf'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);

      final sheet = find.byType(BottomSheet);
      await tester.enterText(find.descendant(of: sheet, matching: find.byType(TextField)).at(1), 'ZL-77');
      await tester.tap(find.descendant(of: sheet, matching: find.text('Reportar pago')).last);
      await settle(tester);
      expect(find.text('Pago reportado'), findsWidgets);
      expect(find.byKey(const ValueKey('order-action-reportPayment')), findsNothing);
    } finally {
      DocPicker.override = null;
      resetPlatform();
    }
  });
}
