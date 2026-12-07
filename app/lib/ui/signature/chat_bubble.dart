import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import '../icons.dart';
import '../pressable.dart';

/// Sohbet balonu. Karşı tarafın mesajı okuyucunun dilindeki çeviriyle
/// gösterilir; orijinal bir dokunuşla (ya da sağ tık / uzun basma menüsüyle)
/// açılır. Çeviri yoksa orijinal gösterilir ve bu açıkça yazılır; sahte çeviri
/// üretilmez (BRIEF §2.3).
class ChatBubble extends StatefulWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.readerLang,
    required this.time,
    this.counterpartLang,
    this.onRequestTranslation,
    this.onRetry,
    this.maxWidth = 520,
  });

  final Message message;
  final String readerLang;

  /// Karşı tarafın dili (kendi mesajımızın "karşı tarafın gördüğü" sürümü).
  final String? counterpartLang;
  final String time;
  final VoidCallback? onRequestTranslation;

  /// Gönderilemeyen (kalıcı hata) mesajı yeniden kuyruğa alır.
  final VoidCallback? onRetry;
  final double maxWidth;

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> {
  bool _alt = false;

  Message get m => widget.message;

  /// Gösterilecek metin ve dili.
  (String text, String? lang, String? altText, String? altLang) _texts() {
    if (m.mine) {
      final other = widget.counterpartLang;
      final tr = other == null ? null : m.translations[other];
      return (m.body, m.lang, tr, other);
    }
    final tr = m.translationFor(widget.readerLang);
    if (tr != null) return (tr, widget.readerLang, m.body, m.lang);
    return (m.body, m.lang, null, null);
  }

  Future<void> _menu(Offset at) async {
    final l = context.l;
    final (text, _, altText, altLang) = _texts();
    final shown = _alt && altText != null ? altText : text;
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final pos = overlay.globalToLocal(at);
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, overlay.size.width - pos.dx, overlay.size.height - pos.dy),
      items: [
        PopupMenuItem(
          value: 'copy',
          height: 36,
          child: _MenuRow(icon: AppIcons.copy, label: l.copyText),
        ),
        if (altText != null)
          PopupMenuItem(
            value: 'toggle',
            height: 36,
            child: _MenuRow(
              icon: AppIcons.translate,
              label: _alt
                  ? l.showTranslation
                  : (m.mine ? l.showAsReceived(l.langName(altLang ?? '')) : l.showOriginal(l.langName(altLang ?? ''))),
            ),
          ),
      ],
    );
    if (!mounted) return;
    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: shown));
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(l.copied), duration: const Duration(seconds: 2), width: 200));
      }
    } else if (choice == 'toggle') {
      setState(() => _alt = !_alt);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final (text, _, altText, altLang) = _texts();
    final showing = _alt && altText != null ? altText : text;
    final untranslated = !m.mine && m.lang != null && m.lang != widget.readerLang && altText == null;

    String? toggleLabel;
    if (altText != null) {
      toggleLabel = _alt
          ? l.showTranslation
          : (m.mine ? l.showAsReceived(l.langName(altLang!)) : l.showOriginal(l.langName(altLang!)));
    }

    final meta = <InlineSpan>[
      TextSpan(text: widget.time),
      if (!m.mine && altText != null && !_alt) TextSpan(text: ' · ${l.translatedFrom(l.langName(altLang!))}'),
      if (untranslated) TextSpan(text: ' · ${l.translationUnavailable(l.langName(m.lang!))}'),
    ];

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
      decoration: BoxDecoration(
        color: m.mine ? c.seaWash : c.paper,
        borderRadius: Shape.r4,
        border: Border.all(color: m.mine ? c.seaWash : c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_alt)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(l.langName(altLang ?? ''), style: t.small.copyWith(color: c.ink3)),
            ),
          SelectableText(showing, style: t.body.copyWith(color: c.ink, height: 1.4)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text.rich(
                TextSpan(children: meta),
                style: t.small.copyWith(color: c.ink3),
              ),
              if (toggleLabel != null) _InlineAction(label: toggleLabel, onTap: () => setState(() => _alt = !_alt)),
              if (untranslated && widget.onRequestTranslation != null)
                _InlineAction(label: l.translationRetry, onTap: widget.onRequestTranslation!),
              if (m.delivery != Delivery.sent) _DeliveryNote(m.delivery),
              if (widget.onRetry != null) _InlineAction(label: l.retrySend, onTap: widget.onRetry!),
            ],
          ),
        ],
      ),
    );

    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onSecondaryTapUp: (d) => _menu(d.globalPosition),
        onLongPressStart: (d) => _menu(d.globalPosition),
        child: bubble,
      ),
    );
  }
}

class _InlineAction extends StatelessWidget {
  const _InlineAction({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (context, s) => Padding(
        padding: EdgeInsets.symmetric(vertical: context.isPointerPlatform ? 0 : 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.translate, size: 12, color: c.seaText),
            const SizedBox(width: 3),
            Text(
              label,
              style: context.t.small.copyWith(
                color: c.seaText,
                decoration: s.hovered ? TextDecoration.underline : null,
                decorationColor: c.seaText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryNote extends StatelessWidget {
  const _DeliveryNote(this.delivery);
  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final (text, color) = switch (delivery) {
      Delivery.queued => (l.deliveryQueued, c.tagDeep),
      Delivery.sending => (l.deliverySending, c.ink3),
      Delivery.failed => (l.deliveryFailed, c.signal),
      Delivery.sent => ('', c.ink3),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.queued, size: 12, color: color),
        const SizedBox(width: 3),
        Text(text, style: context.t.small.copyWith(color: color)),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: context.c.ink2),
      const SizedBox(width: 10),
      Text(label, style: context.t.body.copyWith(color: context.c.ink)),
    ],
  );
}

/// Sistem mesajı: ince çizgiler arasında ortalı dar metin.
class SystemLine extends StatelessWidget {
  const SystemLine({super.key, required this.text, required this.time});
  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: c.line)),
          Flexible(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: text,
                      style: context.t.label.copyWith(color: c.ink2),
                    ),
                    TextSpan(
                      text: '  $time',
                      style: context.t.small.copyWith(color: c.ink3),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          Expanded(child: Container(height: 1, color: c.line)),
        ],
      ),
    );
  }
}

/// Gün ayracı ("Hoy", "Ayer", "3 dic").
class DayDivider extends StatelessWidget {
  const DayDivider(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Center(
      child: Text(label, style: context.t.small.copyWith(color: context.c.ink3)),
    ),
  );
}
