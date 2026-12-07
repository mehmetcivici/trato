import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../core/format.dart';
import '../../core/ids.dart';
import '../../data/repositories.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/pressable.dart';
import '../../ui/signature/chat_bubble.dart';
import '../../ui/signature/order_timeline.dart';
import '../../ui/signature/price_tag.dart';
import '../../ui/signature/quote_card.dart';
import '../../ui/signature/supplier_badge.dart';
import '../../ui/states.dart';
import '../quotes/rfq_message_card.dart';

/// Kabuk: darda yalnız iç gezgin (liste → sohbet); geniş ekranda solda
/// konuşma listesi sabit, sağda sohbet (+ en genişte bağlam bölmesi).
class MessagesLayout extends StatelessWidget {
  const MessagesLayout({super.key, required this.selectedId, required this.child, this.composing = false});
  final String? selectedId;
  final Widget child;

  /// Teklif formu açık (`/mensajes/:id/cotizar`): masaüstünde liste gizlenir,
  /// sohbet + form yan yana.
  final bool composing;

  @override
  Widget build(BuildContext context) => composing && LayoutSize.of(context).isExpanded
      ? child
      : MasterDetail(
          masterWidth: LayoutSize.of(context).isExpanded ? 340 : 300,
          master: ConversationList(selectedId: selectedId),
          detail: child,
          onEscape: selectedId == null ? null : () => context.go('/mensajes'),
        );
}

/// `/mensajes`: darda liste; geniş ekranda (liste zaten solda) bekleyen işler.
class MessagesIndex extends StatelessWidget {
  const MessagesIndex({super.key});

  @override
  Widget build(BuildContext context) =>
      LayoutSize.of(context).isCompact ? const ConversationList(selectedId: null) : const _PendingPane();
}

String _preview(L10n l, ConversationSummary c, String lang) => switch (c.lastMessageKind) {
  MessageKind.quote => l.previewQuote,
  MessageKind.product => l.previewProduct,
  MessageKind.system => l.previewSystem,
  MessageKind.image => l.previewImage,
  MessageKind.file => l.previewFile,
  _ => c.previewIn(lang) ?? '',
};

class ConversationList extends ConsumerWidget {
  const ConversationList({super.key, required this.selectedId});
  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final now = ref.watch(clockProvider)();
    final value = ref.watch(conversationsProvider);
    final unread = value.value?.fold<int>(0, (s, x) => s + x.unread) ?? 0;

    return ColoredBox(
      color: c.paper,
      child: Column(
        children: [
          PaneHeader(title: l.navMessages, subtitle: unread > 0 ? l.unreadCount(unread) : null),
          Expanded(
            child: AsyncView(
              value: value,
              onRetry: () => ref.invalidate(conversationsProvider),
              data: (list) => list.isEmpty
                  ? EmptyState(title: l.conversationsEmptyTitle, body: l.conversationsEmptyBody)
                  : RefreshIndicator(
                      onRefresh: () async => ref.invalidate(conversationsProvider),
                      child: ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final conv = list[i];
                          final on = conv.id == selectedId;
                          return Pressable(
                            onTap: () => context.go('/mensajes/${conv.id}'),
                            selected: on,
                            semanticLabel: conv.counterpart.name,
                            builder: (context, s) => Container(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              decoration: BoxDecoration(
                                color: on ? c.seaWash : (s.hovered ? c.hover : c.paper),
                                border: Border(
                                  bottom: BorderSide(color: c.line),
                                  left: BorderSide(color: on ? c.sea : Colors.transparent, width: 2),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Monogram(conv.counterpart.name, size: 38),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: SupplierNameRow(
                                                name: conv.counterpart.name,
                                                verified: conv.counterpart.verified,
                                                bold: conv.unread > 0,
                                              ),
                                            ),
                                            if (conv.lastMessageAt != null)
                                              Text(
                                                l.stamp(f, conv.lastMessageAt!, now),
                                                style: t.small.copyWith(color: conv.unread > 0 ? c.signal : c.ink3),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _preview(l, conv, context.lang),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: t.data.copyWith(
                                                  color: conv.unread > 0 ? c.ink : c.ink2,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            if (conv.unread > 0) ...[const SizedBox(width: 8), CountBadge(conv.unread)],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class SupplierNameRow extends StatelessWidget {
  const SupplierNameRow({super.key, required this.name, required this.verified, this.bold = false});
  final String name;
  final bool verified;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.t.subheading.copyWith(
              color: c.ink,
              fontSize: 13.5,
              fontVariations: bold ? const [FontVariation('wght', 680), FontVariation('wdth', 100)] : null,
            ),
          ),
        ),
        if (verified) ...[const SizedBox(width: 4), Icon(AppIcons.verified, size: 13, color: c.seaText)],
      ],
    );
  }
}

// ───────────────────────── Sohbet ─────────────────────────

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.conversationId, this.embedded = false, this.sampleProductId});
  final String conversationId;

  /// Ürün ekranından "Solicitar muestra": yazı alanı bu ürünün numune taslağıyla dolu gelir.
  final String? sampleProductId;

  /// Teklif formunun yanında: bağlam bölmesi ve geri düğmesi yok.
  final bool embedded;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  bool _contextOpen = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_markRead);
  }

  bool _marking = false;

  /// Açık sohbete yeni mesaj düşünce okunmamış sayacı sıfırlanır.
  Future<void> _markRead() async {
    if (_marking) return;
    _marking = true;
    try {
      await ref.read(messagingRepositoryProvider).markRead(widget.conversationId);
    } catch (_) {
      // Çevrimdışı: bir sonraki açılışta.
    } finally {
      _marking = false;
    }
  }

  void _openContextSheet(ConversationSummary conv) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, scroll) => _ContextPane(conversation: conv, scroll: scroll),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final f = context.fmt;
    final size = LayoutSize.of(context);
    ref.listen(conversationsProvider, (_, next) {
      final mine = next.value?.where((x) => x.id == widget.conversationId).firstOrNull;
      if (mine != null && mine.unread > 0) unawaited(_markRead());
    });
    final convs = ref.watch(conversationsProvider);
    final conv = convs.value?.where((x) => x.id == widget.conversationId).firstOrNull;

    if (conv == null) {
      return ColoredBox(
        color: c.ground,
        child: convs.hasValue
            ? EmptyState(title: l.notFound)
            : convs.hasError
            ? ErrorState(error: convs.error!, onRetry: () => ref.invalidate(conversationsProvider))
            : const LoadingBlock(),
      );
    }
    final s = conv.counterpart;
    final place = [s.city, s.region].whereType<String>().toSet().join(', ');
    final showSide = size.isExpanded && _contextOpen && !widget.embedded;
    final isSupplier = ref.watch(contextProvider).value?.role == AccountRole.supplier;
    void compose() => context.go('/mensajes/${conv.id}/cotizar');

    final chat = Column(
      children: [
        PaneHeader(
          title: s.name,
          subtitle: [
            if (s.avgResponseMinutes != null) l.respondsIn(l.duration(f, s.avgResponseMinutes!)),
            if (place.isNotEmpty) place,
          ].join(' · '),
          leading: size.isCompact ? null : Monogram(s.name, size: 32),
          onBack: size.isCompact ? () => context.go('/mensajes') : null,
          actions: [
            if (isSupplier && !widget.embedded && !size.isCompact) ...[
              TButton(label: l.quoteFormSend, icon: AppIcons.rfqs, small: true, onPressed: compose),
              const SizedBox(width: 6),
            ],
            if (!widget.embedded)
              TIconButton(
                icon: AppIcons.panel,
                tooltip: showSide ? '${l.closePane} (Esc)' : l.openContext,
                selected: showSide,
                onPressed: () {
                  if (size.isExpanded) {
                    setState(() => _contextOpen = !_contextOpen);
                  } else {
                    _openContextSheet(conv);
                  }
                },
              ),
          ],
        ),
        Expanded(child: _MessageList(conversation: conv)),
        if (isSupplier && size.isCompact)
          Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            color: c.paper,
            alignment: Alignment.centerLeft,
            child: TButton(
              label: l.quoteFormSend,
              icon: AppIcons.rfqs,
              kind: TButtonKind.secondary,
              onPressed: compose,
            ),
          ),
        _Composer(conversationId: conv.id, sampleProductId: widget.sampleProductId),
      ],
    );

    // Sayfa açılınca odak buraya gelir: Esc ve kısayollar bu bölmeden
    // yukarı (ana/detay kabuğuna, uygulama kabuğuna) doğru işlenir.
    Widget body = Focus(
      autofocus: true,
      child: ColoredBox(
        color: c.ground,
        child: showSide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: chat),
                  const Hairline(vertical: true),
                  SizedBox(width: 340, child: _ContextPane(conversation: conv)),
                ],
              )
            : chat,
      ),
    );

    // Esc: önce bağlam bölmesi kapanır, sonra konuşma seçimi kalkar.
    if (size.isExpanded && _contextOpen) {
      body = CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => setState(() => _contextOpen = false)},
        child: body,
      );
    }
    return Scaffold(backgroundColor: c.ground, body: body);
  }
}

class _MessageList extends ConsumerWidget {
  const _MessageList({required this.conversation});
  final ConversationSummary conversation;

  String _system(L10n l, WidgetRef ref, Message m) {
    final ev = m.systemEvent ?? '';
    final number = m.quoteId == null ? '' : (ref.watch(quoteProvider(m.quoteId!)).value?.number ?? '');
    if (ev == 'quote_accepted') return l.sysQuoteAccepted(number);
    if (ev == 'quote_declined') return l.sysQuoteDeclined(number);
    if (ev == 'quote_withdrawn') return l.quoteFlowSysWithdrawn(number);
    if (ev.startsWith('order_status:')) return l.sysOrderStatus(l.orderStatus(ev.substring(13)));
    return ev;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final f = context.fmt;
    final now = ref.watch(clockProvider)();
    final lang = context.lang;
    final value = ref.watch(messagesProvider(conversation.id));

    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(messagesProvider(conversation.id)),
      data: (messages) {
        // Ters liste: en yeni altta, klavye açılınca da altta kalır.
        final items = <Widget>[];
        DateTime? lastDay;
        for (final m in messages) {
          final day = DateTime(m.createdAt.year, m.createdAt.month, m.createdAt.day);
          if (lastDay == null || day != lastDay) {
            final diff = Fmt.daysBetween(day, now);
            items.add(
              KeyedSubtree(
                key: ValueKey('day:${day.toIso8601String()}'),
                child: DayDivider(diff == 0 ? l.today : (diff == 1 ? l.yesterday : f.date(day))),
              ),
            );
            lastDay = day;
          }
          items.add(
            Padding(
              // Kimlik: client_id (yerel → sunucu geçişinde de aynı). Anahtarsız ters
              // listede yeni mesaj gelince durum (QuoteCard meşgul, balon çevirisi) kayıyordu.
              key: ValueKey('m:${m.clientId}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _MessageItem(
                message: m,
                conversation: conversation,
                lang: lang,
                time: f.time(m.createdAt),
                systemText: m.kind == MessageKind.system ? _system(l, ref, m) : null,
              ),
            ),
          );
        }
        final reversed = items.reversed.toList();
        final indexOf = {for (var i = 0; i < reversed.length; i++) reversed[i].key!: i};
        return LayoutBuilder(
          builder: (context, box) => ListView.builder(
            reverse: true,
            padding: EdgeInsets.symmetric(horizontal: box.maxWidth > 700 ? 28 : 12, vertical: 12),
            itemCount: reversed.length,
            itemBuilder: (_, i) => reversed[i],
            // Öğe yer değiştirince öğe durumu da onunla taşınsın.
            findChildIndexCallback: (key) => indexOf[key],
          ),
        );
      },
    );
  }
}

class _MessageItem extends ConsumerWidget {
  const _MessageItem({
    required this.message,
    required this.conversation,
    required this.lang,
    required this.time,
    this.systemText,
  });

  final Message message;
  final ConversationSummary conversation;
  final String lang;
  final String time;
  final String? systemText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = message;
    final names = ref.watch(portNamesProvider);
    switch (m.kind) {
      case MessageKind.system:
        return SystemLine(text: systemText ?? '', time: time);
      case MessageKind.quote:
        final q = m.quoteId == null ? null : ref.watch(quoteProvider(m.quoteId!)).value;
        if (q == null) return const SizedBox(height: 40);
        return Align(
          alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: QuoteCard(
              quote: q,
              supplierName: conversation.counterpart.name,
              portNames: names,
              canRespond: !m.mine && ref.watch(contextProvider).value?.role == AccountRole.buyer,
              onRespond: (accept) => ref.read(messagingRepositoryProvider).respondQuote(q.id, accept: accept),
              onViewOrder: (id) => context.go('/pedidos/$id'),
              onWithdraw: m.mine && ref.watch(contextProvider).value?.role == AccountRole.supplier
                  ? () => ref.read(messagingRepositoryProvider).withdrawQuote(q.id)
                  : null,
            ),
          ),
        );
      case MessageKind.product:
        return Align(
          alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
          child: _ProductMessage(productId: m.productId, time: time),
        );
      case MessageKind.rfq when m.rfqId != null:
        return Align(
          alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
          child: RfqMessageCard(rfqId: m.rfqId!, time: time),
        );
      case MessageKind.text:
      case MessageKind.image:
      case MessageKind.file:
      case MessageKind.rfq:
        return LayoutBuilder(
          builder: (context, box) => ChatBubble(
            message: m,
            readerLang: lang,
            counterpartLang: ref.watch(contextProvider).value?.role == AccountRole.supplier ? 'es' : 'tr',
            time: time,
            maxWidth: (box.maxWidth * 0.78).clamp(240, 560),
            onRetry: m.delivery == Delivery.failed ? () => ref.read(backendProvider).outbox.retry(m.clientId) : null,
            onRequestTranslation: () async {
              try {
                await ref.read(messagingRepositoryProvider).requestTranslation(m.id);
              } on RepoException {
                // Çeviri servisi yoksa orijinal kalır; balon zaten bunu söylüyor.
              }
            },
          ),
        );
    }
  }
}

/// Sohbet içinde ürün kartı mesajı (yatay, kompakt).
class _ProductMessage extends ConsumerWidget {
  const _ProductMessage({required this.productId, required this.time});
  final String? productId;
  final String time;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (productId == null) return const SizedBox.shrink();
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final port = ref.watch(settingsProvider).destPort;
    final item = ref.watch(productCardProvider((productId!, port))).value;
    if (item == null) return const SizedBox(height: 72);
    final title = item.title.resolve(context.lang);
    return Pressable(
      onTap: () => context.go('/producto/${item.slug}'),
      semanticLabel: title,
      builder: (context, s) => Container(
        width: 380,
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: Shape.r4,
          border: Border.all(color: s.hovered ? c.lineStrong : c.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 3, height: 96, color: c.tag),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.contextProduct, style: t.small.copyWith(color: c.ink3)),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.subheading.copyWith(color: c.ink, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    PriceTag(
                      fob: f.usd(item.priceAtMoqUsd),
                      unit: l.unitOne(item.unit),
                      fobPort: item.fobPort,
                      landed: item.landedUnitUsd == null ? null : f.usd(item.landedUnitUsd!),
                      portName: ref.watch(portNamesProvider)[port] ?? port,
                      size: TagSize.sm,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${l.moqLine(l.qtyUnit(f, item.moq, item.unit))} · $time',
                      style: t.small.copyWith(color: c.ink3),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yazma alanı: masaüstünde Enter gönderir, Shift+Enter yeni satır.
class _Composer extends ConsumerStatefulWidget {
  const _Composer({required this.conversationId, this.sampleProductId});
  final String conversationId;
  final String? sampleProductId;

  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  final _ctl = TextEditingController();
  late final _focus = FocusNode(onKeyEvent: _onKey);

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyDownEvent &&
        (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _send();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final pid = widget.sampleProductId;
    if (pid != null) {
      // Taslak ürün başlığı gelince bir kez yazılır; kullanıcı yazmaya başladıysa dokunulmaz. Gönderilmez.
      ref.listenManual(productCardProvider((pid, ref.read(settingsProvider).destPort)), (_, next) {
        final item = next.value;
        if (item == null || _draftApplied || _ctl.text.isNotEmpty) return;
        _draftApplied = true;
        _ctl.text = context.l.productSampleDraft(item.title.resolve(context.lang));
        _ctl.selection = TextSelection.collapsed(offset: _ctl.text.length);
      }, fireImmediately: true);
    }
  }

  bool _draftApplied = false;

  /// Metin yalnız kuyruğa alındıktan sonra silinir; ret (oturum düştü …) olursa
  /// yazılan metin yerinde kalır ve hata gösterilir. Enter + düğme çift gönderimi kapalı.
  Future<void> _send() async {
    final text = _ctl.text.trim();
    if (text.isEmpty || _sending) return;
    _sending = true;
    final l = context.l;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref
          .read(messagingRepositoryProvider)
          .send(
            OutgoingMessage(
              conversationId: widget.conversationId,
              clientId: uuidV4(),
              body: text,
              lang: Localizations.localeOf(context).languageCode,
              createdAt: ref.read(clockProvider)(),
            ),
          );
      if (!mounted) return;
      if (_ctl.text.trim() == text) _ctl.clear();
      _focus.requestFocus();
    } on RepoException catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
    } finally {
      _sending = false;
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final lang = context.lang;
    return Container(
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _ctl,
                  focusNode: _focus,
                  minLines: 1,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  style: t.body.copyWith(color: c.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: LayoutSize.of(context).isCompact
                        ? l.composerHintShort
                        : l.composerHint(
                            l.langName(lang),
                            l.langName(ref.watch(contextProvider).value?.role == AccountRole.supplier ? 'es' : 'tr'),
                          ),
                    hintStyle: t.body.copyWith(color: c.ink3),
                    hintMaxLines: 1,
                    filled: true,
                    fillColor: c.ground,
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: context.isPointerPlatform ? 9 : 12),
                    border: const OutlineInputBorder(borderRadius: Shape.r4, borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: Shape.r4,
                      borderSide: BorderSide(color: c.sea),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _ctl,
                builder: (context, v, _) => LayoutSize.of(context).isCompact
                    ? TIconButton(
                        icon: AppIcons.send,
                        tooltip: l.send,
                        filled: true,
                        onPressed: v.text.trim().isEmpty ? null : _send,
                      )
                    : TButton(label: l.send, icon: AppIcons.send, onPressed: v.text.trim().isEmpty ? null : _send),
              ),
            ],
          ),
          if (context.isPointerPlatform)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: Text(l.sendShortcut, style: t.small.copyWith(color: c.ink3)),
            ),
        ],
      ),
    );
  }
}

/// Bağlam bölmesi: tedarikçi, konuşulan ürün, teklifler, süren sipariş.
class _ContextPane extends ConsumerWidget {
  const _ContextPane({required this.conversation, this.scroll});
  final ConversationSummary conversation;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final messages = ref.watch(messagesProvider(conversation.id)).value ?? const <Message>[];
    final productId = messages.reversed.where((m) => m.productId != null).map((m) => m.productId).firstOrNull;
    final quotes = ref.watch(conversationQuotesProvider(conversation.id)).value ?? const <Quote>[];
    final orders = ref.watch(ordersProvider).value ?? const <Order>[];
    final order = orders.where((o) => o.conversationId == conversation.id).firstOrNull;
    final port = ref.watch(settingsProvider).destPort;
    final item = productId == null ? null : ref.watch(productCardProvider((productId, port))).value;

    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.label.copyWith(color: c.ink3)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );

    return ColoredBox(
      color: c.paper,
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          section(l.supplierTitle, SupplierBadge(supplier: conversation.counterpart, dense: true)),
          if (order != null)
            section(
              l.contextOrder,
              Pressable(
                onTap: () => context.go('/pedidos/${order.id}'),
                semanticLabel: order.number,
                builder: (context, s) => Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: Shape.r4,
                    border: Border.all(color: s.hovered ? c.lineStrong : c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(order.number, style: t.dataStrong.copyWith(color: c.ink)),
                          ),
                          Text(f.usdWhole(order.totalUsd), style: t.dataStrong.copyWith(color: c.ink)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OrderTimeline(order: order, layout: TimelineLayout.vertical, compact: true),
                    ],
                  ),
                ),
              ),
            ),
          if (item != null)
            section(
              l.contextProduct,
              Pressable(
                onTap: () => context.go('/producto/${item.slug}'),
                semanticLabel: item.title.resolve(context.lang),
                builder: (context, s) => Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: Shape.r4,
                    border: Border.all(color: s.hovered ? c.lineStrong : c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title.resolve(context.lang),
                        style: t.subheading.copyWith(color: c.ink, fontSize: 13.5),
                      ),
                      const SizedBox(height: 8),
                      PriceTag(
                        fob: f.usd(item.priceAtMoqUsd),
                        unit: l.unitOne(item.unit),
                        fobPort: item.fobPort,
                        landed: item.landedUnitUsd == null ? null : f.usd(item.landedUnitUsd!),
                        portName: ref.watch(portNamesProvider)[port] ?? port,
                        size: TagSize.sm,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${l.moqLine(l.qtyUnit(f, item.moq, item.unit))} · ${l.days(item.leadTimeDays)}',
                        style: t.small.copyWith(color: c.ink2, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (quotes.isNotEmpty)
            section(
              l.contextQuotes,
              Column(
                children: [
                  for (final q in quotes)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.line)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(q.number, style: t.dataStrong.copyWith(color: c.ink)),
                                Text(
                                  '${q.incoterm.wire} ${q.originPort} · ${l.quoteValid} ${f.dateShort(q.validUntil)}',
                                  style: t.small.copyWith(color: c.ink2),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(f.usdWhole(q.totalUsd), style: t.dataStrong.copyWith(color: c.ink)),
                              StatusLabel(
                                l.quoteStatus(q.status.wire),
                                tone: q.status == QuoteStatus.sent
                                    ? Tone.tag
                                    : (q.status == QuoteStatus.accepted ? Tone.ok : Tone.neutral),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Geniş ekranda konuşma seçili değilken: yanıt bekleyen teklifler ve alıcı
/// eylemi gereken siparişler. Boş bölme yerine iş listesi.
class _PendingPane extends ConsumerWidget {
  const _PendingPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final convs = ref.watch(conversationsProvider).value ?? const <ConversationSummary>[];
    final orders = ref.watch(ordersProvider).value ?? const <Order>[];
    final rows = <Widget>[];

    for (final conv in convs) {
      final quotes = ref.watch(conversationQuotesProvider(conv.id)).value ?? const <Quote>[];
      for (final q in quotes.where((q) => q.status == QuoteStatus.sent)) {
        rows.add(
          _PendingRow(
            title: '${l.quoteTitle(q.number)} · ${conv.counterpart.name}',
            detail: '${f.usd(q.totalUsd)} ${q.incoterm.wire} ${q.originPort} · ${l.quoteValid} ${f.date(q.validUntil)}',
            status: StatusLabel(l.quoteStatus(q.status.wire), tone: Tone.tag, filled: true),
            onTap: () => context.go('/mensajes/${conv.id}'),
          ),
        );
      }
    }
    const buyerAction = {OrderStatus.proformaSent, OrderStatus.shipped, OrderStatus.inCustoms};
    for (final o in orders.where((o) => buyerAction.contains(o.status))) {
      rows.add(
        _PendingRow(
          title:
              '${o.number} · ${(ref.watch(contextProvider).value?.role == AccountRole.supplier ? o.buyer : null)?.name ?? o.supplier.name}',
          detail: l.orderNext(o.status.wire),
          status: StatusLabel(l.orderStatus(o.status.wire), tone: Tone.sea, filled: true),
          onTap: () => context.go('/pedidos/${o.id}'),
        ),
      );
    }

    return ColoredBox(
      color: c.ground,
      child: ListView(
        padding: const EdgeInsets.all(28),
        children: [
          ContentWidth(
            maxWidth: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.pendingTitle, style: t.title.copyWith(color: c.ink)),
                const SizedBox(height: 14),
                if (rows.isEmpty)
                  Text(l.pendingEmpty, style: t.body.copyWith(color: c.ink2))
                else
                  Container(
                    decoration: BoxDecoration(
                      color: c.paper,
                      borderRadius: Shape.r4,
                      border: Border.all(color: c.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: rows),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.title, required this.detail, required this.status, required this.onTap});
  final String title;
  final String detail;
  final Widget status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      builder: (context, s) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          color: s.hovered ? c.hover : c.paper,
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.subheading.copyWith(color: c.ink, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(detail, style: t.data.copyWith(color: c.ink2)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            status,
            const SizedBox(width: 6),
            Icon(AppIcons.chevron, size: 18, color: c.ink3),
          ],
        ),
      ),
    );
  }
}
