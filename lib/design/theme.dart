import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

ThemeData kasvoTheme(Brightness brightness) {
  final t = brightness == Brightness.light
      ? KasvoTokens.light
      : KasvoTokens.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: KasvoTokens.light.ink,
        brightness: brightness,
      ).copyWith(
        primary: t.action,
        onPrimary: t.onAction,
        secondary: t.accent,
        onSecondary: t.onAccent,
        surface: t.surface,
        onSurface: t.ink,
        onSurfaceVariant: t.inkMuted,
        outlineVariant: t.hairline,
        error: t.warn,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.ground,
    fontFamily: 'Inter',
    extensions: [t],
  );
}
