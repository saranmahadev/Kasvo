import 'package:material_ui/material_ui.dart';

/// Kasvo colours. Screens never write a colour: they read these.
/// See specs/01-design-system.md.
@immutable
class KasvoTokens extends ThemeExtension<KasvoTokens> {
  const KasvoTokens({
    required this.ground,
    required this.surface,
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
    required this.heroEnd,
    required this.onHero,
    required this.warn,
    required this.categories,
  });

  final Color ground, surface, hairline, ink, inkMuted;
  final Color action, onAction, accent, onAccent, link, tint;
  final Color hero, heroEnd, onHero, warn;

  /// What a category is drawn in: the mark, then the tile behind it. A
  /// category stores which of these it is.
  final List<(Color, Color)> categories;

  static const light = KasvoTokens(
    ground: Color(0xFFF6FAF8),
    surface: Color(0xFFFFFFFF),
    hairline: Color(0xFFE3ECE8),
    ink: Color(0xFF10231D),
    inkMuted: Color(0xFF52665F),
    action: Color(0xFF087F5B),
    onAction: Color(0xFFFFFFFF),
    accent: Color(0xFF20C997),
    onAccent: Color(0xFF04231A),
    link: Color(0xFF087F5B),
    tint: Color(0xFFE3F8EF),
    hero: Color(0xFF087F5B),
    heroEnd: Color(0xFF0A5F49),
    onHero: Color(0xFFFFFFFF),
    warn: Color(0xFFC2410C),
    categories: [
      (Color(0xFFB4390B), Color(0xFFFFEDD5)),
      (Color(0xFF1F6F2B), Color(0xFFD3F9D8)),
      (Color(0xFF1C5FC4), Color(0xFFDBEAFE)),
      (Color(0xFF7A5600), Color(0xFFFFF3BF)),
      (Color(0xFF6D28D9), Color(0xFFEDE4FF)),
      (Color(0xFFA61E6E), Color(0xFFFFDEEB)),
      (Color(0xFF0C655E), Color(0xFFCCFBF1)),
      (Color(0xFFB02525), Color(0xFFFFE3E3)),
      (Color(0xFF3730A3), Color(0xFFE0E7FF)),
      (Color(0xFF0A6272), Color(0xFFC5F6FA)),
      (Color(0xFF7A4E28), Color(0xFFF3E6D8)),
      (Color(0xFF424B54), Color(0xFFE9ECEF)),
    ],
  );

  static const dark = KasvoTokens(
    ground: Color(0xFF0C1411),
    surface: Color(0xFF16211D),
    hairline: Color(0xFF28372F),
    ink: Color(0xFFECF6F2),
    inkMuted: Color(0xFFA6BCB4),
    action: Color(0xFF38D9A9),
    onAction: Color(0xFF04231A),
    accent: Color(0xFF38D9A9),
    onAccent: Color(0xFF04231A),
    link: Color(0xFF63E6BE),
    tint: Color(0xFF153C30),
    hero: Color(0xFF0B6B4E),
    heroEnd: Color(0xFF08402F),
    onHero: Color(0xFFFFFFFF),
    warn: Color(0xFFFFA94D),
    categories: [
      (Color(0xFFFFA94D), Color(0xFF47270F)),
      (Color(0xFF8CE99A), Color(0xFF12402F)),
      (Color(0xFF74C0FC), Color(0xFF12314F)),
      (Color(0xFFFFD43B), Color(0xFF423508)),
      (Color(0xFFC4ADFF), Color(0xFF2C2152)),
      (Color(0xFFFAA2C1), Color(0xFF45192F)),
      (Color(0xFF63E6BE), Color(0xFF0F3B34)),
      (Color(0xFFFFA8A8), Color(0xFF4A1D1D)),
      (Color(0xFFB4C2FF), Color(0xFF23265A)),
      (Color(0xFF66D9E8), Color(0xFF0C3A45)),
      (Color(0xFFE5C3A0), Color(0xFF3D2C1C)),
      (Color(0xFFCED4DA), Color(0xFF2B3137)),
    ],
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
const logoPaper = Color(0xFFF6FAF8);
const logoGlass = Color(0xDBEFF6F2);
const logoEdge = Color(0xFFFFFFFF);
const logoShadow = Color(0xFF0B2A22);
const logoInk = Color(0xFF0A5F49);
const logoMid = Color(0xFF087F5B);
const logoAccent = Color(0xFF20C997);

/// Inner and outer colour of each soft orb behind the mark.
const logoOrbs = [
  (Color(0xFF8CE9C8), Color(0xFF20C997)),
  (Color(0xFF2E9E77), Color(0xFF087F5B)),
  (Color(0xFFFBE3B4), Color(0xFFF2C879)),
];
