import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/design/theme.dart';
import 'package:kasvo/design/tokens.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  test('FND-2 THEME-1 themes carry the design palette', () {
    final light = kasvoTheme(Brightness.light).extension<KasvoTokens>()!;
    final dark = kasvoTheme(Brightness.dark).extension<KasvoTokens>()!;
    expect(light.ink, const Color(0xFF10231D));
    expect(light.ground, const Color(0xFFF6FAF8));
    expect(light.action, const Color(0xFF087F5B));
    expect(light.accent, const Color(0xFF20C997));
    expect(dark.ground, const Color(0xFF0C1411));
  });

  test('FND-2 text pairs reach 4.5:1 in both themes', () {
    for (final t in [KasvoTokens.light, KasvoTokens.dark]) {
      final pairs = <String, (Color, Color)>{
        'ink on ground': (t.ink, t.ground),
        'ink on surface': (t.ink, t.surface),
        'muted on ground': (t.inkMuted, t.ground),
        'link on ground': (t.link, t.ground),
        'link on surface': (t.link, t.surface),
        'action': (t.onAction, t.action),
        'accent': (t.onAccent, t.accent),
        'hero': (t.onHero, t.hero),
        'hero end': (t.onHero, t.heroEnd),
        'warn': (t.warn, t.surface),
        'tint': (t.ink, t.tint),
      };
      pairs.forEach((name, p) {
        expect(contrast(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: name);
      });
    }
  });
}
