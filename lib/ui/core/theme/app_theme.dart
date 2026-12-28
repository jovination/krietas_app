import 'package:material_ui/material_ui.dart';

import '../motion.dart';

import 'palette.dart';
import 'type.dart';

abstract final class AppTheme {
  static ThemeData of(Brightness brightness) {
    final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
    return ThemeData(
      brightness: brightness,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: p.page,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final p in TargetPlatform.values) p: const KTransitions(),
        },
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Brand.green,
        brightness: brightness,
        primary: Brand.green,
        onPrimary: Colors.black,
        surface: p.page,
        onSurface: p.ink,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.ink,
        selectionColor: Brand.green.withValues(alpha: .45),
        selectionHandleColor: Brand.green,
      ),
      textTheme: TextTheme(bodyMedium: r(14).copyWith(color: p.ink)),
      extensions: [p],
    );
  }
}
