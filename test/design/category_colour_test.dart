import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/reports.dart';
import 'package:kasvo/design/tokens.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import '../support/schema_v1.dart';
import 'theme_test.dart' show contrast;

Color avatarOf(WidgetTester t, String title) => t
    .widget<CircleAvatar>(
      find.descendant(
        of: find.ancestor(
          of: find.text(title),
          matching: find.byType(ListTile),
        ),
        matching: find.byType(CircleAvatar),
      ),
    )
    .backgroundColor!;

void main() {
  test('THEME-2 twelve readable category colours', () {
    for (final t in [KasvoTokens.light, KasvoTokens.dark]) {
      expect(t.categories, hasLength(12));
      expect({for (final (fg, _) in t.categories) fg}, hasLength(12));
      for (final (i, (fg, bg)) in t.categories.indexed) {
        expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$i');
      }
    }
  });

  test('THEME-3 defaults differ and a new one takes the least used', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final seeded = await h.ledger.categories();
    expect({for (final c in seeded) c.color}, hasLength(seeded.length));
    final used = [for (final c in seeded) c.color];
    final id = await h.ledger.addCategory('Rent', icon: 'home');
    final rent = (await h.ledger.categories()).firstWhere((c) => c.id == id);
    expect(used, isNot(contains(rent.color)));
    await h.db.close();
  });

  test('THEME-4 a 1.0.5 database gains colours', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => schemaV1(raw, [
          "INSERT INTO category VALUES ('a','Food','food',1,0,NULL,NULL)",
          "INSERT INTO category VALUES ('b','Travel','travel',1,1,NULL,NULL)",
        ]),
      ),
    );
    final ledger = Ledger(db);
    final all = await ledger.categories();
    expect([for (final c in all) c.name], ['Food', 'Travel']);
    expect([for (final c in all) c.color], [0, 1]);
    await db.close();
  });

  testWidgets('THEME-5 rows show the colour and the form changes it', (
    t,
  ) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(1000000),
    );
    final food = (await h.ledger.categories()).firstWhere(
      (c) => c.icon == 'food',
    );
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(500), bank, categoryId: food.id),
    );
    final report = await h.ledger.breakdown(
      h.ledger.today,
      h.ledger.today,
      GroupBy.category,
    );
    expect(report.colours[food.name], food.color);

    await h.start(t);
    const light = KasvoTokens.light;
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    expect(avatarOf(t, food.name), light.categories[food.color].$2);

    await tapAndSettle(t, find.byKey(const Key('tab-home')));
    await tapAndSettle(t, find.byKey(const Key('profile')));
    await tapAndSettle(t, find.text('Categories'));
    await tapAndSettle(t, find.text(food.name));
    await tapAndSettle(t, find.byKey(const Key('colour-7')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(avatarOf(t, food.name), light.categories[7].$2);
    await h.db.close();
  });

  test('THEME-6 colours live in the tokens', () {
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.endsWith('tokens.dart'))
          if (f.readAsStringSync().contains(
            RegExp(r'Color\(0x|Colors\.(?!transparent)'),
          ))
            f.path,
    ];
    expect(offenders, isEmpty);
  });
}
