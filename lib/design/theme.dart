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
    // Cues are ours to give; the system click would double them.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(enableFeedback: false),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(enableFeedback: false),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(enableFeedback: false),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(enableFeedback: false),
    ),
    listTileTheme: const ListTileThemeData(enableFeedback: false),
  );
}
