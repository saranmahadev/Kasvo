import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/awards.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/habit.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/profile.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/awards.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:kasvo/setup/sample.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String)> set({DateTime? now}) async {
  final h = Harness(now: now);
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(10000000),
  );
  return (h, bank);
}

Future<Set<String>> ids(Harness h) async => {
  for (final a in await h.ledger.refreshAwards()) a.id,
};

void main() {
  test('AWD-1 thirty-six, each at its threshold', () {
    expect(awards, hasLength(36));
    expect({for (final a in awards) a.id}, hasLength(36));
    for (final group in AwardGroup.values) {
      expect(awards.where((a) => a.group == group), hasLength(6));
    }
    for (final a in awards) {
      expect(a.metBy({a.fact: a.at - 1}), isFalse, reason: a.id);
      expect(a.metBy({a.fact: a.at}), isTrue, reason: a.id);
      expect(a.metBy({}), isFalse, reason: a.id);
    }
  });

  test('AWD-2 figures from the records', () async {
    final (h, bank) = await set(now: DateTime(2026, 6, 15, 9));
    final food = (await h.ledger.categories()).first.id;
    await h.ledger.setPayday(Cycle.monthly, DateTime(2026, 1, 1));
    final dev = await h.ledger.addPerson('Dev');
    for (final month in [3, 4, 5]) {
      await h.ledger.addTxn(
        TxnDraft.expense(
          const Money(100000),
          bank,
          categoryId: food,
          at: DateTime(2026, month, 5),
        ),
      );
    }
    final shared = await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(20000),
        bank,
        categoryId: food,
        shares: {dev: const Money(10000)},
      ),
    );
    await h.ledger.setWorth(shared, false);
    final g = await h.ledger.addGoal(
      name: 'Rain',
      target: const Money(400000),
      accountId: bank,
    );
    await h.ledger.addToGoal(g, const Money(200000));
    await h.ledger.noSpendToday();
    await h.ledger.setProfile(name: 'Sam');
    await h.ledger.noteMonth('months.backup');
    await h.ledger.bump('count.afford');

    final f = await h.ledger.awardFacts();
    expect(f[Fact.entries], 4);
    expect(f[Fact.named], 1);
    expect(f[Fact.goals], 1);
    expect(f[Fact.goalFunded], 1);
    expect(f[Fact.goalPercent], 50);
    expect(f[Fact.monthsKept], 200);
    expect(f[Fact.shared], 1);
    expect(f[Fact.rated], 1);
    expect(f[Fact.quietDays], 1);
    expect(f[Fact.backups], 1);
    expect(f[Fact.affordChecks], 1);
    // March, April and May are finished and sorted.
    expect(f[Fact.sortedRun], 3);
    expect(await h.ledger.sortedMonths(), {'2026-03', '2026-04', '2026-05'});
    await h.db.close();
  });

  test('AWD-3 quiet the first time, then kept and backed up', () async {
    final (h, bank) = await set();
    final txn = await h.ledger.addTxn(TxnDraft.expense(const Money(100), bank));
    var earned = await h.ledger.refreshAwards();
    expect(earned.map((a) => a.id), contains('first_coin'));
    expect(earned.every((a) => a.seen), isTrue);
    expect(await h.ledger.awardSummary(), earned.length);

    await h.ledger.noSpendToday();
    earned = await h.ledger.refreshAwards();
    expect(earned.where((a) => !a.seen).map((a) => a.id), ['quiet_day']);

    await h.ledger.deleteTxn(txn);
    expect(await ids(h), contains('first_coin'));

    final file = await makeBackup(h.ledger, 'long passphrase', rounds: 1000);
    await h.ledger.eraseAll();
    await restoreBackup(h.ledger, file, 'long passphrase');
    expect(await ids(h), containsAll(['first_coin', 'quiet_day']));
    await h.db.close();
  });

  test('AWD-4 sample data and the off switch', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await loadSample(h.ledger);
    expect(await ids(h), isEmpty);
    await h.ledger.eraseAll();

    final (other, bank) = await set();
    await other.ledger.setSetting('awards', 'off');
    await other.ledger.addTxn(TxnDraft.expense(const Money(100), bank));
    expect(await ids(other), isEmpty);
    await h.db.close();
    await other.db.close();
  });

  testWidgets('AWD-5 AWD-6 from Home to the shelf', (t) async {
    final (h, bank) = await set();
    await h.ledger.setSetting('awards.started', 'yes');
    await h.ledger.addTxn(TxnDraft.expense(const Money(100), bank));
    await h.start(t);
    await t.scrollUntilVisible(
      find.byKey(const Key('new-award')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapAndSettle(t, find.byKey(const Key('new-award')));
    expect(find.text('First Coin'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('show-on-card')));
    expect(await h.ledger.setting('awards.shown'), 'first_coin');
    expect(find.byKey(const Key('new-award')), findsNothing);

    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('profile')));
    expect(find.textContaining('First Coin'), findsOneWidget);
    await tapAndSettle(t, find.text('Awards'));
    expect(find.text('1 of 36'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('shelf')));
    expect(find.text('Your 2026'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('awards-on')));
    expect(find.text('1 of 36'), findsNothing);
    await h.db.close();
  });
}
