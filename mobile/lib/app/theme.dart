import 'package:material_ui/material_ui.dart';

import 'design_tokens.g.dart';

ThemeData moneyTheme(Brightness brightness) {
  final tokens = brightness == Brightness.dark ? darkTokens : lightTokens;
  final theme = ThemeData(
    brightness: brightness,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: tokens.band,
    colorScheme: ColorScheme.fromSeed(
      seedColor: tokens.accent,
      brightness: brightness,
      primary: tokens.accent,
      onPrimary: tokens.onAccent,
      surface: tokens.surface,
      onSurface: tokens.text,
      onSurfaceVariant: tokens.muted,
      outline: tokens.dividerStrong,
      outlineVariant: tokens.divider,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.surface,
      foregroundColor: tokens.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 4,
      toolbarHeight: 60,
      titleTextStyle: TextStyle(
        color: tokens.text,
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w600,
        fontFamily: 'Inter',
      ),
    ),
    dividerColor: tokens.divider,
    extensions: [tokens],
  );
  return theme.copyWith(
    textTheme: theme.textTheme.copyWith(
      bodyLarge: theme.textTheme.bodyLarge?.copyWith(
        fontSize: 16,
        letterSpacing: 0,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
