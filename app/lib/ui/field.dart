import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/numbers.dart';
import '../theme/theme.dart';
import 'basics.dart';
import 'icons.dart';
import 'pressable.dart';

InputDecoration _decoration(BuildContext context, {String? hint, Widget? prefix, Widget? suffix, bool dense = false}) {
  final c = context.c;
  OutlineInputBorder b(Color color, [double w = 1]) => OutlineInputBorder(
    borderRadius: Shape.r4,
    borderSide: BorderSide(color: color, width: w),
  );
  return InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: context.t.body.copyWith(color: c.ink3),
    filled: true,
    fillColor: c.paper,
    hoverColor: Colors.transparent,
    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 8 : (context.isPointerPlatform ? 9 : 12)),
    prefixIcon: prefix,
    prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 20),
    suffixIcon: suffix,
    suffixIconConstraints: const BoxConstraints(minWidth: 20, minHeight: 20),
    border: b(c.line),
    enabledBorder: b(c.line),
    focusedBorder: b(c.sea, 1.5),
    errorBorder: b(c.signal),
    focusedErrorBorder: b(c.signal, 1.5),
  );
}

/// Etiketli metin alanı. Etiket alanın üstünde (yüzen etiket yok).
class TField extends StatelessWidget {
  const TField({
    super.key,
    this.label,
    this.controller,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.onSubmitted,
    this.suffix,
    this.textAlign = TextAlign.start,
    this.focusNode,
    this.errorText,
    this.obscure = false,
    this.autofillHints,
  });

  final bool obscure;
  final Iterable<String>? autofillHints;
  final String? label;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;
  final TextAlign textAlign;
  final FocusNode? focusNode;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLines: maxLines,
      minLines: minLines,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textAlign: textAlign,
      obscureText: obscure,
      autocorrect: !obscure,
      enableSuggestions: !obscure,
      autofillHints: autofillHints,
      style: keyboardType?.index == TextInputType.number.index
          ? context.t.dataStrong.copyWith(color: c.ink, fontSize: 14)
          : context.t.body.copyWith(color: c.ink),
      decoration: _decoration(context, hint: hint, suffix: suffix).copyWith(errorText: errorText),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label!, style: context.t.label.copyWith(color: c.ink2)),
        const SizedBox(height: 6),
        field,
      ],
    );
  }
}

/// Arama alanı; masaüstünde kısayol ipucu (⌘K / Ctrl K) gösterir.
class TSearchField extends StatelessWidget {
  const TSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.focusNode,
    this.shortcutHint,
    this.clearTooltip,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final String? shortcutHint;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        Widget? suffix;
        if (value.text.isNotEmpty) {
          suffix = Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Tooltip(
              message: clearTooltip ?? '',
              child: Pressable(
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                semanticLabel: clearTooltip,
                builder: (context, s) => SizedBox(
                  width: 32,
                  height: 32,
                  child: Icon(AppIcons.close, size: 16, color: s.hovered ? c.ink : c.ink3),
                ),
              ),
            ),
          );
        } else if (shortcutHint != null && context.isPointerPlatform) {
          suffix = Padding(padding: const EdgeInsets.only(right: 8), child: ShortcutHint(shortcutHint!));
        }
        return SizedBox(
          height: context.controlHeight,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: context.t.body.copyWith(color: c.ink),
            decoration: _decoration(
              context,
              hint: hint,
              prefix: Icon(AppIcons.search, size: 18, color: c.ink3),
              suffix: suffix,
            ),
          ),
        );
      },
    );
  }
}

/// Seçim kutusu: tıklayınca açılır liste (açılır katmanda gölge serbest).
class TSelect<T> extends StatelessWidget {
  const TSelect({
    super.key,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    this.leading,
    this.label,
    this.compact = false,
    this.detailOf,
    this.expand = false,
  });

  /// Bulunduğu genişliği doldurur (form satırlarında).
  final bool expand;

  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final String Function(T)? detailOf;
  final ValueChanged<T> onChanged;
  final Widget? leading;
  final String? label;

  /// Çerçevesiz, satır içi kullanım.
  final bool compact;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset(0, box.size.height + 4), ancestor: overlay);
    final c = context.c;
    final picked = await showMenu<T>(
      context: context,
      position: RelativeRect.fromLTRB(topLeft.dx, topLeft.dy, overlay.size.width - topLeft.dx - box.size.width, 0),
      constraints: BoxConstraints(minWidth: box.size.width, maxWidth: 360),
      items: [
        for (final it in items)
          PopupMenuItem<T>(
            value: it,
            height: context.isPointerPlatform ? 36 : 44,
            child: Row(
              children: [
                SizedBox(width: 22, child: it == value ? Icon(AppIcons.check, size: 16, color: c.seaText) : null),
                Expanded(
                  child: Text(labelOf(it), style: context.t.body.copyWith(color: c.ink)),
                ),
                if (detailOf != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(detailOf!(it), style: context.t.data.copyWith(color: c.ink3)),
                  ),
              ],
            ),
          ),
      ],
    );
    if (picked != null && picked != value) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final control = Pressable(
      onTap: () => _open(context),
      semanticLabel: label ?? labelOf(value),
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: Container(
          height: compact ? null : context.controlHeight,
          constraints: BoxConstraints(minHeight: compact ? (context.isPointerPlatform ? 28 : 44) : 0),
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
          decoration: BoxDecoration(
            color: compact ? (s.hovered ? c.hover : Colors.transparent) : c.paper,
            borderRadius: Shape.r4,
            border: compact ? null : Border.all(color: s.hovered ? c.lineStrong : c.line),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              Flexible(
                fit: expand ? FlexFit.tight : FlexFit.loose,
                child: Text(
                  labelOf(value),
                  style: context.t.bodyStrong.copyWith(color: c.ink, fontSize: compact ? 13 : 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (detailOf != null && !compact) ...[
                const SizedBox(width: 6),
                Text(detailOf!(value), style: context.t.data.copyWith(color: c.ink3)),
              ],
              const SizedBox(width: 2),
              Icon(AppIcons.expand, size: 18, color: c.ink2),
            ],
          ),
        ),
      ),
    );
    if (label == null) return control;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label!, style: context.t.label.copyWith(color: c.ink2)),
        const SizedBox(height: 6),
        control,
      ],
    );
  }
}

/// Dikdörtgen bölümlü seçici (liman, tema, dil).
class TSegmented<T> extends StatelessWidget {
  const TSegmented({
    super.key,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    this.expand = false,
  });

  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final selected = it == value;
      final cell = Pressable(
        onTap: () => onChanged(it),
        selected: selected,
        semanticLabel: labelOf(it),
        builder: (context, s) => FocusRing(
          visible: s.focused,
          child: Container(
            height: context.controlHeight - 2,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? c.ink : (s.hovered ? c.hover : c.paper),
              border: i == 0 ? null : Border(left: BorderSide(color: c.line)),
            ),
            child: Text(
              labelOf(it),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.t.label.copyWith(fontSize: 13, color: selected ? c.paper : c.ink),
            ),
          ),
        ),
      );
      children.add(expand ? Expanded(child: cell) : cell);
    }
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: Shape.r4,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(Shape.radius - 1)),
        child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: children),
      ),
    );
  }
}

/// Miktar girişi: − [ 1.200 ] + ; adım düğmeleri kademe sınırlarına atlar.
class TQtyStepper extends StatefulWidget {
  const TQtyStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.unitLabel,
    this.steps = const [],
    this.min = 1,
    this.format,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final String unitLabel;

  /// Kademe eşikleri; − / + bunlara atlar, aralarında %10 adımlar.
  final List<double> steps;
  final double min;
  final String Function(double)? format;

  @override
  State<TQtyStepper> createState() => _TQtyStepperState();
}

class _TQtyStepperState extends State<TQtyStepper> {
  late final TextEditingController _ctl = TextEditingController(text: _fmt(widget.value));
  final _focus = FocusNode();

  String _fmt(double v) => widget.format?.call(v) ?? v.toStringAsFixed(0);

  @override
  void didUpdateWidget(TQtyStepper old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && old.value != widget.value) _ctl.text = _fmt(widget.value);
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  double _step(int dir) {
    final v = widget.value;
    final stops = [...widget.steps]..sort();
    if (dir > 0) {
      final next = stops.where((s) => s > v).firstOrNull;
      final pct = (v * 1.1 / 10).ceil() * 10.0;
      return next != null && next < pct ? next : pct;
    }
    final prev = stops.reversed.where((s) => s < v).firstOrNull;
    final pct = (v * 0.9 / 10).floor() * 10.0;
    final out = prev != null && prev > pct ? prev : pct;
    return out < widget.min ? widget.min : out;
  }

  /// Yerel ayara göre okur (`core/numbers.dart`: es/tr `2,5`, en `2.5`); ondalık
  /// işareti asla silinmez. Boş, geçersiz ya da belirsiz girdi değeri değiştirmez.
  void _commit() {
    if (!mounted) return;
    final v = tryParseDecimal(_ctl.text, Localizations.localeOf(context).languageCode);
    final accepted = v != null && v > 0 ? (v < widget.min ? widget.min : v) : null;
    if (accepted != null && accepted != widget.value) widget.onChanged(accepted);
    _ctl.text = _fmt(accepted ?? widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final h = context.controlHeight;
    Widget btn(IconData icon, int dir) => Pressable(
      onTap: () => widget.onChanged(_step(dir)),
      builder: (context, s) => Container(
        width: h,
        height: h - 2,
        color: s.hovered ? c.hover : c.paper,
        child: Icon(icon, size: 18, color: c.ink2),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: Shape.r4,
        color: c.paper,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(Shape.radius - 1)),
        child: Row(
          children: [
            btn(AppIcons.remove, -1),
            Container(width: 1, height: h - 2, color: c.line),
            Expanded(
              child: Focus(
                onFocusChange: (f) {
                  if (!f) _commit();
                },
                child: TextField(
                  controller: _ctl,
                  focusNode: _focus,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.right,
                  onSubmitted: (_) => _commit(),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  style: context.t.dataStrong.copyWith(fontSize: 15, color: c.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    suffixText: widget.unitLabel,
                    suffixStyle: context.t.data.copyWith(color: c.ink3),
                  ),
                ),
              ),
            ),
            Container(width: 1, height: h - 2, color: c.line),
            btn(AppIcons.add, 1),
          ],
        ),
      ),
    );
  }
}
