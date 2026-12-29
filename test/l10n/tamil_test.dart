import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/l10n/tamil.dart';
import 'package:kasvo/l10n/tr.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kasvo/data/ledger.dart';

import '../support/harness.dart';

/// The English strings written inside each `tr(` or `trf(` call.
Iterable<String> keysIn(String source) sync* {
  final token = RegExp(
    r'''//[^\n]*|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|\s+|[^'"\s/]+|/''',
  );
  for (final call in RegExp(r'\btrf?\(').allMatches(source)) {
    var at = call.end, depth = 0;
    String? text;
    var stop = false;
    while (!stop && at < source.length) {
      final t = token.matchAsPrefix(source, at)!.group(0)!;
      at += t.length;
      if (t.startsWith("'") || t.startsWith('"')) {
        text = (text ?? '') + t.substring(1, t.length - 1);
        continue;
      }
      if (t.trim().isEmpty || t.startsWith('//')) continue;
      for (final c in t.split('')) {
        if ('([{'.contains(c)) depth++;
        if (')]}'.contains(c) && --depth < 0) stop = true;
        if (c == ',' && depth == 0) stop = true;
        if (stop) break;
      }
      if (text != null) yield text;
      text = null;
    }
    if (text != null) yield text;
  }
}

Iterable<String> artworkWords() sync* {
  final all = jsonDecode(File('assets/backgrounds.json').readAsStringSync());
  for (final b in all as List) {
    yield (b as Map)['name'] as String;
    yield b['group'] as String;
  }
}

List<String> places(String s) =>
    [for (final m in RegExp(r'\{\w+\}').allMatches(s)) m[0]!]..sort();

void main() {
  tearDown(() => language = 'en');

  test('LANG-1 every string has Tamil', () {
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File ||
          !f.path.endsWith('.dart') ||
          f.path.endsWith('.g.dart') ||
          f.path.contains('l10n')) {
        continue;
      }
      for (final key in keysIn(f.readAsStringSync())) {
        final plain = key.replaceAll(r'\$', r'$');
        if (!tamil.containsKey(plain)) missing.add(plain);
      }
    }
    missing.addAll(artworkWords().where((w) => !tamil.containsKey(w)));
    expect(missing, isEmpty);
    for (final MapEntry(:key, :value) in tamil.entries) {
      expect(places(value), places(key), reason: key);
    }
  });

  test('LANG-1 no Tamil is left over from removed words', () {
    // Adjacent literals join, as they do in Dart.
    final literal = RegExp(r'''"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*' ''');
    final run = RegExp('(?:(?:${literal.pattern.trim()})\\s*)+');
    final written = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart') || f.path.contains('l10n')) {
        continue;
      }
      for (final m in run.allMatches(f.readAsStringSync())) {
        final parts = [
          for (final p in literal.allMatches('${m[0]!} '))
            p[0]!.trim().substring(1, p[0]!.trim().length - 1),
        ];
        written
          ..addAll(parts)
          ..add(parts.join());
      }
    }
    // Names that come with the artwork.
    written.addAll(artworkWords());
    String plain(String s) => s.replaceAll(r'\$', r'$').replaceAll(r"\'", "'");
    final known = written.map(plain).toSet();
    expect([
      for (final key in tamil.keys)
        if (!known.contains(key)) key,
    ], isEmpty);
  });

  testWidgets('LANG-2 changing the language', (t) async {
    final h = Harness();
    await h.start(t);
    await h.deps.setLanguage('ta');
    await t.pumpAndSettle();
    expect(find.text('இன்று'), findsWidgets);
    expect((await h.ledger.categories()).first.name, 'உணவு');
    await h.deps.setLanguage('en');
    await t.pumpAndSettle();
    expect((await h.ledger.categories()).first.name, 'Food');
  });

  testWidgets('LANG-3 screens fit in Tamil', (t) async {
    final h = Harness();
    await h.ledger.setSetting('language', 'ta');
    await h.start(t);
    for (final tab in ['activity', 'shared', 'money', 'home']) {
      await tapAndSettle(t, find.byKey(Key('tab-$tab')));
    }
    await tapAndSettle(t, find.byKey(const Key('add')));
    Navigator.of(t.element(find.byKey(const Key('save')))).pop();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    await tapAndSettle(t, find.byKey(const Key('reports')));
    Navigator.of(t.element(find.byKey(const Key('pdf')))).pop();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('calendar')));
    Navigator.of(t.element(find.byKey(const Key('day-1')))).pop();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('tab-home')));
    await tapAndSettle(t, find.byKey(const Key('profile')));
    expect(find.text(tamil['Profile']!), findsOneWidget);
  });
}
