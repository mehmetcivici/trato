import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'pressable.dart';

/// Süzgeç çipi: dikdörtgen, 2 px köşe. Seçili: `sea-wash` zemin, `sea` çizgi.
class TChip extends StatelessWidget {
  const TChip({super.key, required this.label, required this.selected, required this.onTap, this.count});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: Container(
          height: context.isPointerPlatform ? 30 : 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.seaWash : (s.hovered ? c.hover : c.paper),
            borderRadius: Shape.r2,
            border: Border.all(color: selected ? c.sea : (s.hovered ? c.lineStrong : c.line)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: context.t.label.copyWith(fontSize: 13, color: selected ? c.seaText : c.ink)),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text('$count', style: context.t.small.copyWith(color: selected ? c.seaText : c.ink3)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum Tone { neutral, sea, ok, signal, tag }

/// Durum etiketi: küçük kare işaret + dar metin.
class StatusLabel extends StatelessWidget {
  const StatusLabel(this.text, {super.key, this.tone = Tone.neutral, this.filled = false});
  final String text;
  final Tone tone;

  /// Zeminli sürüm (tablolarda öne çıkarmak için).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = switch (tone) {
      Tone.neutral => c.ink3,
      Tone.sea => c.seaText,
      Tone.ok => c.ok,
      Tone.signal => c.signal,
      Tone.tag => c.tagDeep,
    };
    final bg = switch (tone) {
      Tone.neutral => c.ground,
      Tone.sea => c.seaWash,
      Tone.ok => c.seaWash,
      Tone.signal => c.signalWash,
      Tone.tag => c.tag.withValues(alpha: 0.25),
    };
    return Container(
      padding: filled ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2) : EdgeInsets.zero,
      decoration: filled ? BoxDecoration(color: bg, borderRadius: Shape.r2) : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.t.label.copyWith(color: tone == Tone.neutral ? c.ink2 : color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Okunmamış sayısı.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final c = context.c;
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.signal, borderRadius: Shape.r2),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: context.t.small.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11, height: 1),
      ),
    );
  }
}

/// Kart: `paper` zemin, 1 px çizgi, 4 px köşe, gölgesiz.
class TCard extends StatelessWidget {
  const TCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.borderColor});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.paper,
        borderRadius: Shape.r4,
        border: Border.all(color: borderColor ?? c.line),
      ),
      child: child,
    );
  }
}

/// Bölüm başlığı: başlık + sayı + sağda bağlantı.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.count, this.trailing, this.subtitle});
  final String title;
  final String? count;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: title,
                        style: context.t.heading.copyWith(color: c.ink),
                      ),
                      if (count != null)
                        TextSpan(
                          text: '  $count',
                          style: context.t.data.copyWith(color: c.ink3),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: context.t.data.copyWith(color: c.ink2)),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Anahtar–değer satırı (dar etiket solda, tablo rakamlı değer sağda).
class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key, this.detail, this.strong = false, this.divider = true});
  final String label;
  final String value;
  final String? detail;
  final bool strong;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: label,
                    style: (strong ? context.t.dataStrong : context.t.data).copyWith(color: strong ? c.ink : c.ink2),
                  ),
                  if (detail != null)
                    TextSpan(
                      text: '  $detail',
                      style: context.t.small.copyWith(color: c.ink3),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: (strong ? context.t.dataStrong : context.t.data).copyWith(color: c.ink)),
        ],
      ),
    );
  }
}

/// Yatay ayırıcı çizgi.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.vertical = false});
  final bool vertical;

  @override
  Widget build(BuildContext context) =>
      vertical ? Container(width: 1, color: context.c.line) : Container(height: 1, color: context.c.line);
}

/// Şirket monogramı (logo yoksa): baş harfler, `ground` kare.
class Monogram extends StatelessWidget {
  const Monogram(this.name, {super.key, this.size = 36});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.ground,
        borderRadius: Shape.r4,
        border: Border.all(color: c.line),
      ),
      child: Text(
        initials,
        style: context.t.subheading.copyWith(color: c.ink2, fontSize: size * 0.36),
      ),
    );
  }
}

/// Açma/kapama: dikdörtgen ray, kare düğme (yuvarlak hap yok).
class TToggle extends StatelessWidget {
  const TToggle({super.key, required this.value, required this.onChanged, this.semanticLabel});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      toggled: value,
      child: Pressable(
        onTap: () => onChanged(!value),
        semanticLabel: semanticLabel,
        button: false,
        builder: (context, s) => FocusRing(
          visible: s.focused,
          child: SizedBox(
            width: 44,
            height: context.isPointerPlatform ? 24 : 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 38,
                height: 22,
                padding: const EdgeInsets.all(3),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(color: value ? c.sea : c.line, borderRadius: Shape.r2),
                child: Container(width: 16, height: 16, color: value ? c.onSea : c.paper),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ayar satırı: başlık + açıklama solda, denetim sağda.
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.title, this.body, required this.control, this.divider = true});
  final String title;
  final String? body;
  final Widget control;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.t.bodyStrong.copyWith(color: c.ink)),
                if (body != null) Text(body!, style: context.t.data.copyWith(color: c.ink2)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          control,
        ],
      ),
    );
  }
}

/// Klavye kısayolu ipucu: macOS'ta ⌘ simgesi (yazı tipinde ⌘ yok, ikonla
/// çizilir), diğer platformlarda `Ctrl`.
class ShortcutHint extends StatelessWidget {
  const ShortcutHint(this.keyLabel, {super.key, this.color, this.boxed = true});
  final String keyLabel;
  final Color? color;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = color ?? c.ink3;
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    final style = context.t.small.copyWith(color: fg);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mac) Icon(Icons.keyboard_command_key_sharp, size: 11, color: fg) else Text('Ctrl ', style: style),
        Text(keyLabel, style: style),
      ],
    );
    if (!boxed) return row;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: Shape.r2,
      ),
      child: row,
    );
  }
}
