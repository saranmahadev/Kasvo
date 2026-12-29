import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/habit.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/day.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/streak.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import '../support/schema_v1.dart';

/// [count] days ending on [last].
Set<String> run(DateTime last, int count) => {
  for (var i = 0; i < count; i++)
    dayOf(DateTime(last.year, last.month, last.day - i)),
};

void main() {
  final today = DateTime(2026, 3, 18); // A Wednesday.

  test('STRK-1 days in a row, today still open', () {
    expect(streakOf({}, today).current, 0);
    expect(streakOf(run(today, 3), today).current, 3);
    final open = streakOf(run(DateTime(2026, 3, 17), 3), today);
    expect((open.current, open.doneToday), (3, false));
    expect(streakOf(run(DateTime(2026, 3, 15), 3), today).current, 0);
  });

  test('STRK-2 rest days', () {
    // Seven days earn one, which covers the 17th.
    final one = streakOf({
      ...run(DateTime(2026, 3, 16), 7),
      '2026-03-18',
    }, today);
    expect((one.current, one.rests), (8, 0));
    // Two at most, however long the run.
    expect(streakOf(run(today, 40), today).rests, 2);
    // A gap longer than the rests ends the run and keeps them for later.
    final broken = streakOf({
      ...run(DateTime(2026, 3, 10), 14),
      '2026-03-18',
    }, today);
    expect((broken.current, broken.best, broken.rests), (1, 14, 2));
    // Still alive while the rests can cover the days since.
    final resting = streakOf(run(DateTime(2026, 3, 15), 14), today);
    expect((resting.current, resting.rests), (14, 0));
  });

  test('STRK-3 weeks, best, days ever and levels', () {
    final s = streakOf(run(today, 30), today);
    expect((s.best, s.daysEver, s.level, s.nextAt), (30, 30, 2, 60));
    // The weeks of 16 February to 8 March are full; this week has three days
    // so far and does not break the run.
    expect(s.weeks, 4);
    expect(streakOf(run(today, 1000), today).level, 8);
    expect(streakOf(run(today, 1000), today).nextAt, isNull);
    expect(streakOf(run(today, 6), today).level, 0);
    expect(streakOf(run(today, 7), today).level, 1);
  });

  test('STRK-4 calendars and clocks', () {
    expect(
      streakOf(run(DateTime(2028, 3, 1), 3), DateTime(2028, 3, 1)).current,
      3,
    );
    expect(run(DateTime(2028, 3, 1), 3), contains('2028-02-29'));
    expect(
      streakOf(run(DateTime(2027, 1, 2), 5), DateTime(2027, 1, 2)).current,
      5,
    );
    // The clock went back: days after today are left alone.
    final back = streakOf(run(today, 5), DateTime(2026, 3, 16));
    expect((back.current, back.daysEver), (3, 3));
    final watch = Stopwatch()..start();
    final long = streakOf(run(today, 3650), today);
    expect((long.current, long.best), (3650, 3650));
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });

  test('STRK-5 what counts', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(100000),
    );
    Future<String> spend(int daysAgo) => h.ledger.addTxn(
      TxnDraft.expense(
        const Money(100),
        bank,
        at: DateTime(2026, 1, 12 - daysAgo, 8),
      ),
    );
    await spend(2);
    await spend(3); // Too late to count.
    final today = await spend(0);
    expect(await h.ledger.countedDays(), {'2026-01-10', '2026-01-12'});
    await h.ledger.deleteTxn(today);
    await h.ledger.noSpendToday();
    await h.ledger.noSpendToday();
    expect(await h.ledger.countedDays(), {'2026-01-10', '2026-01-12'});

    final file = await makeBackup(h.ledger, 'long passphrase', rounds: 1000);
    await h.ledger.eraseAll();
    expect(await h.ledger.countedDays(), isEmpty);
    await restoreBackup(h.ledger, file, 'long passphrase');
    expect(await h.ledger.countedDays(), {'2026-01-10', '2026-01-12'});
    await h.db.close();
  });

  test('STRK-7 a 1.0.5 database counts what was logged', () async {
    final at = DateTime.utc(2026, 1, 12, 9).millisecondsSinceEpoch;
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => schemaV1(raw, [
          'INSERT INTO txn (id, kind, amount, account_id, at_ms, offset_min, '
              'local_day, created_at) VALUES '
              "('t','expense',100,'a',$at,0,'2026-01-12',$at)",
        ]),
      ),
    );
    final ledger = Ledger(db, clock: () => DateTime(2026, 1, 12, 9));
    expect((await ledger.streak()).current, 1);
    await ledger.noSpendToday();
    await db.close();
  });

  testWidgets('STRK-6 from Home', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(100000),
    );
    await h.start(t);
    await t.scrollUntilVisible(
      find.byKey(const Key('no-spend')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapAndSettle(t, find.byKey(const Key('no-spend')));
    expect(find.byKey(const Key('no-spend')), findsNothing);
    expect(find.text('1-day streak'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('streak')));
    expect(find.text('Level 1 · Seed'), findsOneWidget);
    expect(find.text('Days counted'), findsOneWidget);
    await h.db.close();
  });
}
