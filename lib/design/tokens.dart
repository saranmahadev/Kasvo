import 'package:material_ui/material_ui.dart';

/// Kasvo colours. Screens never write a colour: they read these.
/// See specs/01-design-system.md.
@immutable
class KasvoTokens extends ThemeExtension<KasvoTokens> {
  const KasvoTokens({
    required this.ground,
    required this.surface,
    required this.surfaceAlt,
    required this.hairline,
    required this.ink,
    required this.inkMuted,
    required this.action,
    required this.onAction,
    required this.accent,
    required this.onAccent,
    required this.link,
    required this.tint,
    required this.hero,
    required this.onHero,
    required this.warn,
    required this.warnTint,
  });

  final Color ground, surface, surfaceAlt, hairline, ink, inkMuted;
  final Color action, onAction, accent, onAccent, link, tint;
  final Color hero, onHero, warn, warnTint;

  static const light = KasvoTokens(
    ground: Color(0xFFF5F7F2),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEDF2EC),
    hairline: Color(0xFFDDE5DF),
    ink: Color(0xFF123C32),
    inkMuted: Color(0xFF4A6159),
    action: Color(0xFF123C32),
    onAction: Color(0xFFFFFFFF),
    accent: Color(0xFF55B89A),
    onAccent: Color(0xFF0C2B23),
    link: Color(0xFF1D6B53),
    tint: Color(0xFFE3F2EC),
    hero: Color(0xFF123C32),
    onHero: Color(0xFFFFFFFF),
    warn: Color(0xFF9A3D1B),
    warnTint: Color(0xFFFBEAE2),
  );

  static const dark = KasvoTokens(
    ground: Color(0xFF0E1512),
    surface: Color(0xFF17211D),
    surfaceAlt: Color(0xFF1F2C27),
    hairline: Color(0xFF2C3D36),
    ink: Color(0xFFE7F1EC),
    inkMuted: Color(0xFFA3B8AF),
    action: Color(0xFF55B89A),
    onAction: Color(0xFF08231C),
    accent: Color(0xFF55B89A),
    onAccent: Color(0xFF08231C),
    link: Color(0xFF7FD0B5),
    tint: Color(0xFF1D382F),
    hero: Color(0xFF123C32),
    onHero: Color(0xFFFFFFFF),
    warn: Color(0xFFF2A98A),
    warnTint: Color(0xFF3D251B),
  );

  @override
  KasvoTokens copyWith() => this;

  @override
  KasvoTokens lerp(ThemeExtension<KasvoTokens>? other, double t) =>
      t < 0.5 || other is! KasvoTokens ? this : other;
}

extension TokensX on BuildContext {
  KasvoTokens get tokens => Theme.of(this).extension<KasvoTokens>()!;
}

/// The logo keeps its own colours in light and dark.
const logoPaper = Color(0xFFF5F7F2);
const logoGlass = Color(0xDBEFF6F2);
const logoEdge = Color(0xFFFFFFFF);
const logoShadow = Color(0xFF0B2A22);
const logoInk = Color(0xFF123C32);
const logoMid = Color(0xFF1D6B53);
const logoAccent = Color(0xFF55B89A);

/// Inner and outer colour of each soft orb behind the mark.
const logoOrbs = [
  (Color(0xFF8FD9C0), Color(0xFF55B89A)),
  (Color(0xFF2E8267), Color(0xFF1D6B53)),
  (Color(0xFFFBE3B4), Color(0xFFF2C879)),
];
