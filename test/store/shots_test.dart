@Tags(['shots'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/budgets.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/profile.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/app/kasvo_app.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/period.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

/// Draws the real app with made-up entries, for the store and the site, to
/// the folder in SHOTS: 1080 x 1920 for the store, 780 x 1688 for the site.
void main() {
  final out = Platform.environment['SHOTS'] ?? 'build/shots';

  setUpAll(() async {
    Future<void> load(String family, String path) => (FontLoader(
      family,
    )..addFont(File(path).readAsBytes().then(ByteData.sublistView))).load();
    await load('Inter', 'assets/fonts/inter.ttf');
    final root = Platform.environment['FLUTTER_ROOT'];
    await load(
      'MaterialIcons',
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  for (final (kind, size, ratio) in [
    ('store', const Size(405, 720), 1080 / 405),
    ('site', const Size(390, 844), 2.0),
  ]) {
    for (final theme in ['light', 'dark']) {
      testWidgets('$kind $theme', (t) async {
        debugDisableShadows = false;
        final h = Harness(now: DateTime(2026, 1, 18, 19, 20));
        const edge = Key('edge');
        t.view.physicalSize = size * ratio;
        t.view.devicePixelRatio = ratio;
        addTearDown(t.view.reset);
        await h.ledger.seedDefaults();
        await h.ledger.setSetting('setup.done', 'yes');
        await h.ledger.setSetting('theme', theme);
        await _fill(h);
        await h.deps.load();
        await t.pumpWidget(
          RepaintBoundary(
            key: edge,
            child: KasvoApp(deps: h.deps),
          ),
        );
        await t.pumpAndSettle();

        Future<void> shot(String name) async {
          final box = t.renderObject<RenderRepaintBoundary>(find.byKey(edge));
          await t.runAsync(() async {
            final image = await box.toImage(pixelRatio: ratio);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$out/$kind/${name}_$theme.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(data!.buffer.asUint8List());
          });
        }

        await shot('home');
        for (final tab in ['activity', 'shared', 'money']) {
          await tapAndSettle(t, find.byKey(Key('tab-$tab')));
          await shot(tab);
        }
        await tapAndSettle(t, find.byKey(const Key('tab-activity')));
        await tapAndSettle(t, find.byTooltip('Reports'));
        await shot('reports');
        await t.pageBack();
        await t.pumpAndSettle();
        await tapAndSettle(t, find.byKey(const Key('add')));
        await typeKeys(t, '240');
        await shot('add');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await tapAndSettle(t, find.byKey(const Key('tab-home')));
        await tapAndSettle(t, find.byKey(const Key('profile')));
        await shot('profile');
        debugDisableShadows = true;
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}

Future<void> _fill(Harness h) async {
  final l = h.ledger;
  Money rs(int rupees) => Money(rupees * 100);
  final cats = {for (final c in await l.categories()) c.name: c.id};
  final bank = await l.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: rs(38400),
  );
  final cash = await l.addAccount(
    name: 'Cash',
    type: AccountType.cash,
    opening: rs(2600),
  );
  final savings = await l.addAccount(
    name: 'Savings',
    type: AccountType.savings,
    opening: rs(84000),
  );
  final meera = await l.addPerson('Meera');
  final arjun = await l.addPerson('Arjun');
  DateTime at(int daysAgo, int hour, [int minute = 0]) =>
      DateTime(2026, 1, 18 - daysAgo, hour, minute);
  Future<void> spend(
    int amount,
    String title,
    String category,
    DateTime when, {
    String? from,
    Map<String, Money> shares = const {},
  }) => l.addTxn(
    TxnDraft.expense(
      rs(amount),
      from ?? bank,
      title: title,
      categoryId: cats[category],
      shares: shares,
      at: when,
    ),
  );
  await l.addTxn(
    TxnDraft.income(rs(62000), bank, title: 'Salary', at: at(17, 9)),
  );
  await spend(1850, 'Weekly groceries', 'Grocery', at(15, 18, 30));
  await spend(320, 'Metro card', 'Travel', at(14, 9), from: cash);
  await spend(1499, 'Running shoes sale', 'Shopping', at(12, 17));
  await spend(640, 'Cinema', 'Fun', at(9, 20));
  await spend(980, 'Fresh vegetables', 'Grocery', at(7, 10));
  await spend(450, 'Pharmacy', 'Health', at(5, 12), from: cash);
  await spend(1200, 'Electricity', 'Bills', at(4, 11));
  await spend(210, 'Auto to office', 'Travel', at(3, 9), from: cash);
  await spend(
    1800,
    'Dinner with friends',
    'Food',
    at(1, 21),
    shares: {meera: rs(600), arjun: rs(600)},
  );
  await spend(140, 'Filter coffee', 'Food', at(0, 8, 40), from: cash);
  await spend(760, 'Groceries', 'Grocery', at(0, 17, 10));
  await l.addBudget(amount: rs(22000), period: BudgetPeriod.month);
  await l.addBudget(
    amount: rs(6000),
    period: BudgetPeriod.month,
    categoryId: cats['Grocery'],
  );
  await l.setPayday(Cycle.monthly, DateTime(2026, 2));
  await l.addBill(
    name: 'Rent',
    amount: rs(14000),
    frequency: Frequency.monthly,
    due: DateTime(2026, 1, 28),
    accountId: bank,
  );
  await l.addBill(
    name: 'Broadband',
    amount: rs(799),
    frequency: Frequency.monthly,
    due: DateTime(2026, 1, 22),
    accountId: bank,
  );
  await l.addGoal(
    name: 'Goa trip',
    target: rs(40000),
    accountId: savings,
    by: DateTime(2026, 5, 1),
  );
  await l.setProfile(name: 'Asha');
}
