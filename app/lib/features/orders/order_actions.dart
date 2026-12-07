import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/breakpoints.dart';
import '../../data/repositories.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/dialog.dart';
import '../../ui/field.dart';
import '../../ui/icons.dart';
import '../../ui/pressable.dart';
import '../quotes/quote_form_model.dart' show parseNum, toInput;
import 'doc_picker.dart';

// ───────────────────────── Hangi eylem görünür (yalnız gösterim) ─────────────────────────
// Kural ve yetki veritabanında (advance_order, report_payment, confirm_payment,
// submit_review); geçersiz çağrı `invalid_transition` / `order_not_payable` döner
// ve arayüz ARB'den çevirir. Web `components/orders/flow.ts` ile aynı tablo.

const Map<OrderStatus, OrderStatus> supplierNextStep = {
  OrderStatus.confirmed: OrderStatus.proformaSent,
  OrderStatus.paymentConfirmed: OrderStatus.inProduction,
  OrderStatus.inProduction: OrderStatus.readyToShip,
  OrderStatus.readyToShip: OrderStatus.shipped,
  OrderStatus.shipped: OrderStatus.inCustoms,
};

const Set<OrderStatus> cancellableStatuses = {
  OrderStatus.confirmed,
  OrderStatus.proformaSent,
  OrderStatus.paymentReported,
  OrderStatus.paymentConfirmed,
  OrderStatus.inProduction,
  OrderStatus.readyToShip,
};

const Set<OrderStatus> _payMore = {
  OrderStatus.paymentReported,
  OrderStatus.paymentConfirmed,
  OrderStatus.inProduction,
  OrderStatus.readyToShip,
};

enum OrderAction {
  sendProforma,
  confirmPayment,
  startProduction,
  readyToShip,
  markShipped,
  markCustoms,
  reportPayment,
  reportMorePayment,
  confirmDelivery,
  review,
  cancel,
}

/// Role ve duruma göre görünen eylemler; ilk öge birincil eylemdir.
List<OrderAction> orderActionsFor({required bool supplier, required Order order}) {
  final s = order.status;
  final out = <OrderAction>[];
  if (supplier) {
    if (order.pendingPayments.isNotEmpty && s != OrderStatus.cancelled) out.add(OrderAction.confirmPayment);
    switch (supplierNextStep[s]) {
      case OrderStatus.proformaSent:
        out.add(OrderAction.sendProforma);
      case OrderStatus.inProduction:
        out.add(OrderAction.startProduction);
      case OrderStatus.readyToShip:
        out.add(OrderAction.readyToShip);
      case OrderStatus.shipped:
        out.add(OrderAction.markShipped);
      case OrderStatus.inCustoms:
        out.add(OrderAction.markCustoms);
      default:
        break;
    }
  } else {
    if (s == OrderStatus.proformaSent) out.add(OrderAction.reportPayment);
    if (s == OrderStatus.shipped || s == OrderStatus.inCustoms) out.add(OrderAction.confirmDelivery);
    if (s == OrderStatus.delivered && order.review == null) out.add(OrderAction.review);
    if (_payMore.contains(s) && order.balanceUsd > 0) out.add(OrderAction.reportMorePayment);
  }
  if (cancellableStatuses.contains(s)) out.add(OrderAction.cancel);
  return out;
}

/// Liste: sıradaki adım sizde mi? (ek ödeme ve iptal "eylem bekliyor" sayılmaz)
bool needsMyAction({required bool supplier, required Order order}) {
  final s = order.status;
  if (supplier) {
    return supplierNextStep.containsKey(s) || (order.pendingPayments.isNotEmpty && s != OrderStatus.cancelled);
  }
  return s == OrderStatus.proformaSent ||
      s == OrderStatus.shipped ||
      s == OrderStatus.inCustoms ||
      (s == OrderStatus.delivered && order.review == null);
}

String orderActionLabel(L10n l, OrderAction a) => switch (a) {
  OrderAction.sendProforma => l.orderFlowSendProforma,
  OrderAction.confirmPayment => l.orderFlowConfirmPayment,
  OrderAction.startProduction => l.orderFlowStartProduction,
  OrderAction.readyToShip => l.orderFlowReadyToShip,
  OrderAction.markShipped => l.orderFlowMarkShipped,
  OrderAction.markCustoms => l.orderFlowMarkCustoms,
  OrderAction.reportPayment => l.reportPayment,
  OrderAction.reportMorePayment => l.orderFlowReportMore,
  OrderAction.confirmDelivery => l.confirmDelivery,
  OrderAction.review => l.orderFlowReview,
  OrderAction.cancel => l.orderFlowCancel,
};

IconData _icon(OrderAction a) => switch (a) {
  OrderAction.sendProforma => AppIcons.document,
  OrderAction.confirmPayment || OrderAction.reportPayment || OrderAction.reportMorePayment => AppIcons.payment,
  OrderAction.markShipped || OrderAction.markCustoms => AppIcons.port,
  OrderAction.review => AppIcons.star,
  OrderAction.cancel => AppIcons.close,
  _ => AppIcons.check,
};

/// Sipariş eylemi çalıştırır (pencere/alt sayfa + RPC). Başarıda true.
Future<bool> runOrderAction(BuildContext context, WidgetRef ref, Order o, OrderAction a) async {
  final l = context.l;
  final repo = ref.read(orderRepositoryProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);

  Future<bool> guarded(Future<void> Function() run) async {
    try {
      await run();
      return true;
    } on RepoException catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
      return false;
    }
  }

  Future<bool> simpleAdvance(OrderStatus to, String title) async {
    final ok = await confirmDialog(
      context,
      title: title,
      body: l.orderFlowAdvanceBody(l.orderStatus(to.wire)),
      confirmLabel: l.confirm,
    );
    if (!ok) return false;
    return guarded(() => repo.advanceOrder(o.id, to));
  }

  Future<bool> sheet(String title, Widget child) async =>
      await showSheetOrDialog<bool>(context, title: title, builder: (_) => child) == true;

  final done = switch (a) {
    OrderAction.sendProforma => await sheet(
      l.orderFlowSendProforma,
      _AdvanceForm(order: o, to: OrderStatus.proformaSent),
    ),
    OrderAction.markShipped => await sheet(l.orderFlowMarkShipped, _AdvanceForm(order: o, to: OrderStatus.shipped)),
    OrderAction.cancel => await sheet(
      l.orderFlowCancelTitle(o.number),
      _AdvanceForm(order: o, to: OrderStatus.cancelled),
    ),
    OrderAction.startProduction => await simpleAdvance(OrderStatus.inProduction, l.orderFlowStartProduction),
    OrderAction.readyToShip => await simpleAdvance(OrderStatus.readyToShip, l.orderFlowReadyToShip),
    OrderAction.markCustoms => await simpleAdvance(OrderStatus.inCustoms, l.orderFlowMarkCustoms),
    OrderAction.confirmDelivery => await simpleAdvance(OrderStatus.delivered, l.confirmDelivery),
    OrderAction.reportPayment || OrderAction.reportMorePayment => await sheet(l.reportPayment, PaymentForm(order: o)),
    OrderAction.review => await sheet(l.orderFlowReview, _ReviewForm(order: o)),
    OrderAction.confirmPayment => await () async {
      final p = o.pendingPayments.first;
      return confirmPaymentFlow(context, ref, p);
    }(),
  };
  if (done && context.mounted && a != OrderAction.confirmPayment) {
    messenger?.showSnackBar(SnackBar(content: Text(l.orderFlowUpdated)));
  }
  return done;
}

/// Tedarikçi: tek ödeme bildirimini onaylar.
Future<bool> confirmPaymentFlow(BuildContext context, WidgetRef ref, Payment p) async {
  final l = context.l;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final ok = await confirmDialog(
    context,
    title: l.orderFlowConfirmPaymentTitle(context.fmt.usd(p.amountUsd)),
    body: l.orderFlowConfirmPaymentBody,
    confirmLabel: l.orderFlowConfirmPayment,
  );
  if (!ok) return false;
  try {
    await ref.read(orderRepositoryProvider).confirmPayment(p.id);
    messenger?.showSnackBar(SnackBar(content: Text(l.orderFlowPaymentConfirmed)));
    return true;
  } on RepoException catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
    return false;
  }
}

/// Özel belgeyi imzalı adresle açar.
Future<void> openOrderDoc(BuildContext context, WidgetRef ref, String path) async {
  final l = context.l;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final uri = await ref.read(orderRepositoryProvider).orderDocUrl(path);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) messenger?.showSnackBar(SnackBar(content: Text(l.orderFlowDocOpenFailed)));
  } on RepoException catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
  } catch (_) {
    messenger?.showSnackBar(SnackBar(content: Text(l.orderFlowDocOpenFailed)));
  }
}

/// Eylem düğmeleri: birincil dolu, diğerleri çizgili; iptal en sonda.
class OrderActionBar extends ConsumerStatefulWidget {
  const OrderActionBar({super.key, required this.order, required this.supplier});
  final Order order;
  final bool supplier;

  @override
  ConsumerState<OrderActionBar> createState() => _OrderActionBarState();
}

class _OrderActionBarState extends ConsumerState<OrderActionBar> {
  /// Sürmekte olan eylem: bitene kadar tüm düğmeler kapalı
  /// (onay diyaloğu kapandıktan sonra ikinci dokunuş invalid_transition getiriyordu).
  OrderAction? _running;

  Future<void> _run(OrderAction a) async {
    if (_running != null) return;
    setState(() => _running = a);
    try {
      await runOrderAction(context, ref, widget.order, a);
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final supplier = widget.supplier;
    final l = context.l;
    final actions = orderActionsFor(supplier: supplier, order: order);
    if (actions.isEmpty) return const SizedBox.shrink();
    final compact = LayoutSize.of(context).isCompact;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < actions.length; i++)
          SizedBox(
            width: compact && actions[i] != OrderAction.cancel ? double.infinity : null,
            child: TButton(
              key: ValueKey('order-action-${actions[i].name}'),
              label: orderActionLabel(l, actions[i]),
              icon: _icon(actions[i]),
              expand: compact && actions[i] != OrderAction.cancel,
              kind: actions[i] == OrderAction.cancel
                  ? TButtonKind.danger
                  : (i == 0 ? TButtonKind.primary : TButtonKind.secondary),
              // Yalnız kapalı (döner gösterge yok: eylem çoğu zaman bir diyalog/sayfa ardında sürer).
              onPressed: _running != null ? null : () => _run(actions[i]),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Belge alanı (seç → küçült → yükle) ─────────────────────────

/// Dosya seçer, görseli küçültür, hemen `docs/<order_id>/…` yükler ve ilerlemeyi
/// gösterir. Bağlantı koparsa hata + "Reintentar" (aynı dosya). [onPath] yüklenen yol.
class DocField extends ConsumerStatefulWidget {
  const DocField({super.key, required this.orderId, required this.label, required this.onPath, this.invalid = false});
  final String orderId;
  final String label;
  final ValueChanged<String?> onPath;
  final bool invalid;

  @override
  ConsumerState<DocField> createState() => DocFieldState();
}

class DocFieldState extends ConsumerState<DocField> {
  UploadFile? _file;
  double? _progress;
  String? _path;
  String? _error;

  bool get uploading => _progress != null && _path == null && _error == null;

  Future<void> _pick() async {
    final l = context.l;
    try {
      final f = await DocPicker.pick();
      // Seçici açıkken sayfa kapanmış olabilir.
      if (f == null || !mounted) return;
      setState(() {
        _file = f;
        _path = null;
        _error = null;
      });
      widget.onPath(null);
      await _upload();
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } catch (_) {
      if (mounted) setState(() => _error = l.errUploadFailed);
    }
  }

  Future<void> _upload() async {
    final f = _file;
    if (f == null) return;
    final l = context.l;
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      final path = await ref
          .read(orderRepositoryProvider)
          .uploadOrderDoc(widget.orderId, f, onProgress: (p) => mounted ? setState(() => _progress = p) : null);
      if (!mounted) return;
      setState(() => _path = path);
      widget.onPath(path);
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = _file;
    final kb = f == null
        ? ''
        : (f.size < 1024 * 1024
              ? '${(f.size / 1024).ceil()} KB'
              : '${context.fmt.number(f.size / 1048576, decimals: 1)} MB');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.label, style: t.label.copyWith(color: c.ink2)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: Shape.r4,
            border: Border.all(color: (widget.invalid && _path == null) || _error != null ? c.signal : c.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(AppIcons.document, size: 18, color: c.ink2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f == null ? l.orderFlowFileHint : '${f.name} · $kb',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: (f == null ? t.small : t.data).copyWith(color: f == null ? c.ink3 : c.ink),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_path != null) ...[Icon(AppIcons.check, size: 16, color: c.ok), const SizedBox(width: 4)],
                  TButton(
                    label: f == null ? l.orderFlowPick : l.orderFlowReplace,
                    kind: TButtonKind.secondary,
                    small: context.isPointerPlatform,
                    onPressed: uploading ? null : _pick,
                  ),
                ],
              ),
              if (uploading) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(Shape.radiusTag)),
                  child: LinearProgressIndicator(value: _progress, minHeight: 4, color: c.sea, backgroundColor: c.line),
                ),
                const SizedBox(height: 4),
                Text(
                  l.orderFlowUploading(context.fmt.pct(((_progress ?? 0) * 100).roundToDouble())),
                  style: t.small.copyWith(color: c.ink2),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(_error!, style: t.data.copyWith(color: c.signal)),
                    ),
                    if (f != null)
                      TButton(
                        label: l.orderFlowRetry,
                        kind: TButtonKind.ghost,
                        icon: AppIcons.refresh,
                        onPressed: _upload,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── Formlar ─────────────────────────

/// Proforma (belge zorunlu), embarque (buque + BL zorunlu, belge isteğe bağlı),
/// iptal (not zorunlu).
class _AdvanceForm extends ConsumerStatefulWidget {
  const _AdvanceForm({required this.order, required this.to});
  final Order order;
  final OrderStatus to;

  @override
  ConsumerState<_AdvanceForm> createState() => _AdvanceFormState();
}

class _AdvanceFormState extends ConsumerState<_AdvanceForm> {
  final _note = TextEditingController();
  final _vessel = TextEditingController();
  final _bl = TextEditingController();
  final _doc = GlobalKey<DocFieldState>();
  String? _path;
  bool _tried = false;
  bool _busy = false;
  String? _error;

  bool get _cancel => widget.to == OrderStatus.cancelled;
  bool get _ship => widget.to == OrderStatus.shipped;
  bool get _proforma => widget.to == OrderStatus.proformaSent;

  @override
  void dispose() {
    _note.dispose();
    _vessel.dispose();
    _bl.dispose();
    super.dispose();
  }

  String? _problem(L10n l) {
    if (_proforma && _path == null) return l.orderFlowDocRequired;
    if (_ship && (_vessel.text.trim().isEmpty || _bl.text.trim().isEmpty)) return l.orderFlowShipRequired;
    if (_cancel && _note.text.trim().isEmpty) return l.orderFlowCancelReasonRequired;
    return null;
  }

  Future<void> _submit() async {
    final l = context.l;
    setState(() => _tried = true);
    if (_doc.currentState?.uploading ?? false) return;
    final p = _problem(l);
    if (p != null) {
      setState(() => _error = p);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(orderRepositoryProvider)
          .advanceOrder(
            widget.order.id,
            widget.to,
            note: _note.text.trim(),
            attachmentPath: _path,
            vessel: _ship ? _vessel.text.trim() : null,
            blNumber: _ship ? _bl.text.trim() : null,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_cancel) ...[
          Text(l.orderFlowCancelBody, style: context.t.body.copyWith(color: c.ink2)),
          const SizedBox(height: 12),
        ],
        if (_ship) ...[
          TField(label: l.orderFlowVessel, controller: _vessel),
          const SizedBox(height: 12),
          TField(label: l.orderFlowBl, controller: _bl),
          const SizedBox(height: 12),
        ],
        if (!_cancel) ...[
          DocField(
            key: _doc,
            orderId: widget.order.id,
            label: _proforma ? l.orderFlowDocProforma : l.orderFlowDocShipping,
            invalid: _tried && _proforma,
            onPath: (p) => setState(() => _path = p),
          ),
          const SizedBox(height: 12),
        ],
        TField(label: _cancel ? l.orderFlowCancelReason : l.orderFlowNote, controller: _note, maxLines: 3, minLines: 2),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: context.t.data.copyWith(color: c.signal)),
        ],
        const SizedBox(height: 16),
        TButton(
          label: _cancel ? l.orderFlowCancel : (_proforma ? l.orderFlowSendProforma : l.orderFlowMarkShipped),
          kind: _cancel ? TButtonKind.danger : TButtonKind.primary,
          expand: true,
          loading: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}

/// Alıcı: ödeme bildirimi (yöntem, tutar, referans, dekont).
class PaymentForm extends ConsumerStatefulWidget {
  const PaymentForm({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends ConsumerState<PaymentForm> {
  PaymentMethod _method = PaymentMethod.zelle;
  late final _amount = TextEditingController(text: toInput(widget.order.balanceUsd, 'es', maxDecimals: 2));
  final _ref = TextEditingController();
  final _doc = GlobalKey<DocFieldState>();
  String? _proof;
  bool _busy = false;
  String? _error;

  /// Tutar alanının hatası (sunucu `invalid_input` + details `amount_usd` dahil).
  String? _amountError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _amount.text = toInput(widget.order.balanceUsd, context.lang, maxDecimals: 2);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _ref.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = context.l;
    if (_doc.currentState?.uploading ?? false) return;
    final amount = parseNum(_amount.text, context.lang);
    if (amount == null || amount <= 0) {
      setState(() => _error = l.paymentAmount);
      return;
    }
    // Sunucu kuralı (report_payment): tutar ≤ kalan bakiye × 1,10.
    double r2(double v) => (v * 100).roundToDouble() / 100;
    if (r2(amount) > r2(widget.order.balanceUsd * 1.10)) {
      setState(() {
        _amountError = l.errAmountOverBalance;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _amountError = null;
    });
    try {
      await ref
          .read(orderRepositoryProvider)
          .reportPaymentWithProof(
            orderId: widget.order.id,
            method: _method,
            amountUsd: amount,
            reference: _ref.text.trim(),
            proofPath: _proof,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on RepoException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'invalid_input' && e.message == 'amount_usd') {
          _amountError = describeError(l, e);
        } else {
          _error = describeError(l, e);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.paymentMethodLabel, style: context.t.label.copyWith(color: context.c.ink2)),
        const SizedBox(height: 6),
        TSelect<PaymentMethod>(
          value: _method,
          items: PaymentMethod.values,
          expand: true,
          labelOf: (m) => l.paymentMethod(m.wire),
          onChanged: (m) => setState(() => _method = m),
        ),
        const SizedBox(height: 12),
        TField(
          label: l.paymentAmount,
          controller: _amount,
          errorText: _amountError,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        ),
        const SizedBox(height: 4),
        Text(
          l.orderFlowBalance(context.fmt.usd(widget.order.balanceUsd)),
          style: context.t.small.copyWith(color: context.c.ink2),
        ),
        const SizedBox(height: 12),
        TField(label: l.paymentReference, controller: _ref),
        const SizedBox(height: 12),
        DocField(
          key: _doc,
          orderId: widget.order.id,
          label: l.orderFlowDocProof,
          onPath: (p) => setState(() => _proof = p),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: context.t.data.copyWith(color: context.c.signal)),
        ],
        const SizedBox(height: 16),
        TButton(label: l.reportPayment, expand: true, loading: _busy, onPressed: _submit),
      ],
    );
  }
}

/// Alıcı: teslimden sonra değerlendirme (1–5 + yorum).
class _ReviewForm extends ConsumerStatefulWidget {
  const _ReviewForm({required this.order});
  final Order order;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  int _rating = 0;
  final _comment = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = context.l;
    if (_rating < 1) {
      setState(() => _error = l.orderFlowRatingRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(orderRepositoryProvider)
          .submitReview(widget.order.id, rating: _rating, comment: _comment.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.orderFlowRating, style: t.label.copyWith(color: c.ink2)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              Pressable(
                onTap: () => setState(() => _rating = i),
                semanticLabel: l.orderFlowStars(i),
                selected: _rating == i,
                builder: (context, s) => SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(AppIcons.star, size: 26, color: i <= _rating ? c.tagDeep : (s.hovered ? c.ink3 : c.line)),
                ),
              ),
            const SizedBox(width: 8),
            if (_rating > 0) Text(l.orderFlowStars(_rating), style: t.dataStrong.copyWith(color: c.ink)),
          ],
        ),
        const SizedBox(height: 12),
        TField(label: l.orderFlowComment, controller: _comment, maxLines: 4, minLines: 2),
        if (_error != null) ...[const SizedBox(height: 8), Text(_error!, style: t.data.copyWith(color: c.signal))],
        const SizedBox(height: 16),
        TButton(label: l.orderFlowSendReview, expand: true, loading: _busy, onPressed: _submit),
      ],
    );
  }
}
