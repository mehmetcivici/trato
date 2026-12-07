import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Etkileşim durumu: üzerine gelme, basılı, klavye odağı.
@immutable
class PressState {
  const PressState({this.hovered = false, this.pressed = false, this.focused = false, this.enabled = true});
  final bool hovered;
  final bool pressed;
  final bool focused;
  final bool enabled;
}

/// Bütün tıklanabilir bileşenlerin temeli: fare imleci, üzerine gelme,
/// klavye odağı (Enter/Space), sağ tık / uzun basma. Dalga efekti yok;
/// durum, çizen bileşene [PressState] olarak verilir.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.builder,
    this.onTap,
    this.onSecondaryTap,
    this.onLongPress,
    this.semanticLabel,
    this.button = true,
    this.selected,
    this.focusNode,
    this.autofocus = false,
    this.cursor,
  });

  final Widget Function(BuildContext context, PressState state) builder;
  final VoidCallback? onTap;

  /// Sağ tık (masaüstü) — konum ile.
  final void Function(Offset globalPosition)? onSecondaryTap;
  final void Function(Offset globalPosition)? onLongPress;
  final String? semanticLabel;
  final bool button;
  final bool? selected;
  final FocusNode? focusNode;
  final bool autofocus;
  final MouseCursor? cursor;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  Offset _lastDown = Offset.zero;

  bool get _enabled => widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final state = PressState(
      hovered: _hovered && _enabled,
      pressed: _pressed && _enabled,
      focused: _focused,
      enabled: _enabled,
    );
    return Semantics(
      button: widget.button,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        enabled: _enabled,
        mouseCursor: widget.cursor ?? (_enabled ? SystemMouseCursors.click : SystemMouseCursors.basic),
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled
              ? (d) => setState(() {
                  _pressed = true;
                  _lastDown = d.globalPosition;
                })
              : null,
          onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
          onTap: widget.onTap,
          onSecondaryTapUp: widget.onSecondaryTap == null ? null : (d) => widget.onSecondaryTap!(d.globalPosition),
          onLongPressStart: widget.onLongPress == null ? null : (d) => widget.onLongPress!(d.globalPosition),
          onLongPress: widget.onLongPress == null ? null : () {},
          child: widget.builder(context, state),
        ),
      ),
    );
  }

  Offset get lastDown => _lastDown;
}

/// Odak halkası: 2 px `sea`, 2 px boşlukla (web `:focus-visible` ile aynı).
class FocusRing extends StatelessWidget {
  const FocusRing({super.key, required this.visible, required this.child, this.color});
  final bool visible;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!visible) return child;
    return CustomPaint(foregroundPainter: _RingPainter(color ?? Theme.of(context).colorScheme.primary), child: child);
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius((Offset.zero & size).inflate(3), const Radius.circular(6));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
