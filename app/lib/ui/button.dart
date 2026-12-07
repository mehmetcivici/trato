import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'pressable.dart';

enum TButtonKind {
  /// Dolu `sea`: ekrandaki tek birincil eylem.
  primary,

  /// Çizgili: ikincil eylem.
  secondary,

  /// Zeminsiz `sea` metin: satır içi bağlantı eylemi.
  ghost,

  /// Çizgili, `signal` metin: ret / iptal.
  danger,
}

/// Dikdörtgen düğme (4 px köşe). Masaüstünde 36 dp, dokunmatikte 44 dp.
class TButton extends StatelessWidget {
  const TButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = TButtonKind.primary,
    this.icon,
    this.trailingIcon,
    this.small = false,
    this.expand = false,
    this.loading = false,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  final TButtonKind kind;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool small;
  final bool expand;
  final bool loading;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final height = small ? context.controlHeight - 8 : context.controlHeight;
    final enabled = onPressed != null && !loading;

    Widget button = Pressable(
      onTap: enabled ? onPressed : null,
      semanticLabel: label,
      builder: (context, s) {
        final (Color bg, Color fg, Color? border) = switch (kind) {
          TButtonKind.primary => (s.pressed ? c.seaDeep : (s.hovered ? c.seaDeep : c.sea), c.onSea, null),
          TButtonKind.secondary => (
            s.pressed ? c.ground : (s.hovered ? c.hover : c.paper),
            c.ink,
            s.hovered ? c.lineStrong : c.line,
          ),
          TButtonKind.ghost => (s.pressed ? c.seaWash : (s.hovered ? c.hover : Colors.transparent), c.seaText, null),
          TButtonKind.danger => (
            s.pressed ? c.signalWash : (s.hovered ? c.hover : c.paper),
            c.signal,
            s.hovered ? c.signal : c.line,
          ),
        };
        final textStyle = (small ? context.t.label.copyWith(fontSize: 13) : context.t.button).copyWith(color: fg);
        final iconSize = small ? 16.0 : 18.0;
        return FocusRing(
          visible: s.focused,
          child: Opacity(
            opacity: enabled || loading ? 1 : 0.45,
            child: Container(
              height: height,
              padding: EdgeInsets.symmetric(horizontal: kind == TButtonKind.ghost ? 8 : (small ? 10 : 14)),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: Shape.r4,
                border: border == null ? null : Border.all(color: border),
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 1.6, color: fg),
                      ),
                    )
                  else if (icon != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(icon, size: iconSize, color: fg),
                    ),
                  Flexible(
                    child: Text(label, style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (trailingIcon != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(trailingIcon, size: iconSize, color: fg),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (tooltip != null) button = Tooltip(message: tooltip, child: button);
    return button;
  }
}

/// Kare ikon düğmesi; ipucu zorunlu (erişilebilirlik ve masaüstü).
class TIconButton extends StatelessWidget {
  const TIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.bordered = false,
    this.filled = false,
    this.badge,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;
  final bool bordered;

  /// Dolu `sea` (birincil eylem, ör. telefonda gönder).
  final bool filled;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = context.controlHeight;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onPressed,
        semanticLabel: tooltip,
        selected: selected,
        builder: (context, s) => FocusRing(
          visible: s.focused,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: filled
                  ? (onPressed == null ? c.sea.withValues(alpha: 0.45) : (s.hovered ? c.seaDeep : c.sea))
                  : (selected ? c.seaWash : (s.hovered ? c.hover : Colors.transparent)),
              borderRadius: Shape.r4,
              border: bordered ? Border.all(color: s.hovered ? c.lineStrong : c.line) : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: filled ? c.onSea : (selected ? c.seaText : (onPressed == null ? c.ink3 : c.ink2)),
                ),
                if (badge != null) Positioned(top: 4, right: 4, child: badge!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Metin bağlantısı ("Ver todo →").
class TLink extends StatelessWidget {
  const TLink({super.key, required this.label, required this.onTap, this.trailing = true});
  final String label;
  final VoidCallback onTap;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: context.isPointerPlatform ? 24 : 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: context.t.label.copyWith(
                  color: c.seaText,
                  fontSize: 13,
                  decoration: s.hovered ? TextDecoration.underline : null,
                  decorationColor: c.seaText,
                ),
              ),
              if (trailing) Icon(Icons.chevron_right_sharp, size: 16, color: c.seaText),
            ],
          ),
        ),
      ),
    );
  }
}
