import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/breakpoints.dart';
import '../l10n/l10n.dart';
import '../theme/theme.dart';
import 'basics.dart';
import 'button.dart';
import 'icons.dart';

/// Kabuğun kök ekran başlıklarının sağ ucuna koyduğu ek (telefonda bildirim
/// zili). Yalnız geri düğmesi olmayan (kök) başlıklarda görünür.
class HeaderExtras extends InheritedWidget {
  const HeaderExtras({super.key, required this.trailing, required super.child});
  final Widget trailing;

  static HeaderExtras? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HeaderExtras>();

  @override
  bool updateShouldNotify(HeaderExtras old) => old.trailing != trailing;
}

/// Bölme / ekran başlığı: `paper` zemin, alt çizgi, 56 dp.
class PaneHeader extends StatelessWidget {
  const PaneHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.leading,
    this.titleWidget,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final Widget? leading;
  final Widget? titleWidget;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final extra = onBack == null ? HeaderExtras.maybeOf(context)?.trailing : null;
    return Container(
      height: 56,
      padding: EdgeInsets.only(left: onBack != null ? 4 : 16, right: 8),
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          if (onBack != null) TIconButton(icon: AppIcons.back, tooltip: context.l.back, onPressed: onBack),
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child:
                titleWidget ??
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.t.heading.copyWith(color: c.ink),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.t.small.copyWith(color: c.ink2, fontSize: 12),
                      ),
                  ],
                ),
          ),
          ...actions,
          ?extra,
        ],
      ),
    );
  }
}

/// Ana/detay düzeni. Darda yalnız [detail] (iç gezgin) görünür; geniş ekranda
/// solda sabit [master] + sağda [detail]. Esc, [onEscape]'i çağırır.
class MasterDetail extends StatelessWidget {
  const MasterDetail({super.key, required this.master, required this.detail, this.masterWidth = 360, this.onEscape});

  final Widget master;
  final Widget detail;
  final double masterWidth;
  final VoidCallback? onEscape;

  @override
  Widget build(BuildContext context) {
    if (LayoutSize.of(context).isCompact) return detail;
    Widget row = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: masterWidth, child: master),
        const Hairline(vertical: true),
        Expanded(child: detail),
      ],
    );
    if (onEscape != null) {
      row = CallbackShortcuts(bindings: {const SingleActivator(LogicalKeyboardKey.escape): onEscape!}, child: row);
    }
    return row;
  }
}

/// İçerik genişliğini sınırlar (çok geniş pencerede okunur satır boyu).
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 1180});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
