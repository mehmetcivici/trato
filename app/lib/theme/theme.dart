import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'tokens.dart';
import 'type.dart';

export 'tokens.dart';
export 'type.dart';

/// Material yalnız altyapı olarak kullanılır (metin seçimi, açılır menü,
/// kaydırma çubuğu); görünür bileşenler `lib/ui/` altındaki kendi
/// bileşenlerimizdir. Bu yüzden dalga efekti, yükselti ve hap köşe kapalıdır.
ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? TratoColors.dark : TratoColors.light;
  const t = TratoType.instance;

  TextStyle ink(TextStyle s) => s.copyWith(color: c.ink);

  final textTheme = TextTheme(
    displayLarge: ink(t.display),
    displayMedium: ink(t.display),
    displaySmall: ink(t.display),
    headlineLarge: ink(t.title),
    headlineMedium: ink(t.title),
    headlineSmall: ink(t.title),
    titleLarge: ink(t.title),
    titleMedium: ink(t.heading),
    titleSmall: ink(t.subheading),
    bodyLarge: ink(t.body),
    bodyMedium: ink(t.body),
    bodySmall: ink(t.data),
    labelLarge: ink(t.button),
    labelMedium: ink(t.label),
    labelSmall: ink(t.small),
  );

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.sea,
    onPrimary: c.onSea,
    secondary: c.sea,
    onSecondary: c.onSea,
    tertiary: c.tag,
    onTertiary: c.onTag,
    error: c.signal,
    onError: c.onSea,
    surface: c.paper,
    onSurface: c.ink,
    onSurfaceVariant: c.ink2,
    outline: c.line,
    outlineVariant: c.line,
    surfaceContainerLowest: c.paper,
    surfaceContainerLow: c.paper,
    surfaceContainer: c.paper,
    surfaceContainerHigh: c.paper,
    surfaceContainerHighest: c.ground,
    surfaceTint: Colors.transparent,
    shadow: const Color(0xFF000000),
  );

  const overlayShape = RoundedRectangleBorder(borderRadius: Shape.r4);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: TratoType.family,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    scaffoldBackgroundColor: c.ground,
    canvasColor: c.paper,
    dividerColor: c.line,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    hoverColor: c.hover,
    focusColor: c.seaWash,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    extensions: [c, t],
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.sea,
      selectionColor: c.sea.withValues(alpha: 0.22),
      selectionHandleColor: c.sea,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      shape: overlayShape.copyWith(side: BorderSide(color: c.line)),
      textStyle: ink(t.body),
      labelTextStyle: WidgetStatePropertyAll(ink(t.body)),
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.paper),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shape: WidgetStatePropertyAll(overlayShape.copyWith(side: BorderSide(color: c.line))),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: c.ink, borderRadius: Shape.r2),
      textStyle: t.label.copyWith(color: c.paper),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      waitDuration: const Duration(milliseconds: 500),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: overlayShape,
      titleTextStyle: ink(t.title),
      contentTextStyle: ink(t.body),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: c.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Shape.radius))),
      showDragHandle: false,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(Shape.radiusTag),
      thumbColor: WidgetStatePropertyAll(c.lineStrong),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.sea,
      linearTrackColor: c.seaWash,
      refreshBackgroundColor: c.paper,
    ),
    iconTheme: IconThemeData(color: c.ink2, size: 20),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: t.body.copyWith(color: c.paper),
      behavior: SnackBarBehavior.floating,
      shape: overlayShape,
      elevation: 4,
      actionTextColor: c.tag,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}

extension TratoThemeX on BuildContext {
  TratoColors get c => Theme.of(this).extension<TratoColors>()!;
  TratoType get t => TratoType.instance;

  /// Masaüstünde fare: denetimler 36 dp; dokunmatikte ≥44 dp.
  bool get isPointerPlatform {
    switch (Theme.of(this).platform) {
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return true;
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return false;
    }
  }

  double get controlHeight => isPointerPlatform ? 36 : 44;

  /// Kısayol ön eki: macOS `⌘`, diğerleri `Ctrl `.
  String get shortcutModifier => Theme.of(this).platform == TargetPlatform.macOS ? '⌘' : 'Ctrl ';
}
