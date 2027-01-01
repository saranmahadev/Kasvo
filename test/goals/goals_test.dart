import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/reports.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import '../support/schema_v1.dart';

Money rs(int r) => Money(r * 100);

Future<(Harness, String)> bankWith(int rupees) async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: rs(rupees),
  );
  await h.ledger.setPayday(Cycle.monthly, DateTime(2026, 1, 1));
  return (h, bank);
}

Future<String> goal(
  Harness h,
  String name,
  String? account,
  int meant, {
  int target = 0,
}) async {
  final id = await h.ledger.addGoal(
    name: name,
    target: rs(target),
    accountId: account,
  );
  if (meant > 0) await h.ledger.addToGoal(id, rs(meant));
  return id;
}

Future<List<Money>> holdings(Harness h) async => [
  for (final g in await h.ledger.goals()) g.holding,
];

void main() {
  test('GOAL-3 GOAL-4 priority order, shrinking and refilling', () async {
    final (h, bank) = await bankWith(50000);
    await goal(h, 'Emergency', bank, 30000, target: 60000);
    await goal(h, 'Goa', bank, 10000, target: 25000);
    expect(await holdings(h), [rs(30000), rs(10000)]);
    expect((await h.ledger.plan()).goalsHeld, rs(40000));

    // The balance falls: the lower priority gives way first.
    final spend = await h.ledger.addTxn(
      TxnDraft.expense(rs(15000), bank, title: 'Repair'),
    );
    expect(await holdings(h), [rs(30000), rs(5000)]);
    final short = (await h.ledger.goals()).last;
    expect(short.saved, rs(10000));
    expect(short.short, rs(5000));
    expect((await h.ledger.plan()).goalsHeld, rs(35000));

    await h.ledger.deleteTxn(spend);
    expect(await holdings(h), [rs(30000), rs(10000)]);
    await h.db.close();
  });

  test('GOAL-5 reordering changes who gives way', () async {
    final (h, bank) = await bankWith(12000);
    final a = await goal(h, 'A', bank, 10000);
    final b = await goal(h, 'B', bank, 10000);
    expect(await holdings(h), [rs(10000), rs(2000)]);
    await h.ledger.orderGoals([b, a]);
    expect([for (final g in await h.ledger.goals()) g.name], ['B', 'A']);
    expect(await holdings(h), [rs(10000), rs(2000)]);
    // A new goal can go first.
    await h.ledger.addGoal(
      name: 'C',
      target: Money.zero,
      accountId: bank,
      place: 0,
    );
    expect([for (final g in await h.ledger.goals()) g.name], ['C', 'B', 'A']);
    await h.db.close();
  });

  test('GOAL-4 random operations never hold more than there is', () async {
    final random = Random(7);
    final (h, bank) = await bankWith(5000);
    final ids = [
      for (final n in ['A', 'B', 'C']) await goal(h, n, bank, 0),
    ];
    for (var i = 0; i < 120; i++) {
      final amount = rs(random.nextInt(3000) + 1);
      final id = ids[random.nextInt(ids.length)];
      switch (random.nextInt(5)) {
        case 0:
          await h.ledger.addToGoal(id, amount);
        case 1:
          final g = (await h.ledger.goals()).firstWhere((g) => g.id == id);
          if (g.saved.minor > 0) await h.ledger.addToGoal(id, -g.saved);
        case 2:
          await h.ledger.addTxn(TxnDraft.expense(amount, bank));
        case 3:
          await h.ledger.addTxn(TxnDraft.income(amount, bank));
        case 4:
          ids.shuffle(random);
          await h.ledger.orderGoals(ids);
      }
      final balance = (await h.ledger.accounts()).single.balance.minor;
      final held = (await holdings(h)).fold(0, (s, m) => s + m.minor);
      expect(held, lessThanOrEqualTo(max(0, balance)), reason: 'step $i');
      expect((await holdings(h)).every((m) => !m.isNegative), isTrue);
      final free = await h.ledger.freeIn(bank);
      if (balance >= 0) expect(free.minor + held, balance, reason: 'step $i');
    }
    await h.db.close();
  });

  test('GOAL-7 I bought it, and taking it back', () async {
    final (h, bank) = await bankWith(50000);
    final id = await goal(h, 'Laptop', bank, 40000, target: 40000);
    final before = (await h.ledger.plan()).result;

    final txn = await h.ledger.buyGoal(id, amount: rs(40000));
    final done = (await h.ledger.goals()).single;
    expect(done.closed, isTrue);
    expect(done.holding, Money.zero);
    expect(done.bought, rs(40000));
    final after = await h.ledger.plan();
    expect(after.goalsHeld, Money.zero);
    // Money that was set by for this does not count against today.
    expect(after.spentToday, Money.zero);
    expect(after.result.daily, before.daily);
    final flow = await h.ledger.flow('2026-01-01', '2026-01-31');
    expect(flow.left, rs(-40000));

    await h.ledger.deleteTxn(txn);
    final back = (await h.ledger.goals()).single;
    expect(back.closed, isFalse);
    expect(back.holding, rs(40000));
    await h.db.close();
  });

  test('GOAL-7 paying more than was held counts the rest today', () async {
    final (h, bank) = await bankWith(50000);
    final id = await goal(h, 'Bike', bank, 10000);
    await h.ledger.buyGoal(id, amount: rs(12000));
    expect((await h.ledger.plan()).spentToday, rs(2000));
    await h.db.close();
  });

  test('GOAL-8 a goal without an account still counts', () async {
    final (h, bank) = await bankWith(50000);
    final id = await goal(h, 'Old', null, 3000);
    var g = (await h.ledger.goals()).single;
    expect(g.needsAccount, isTrue);
    expect(g.holding, rs(3000));
    expect((await h.ledger.plan()).goalsHeld, rs(3000));
    await h.ledger.moveGoal(id, bank);
    g = (await h.ledger.goals()).single;
    expect(g.needsAccount, isFalse);
    expect((await h.ledger.plan()).goalsHeld, rs(3000));
    await h.db.close();
  });

  test('GOAL-9 a 1.0.5 database keeps its goals and daily number', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => schemaV1(raw, [
          "INSERT INTO account VALUES ('a','Bank','bank',5000000,1,1,NULL,NULL,NULL,NULL)",
          "INSERT INTO goal VALUES ('z','First',100000,NULL,0,'a',NULL)",
          "INSERT INTO goal VALUES ('b','Second',100000,NULL,0,NULL,NULL)",
          "INSERT INTO goal_entry VALUES ('e','z',300000,'2026-01-01')",
          "INSERT INTO goal_entry VALUES ('f','b',200000,'2026-01-01')",
        ]),
      ),
    );
    final ledger = Ledger(db, clock: () => DateTime(2026, 1, 12, 9));
    final goals = await ledger.goals();
    expect([for (final g in goals) g.name], ['First', 'Second']);
    // Both were held back before, and still are.
    expect((await ledger.plan()).goalsHeld, rs(5000));
    await db.close();
  });

  test('GOAL-9 a backup keeps the order and what was bought', () async {
    final (h, bank) = await bankWith(50000);
    final a = await goal(h, 'A', bank, 1000);
    final b = await goal(h, 'B', bank, 1000);
    await h.ledger.orderGoals([b, a]);
    await h.ledger.buyGoal(a, amount: rs(1000));
    final file = await makeBackup(h.ledger, 'long passphrase', rounds: 1000);
    final (other, _) = await bankWith(1);
    await restoreBackup(other.ledger, file, 'long passphrase');
    final goals = await other.ledger.goals();
    expect(
      [for (final g in goals) (g.name, g.closed)],
      [('B', false), ('A', true)],
    );
    await h.db.close();
    await other.db.close();
  });

  testWidgets('GOAL-1 GOAL-5 GOAL-6 GOAL-7 GOAL-10 screens', (t) async {
    final (h, bank) = await bankWith(5000);
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    await tapAndSettle(t, find.text('Goals'));
    await tapAndSettle(t, find.byKey(const Key('add-goal')));
    await t.enterText(find.byKey(const Key('goal-name')), 'Goa');
    await t.enterText(find.byKey(const Key('goal-target')), '4000');
    // More than the account has free is refused.
    await t.enterText(find.byKey(const Key('goal-hold')), '9000');
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(await h.ledger.goals(), isEmpty);
    await t.enterText(find.byKey(const Key('goal-hold')), '1000');
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect((await h.ledger.goals()).single.holding, rs(1000));
    expect(find.textContaining('is still free'), findsOneWidget);

    await tapAndSettle(t, find.text('Goa'));
    await t.enterText(find.byKey(const Key('goal-money')), '500');
    await tapAndSettle(t, find.text('Add money'));
    expect((await h.ledger.goals()).single.holding, rs(1500));
    await t.enterText(find.byKey(const Key('goal-money')), '200');
    await tapAndSettle(t, find.text('Use this money'));
    expect((await h.ledger.goals()).single.holding, rs(1300));

    await h.ledger.addTxn(TxnDraft.expense(rs(4500), bank));
    await t.pumpAndSettle();
    expect(find.textContaining('short'), findsWidgets);

    await tapAndSettle(t, find.byKey(const Key('bought')));
    await t.enterText(find.byKey(const Key('bought-amount')), '400');
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect((await h.ledger.goals()).single.closed, isTrue);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    // Order, from the list.
    await goal(h, 'First', bank, 0);
    await goal(h, 'Second', bank, 0);
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('reorder')));
    await tapAndSettle(t, find.byKey(const Key('up-Second')));
    expect(
      [
        for (final g in await h.ledger.goals())
          if (!g.closed) g.name,
      ],
      ['Second', 'First'],
    );
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.text('Bank'));
    expect(find.text('Held for goals'), findsOneWidget);
    await h.db.close();
  });
}
