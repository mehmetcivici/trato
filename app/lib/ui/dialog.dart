import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/theme.dart';
import 'button.dart';

/// Onay penceresi: başlık, açıklama, iki dikdörtgen düğme. Açılır katman
/// olduğu için gölgelidir (BRIEF: gölge yalnız açılır katmanlarda).
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    builder: (context) => TDialog(
      title: title,
      body: Text(body, style: context.t.body.copyWith(color: context.c.ink2)),
      actions: [
        TButton(
          label: context.l.cancel,
          kind: TButtonKind.secondary,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        TButton(
          label: confirmLabel,
          kind: danger ? TButtonKind.danger : TButtonKind.primary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  return result ?? false;
}

class TDialog extends StatelessWidget {
  const TDialog({super.key, required this.title, required this.body, required this.actions, this.width = 440});
  final String title;
  final Widget body;
  final List<Widget> actions;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: context.t.heading.copyWith(color: c.ink)),
              const SizedBox(height: 8),
              Flexible(child: SingleChildScrollView(child: body)),
              const SizedBox(height: 18),
              Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
            ],
          ),
        ),
      ),
    );
  }
}

/// Alt sayfa (mobil) / pencere (geniş): aynı içerik iki biçimde.
Future<T?> showSheetOrDialog<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final wide = MediaQuery.sizeOf(context).width >= 600;
  if (wide) {
    return showDialog<T>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.32),
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: context.t.heading.copyWith(color: context.c.ink)),
                const SizedBox(height: 14),
                Flexible(child: SingleChildScrollView(child: builder(context))),
              ],
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(width: 32, height: 3, color: context.c.line, margin: const EdgeInsets.only(bottom: 12)),
          ),
          Text(title, style: context.t.heading.copyWith(color: context.c.ink)),
          const SizedBox(height: 14),
          Flexible(child: SingleChildScrollView(child: builder(context))),
        ],
      ),
    ),
  );
}
