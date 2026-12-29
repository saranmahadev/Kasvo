// Five years of daily use. The limits are generous: they catch a query that
// grew with history, not a slow machine.
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/awards.dart';
import 'package:kasvo/data/budgets.dart';
import 'package:kasvo/data/habit.dart';
import 'package:kasvo/data/reports.dart';
import 'package:kasvo/data/insights.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/day.dart';
import 'package:kasvo/domain/period.dart';
import 'package:kasvo/home/home_screen.dart';

import '../support/harness.dart';

void main() {
  test('PERF-1 PERF-3 reads stay quick with five years of entries', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final accounts = [
      for (final name in ['Bank', 'Cash', 'Savings'])
        await h.ledger.addAccount(
          name: name,
          type: AccountType.bank,
          opening: const Money(100000000),
        ),
    ];
    final categories = [for (final c in await h.ledger.categories()) c.id];
    final friend = await h.ledger.addPerson('Meera');
    await h.ledger.addBudget(
      amount: const Money(2000000),
      period: BudgetPeriod.month,
    );
    await h.db.transaction(() async {
      for (var i = 0; i < 9000; i++) {
        await h.ledger.addTxn(
          TxnDraft.expense(
            Money(1000 + i % 90000),
            accounts[i % 3],
            title: 'Item ${i % 40}',
            categoryId: categories[i % categories.length],
            shares: i % 25 == 0 ? {friend: const Money(500)} : const {},
            at: h.now.subtract(Duration(days: i ~/ 5)),
          ),
        );
      }
    });

    final (from, to) = monthRange(h.now);
    Future<void> timed(String name, Future<Object?> Function() read) async {
      final watch = Stopwatch()..start();
      await read();
      // ignore: avoid_print
      print('PERF ${name.padRight(12)} ${watch.elapsedMilliseconds} ms');
      expect(watch.elapsedMilliseconds, lessThan(1500), reason: name);
    }

    await timed('accounts', h.ledger.accounts);
    await timed('month', () => h.ledger.txns(from: from, to: to));
    await timed('usuals', h.ledger.usuals);
    await timed('people', h.ledger.people);
    await timed('budgets', h.ledger.budgets);
    await timed('plan', h.ledger.plan);
    await timed('inbox', h.ledger.inbox);
    await timed('net worth', h.ledger.netWorth);
    await timed('home', () => HomeData.load(h.deps));
    await timed('home again', () => HomeData.load(h.deps));
    await timed('streak', h.ledger.streak);
    await timed('awards', h.ledger.awardFacts);
    await timed('goals', h.ledger.goals);
    await timed(
      'year report',
      () => h.ledger.breakdown('2026-01-01', '2026-12-31', GroupBy.category),
    );
    await timed(
      'category',
      () => h.ledger.detail(
        GroupBy.category,
        'Food',
        from: '2026-01-01',
        to: '2026-01-31',
        beforeFrom: '2025-12-01',
        beforeTo: '2025-12-31',
      ),
    );
    await timed('changes', h.ledger.changes);
    await timed(
      'all months',
      () async => h.ledger.monthlySpend(await h.ledger.monthsRecorded()),
    );
    await timed('sorted', h.ledger.sortedMonths);

    final indexes = await h.db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    expect([
      for (final r in indexes) r.read<String>('name'),
    ], contains('txn_refund'));
  });
}
