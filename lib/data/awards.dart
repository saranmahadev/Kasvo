import 'dart:math';

import 'package:drift/drift.dart';

import '../domain/awards.dart';
import '../domain/day.dart';
import '../domain/period.dart';
import '../domain/streak.dart';
import 'budgets.dart';
import 'cards.dart';
import 'database.dart';
import 'habit.dart';
import 'ledger.dart';
import 'loans.dart';
import 'plan.dart';
import 'profile.dart';
import 'wealth.dart';

String _month(DateTime d) => dayOf(d).substring(0, 7);

/// Months in a row ending with this one, or the last if this is still to do.
int _run(Set<String> months, DateTime now) {
  var back = months.contains(_month(now)) ? 0 : 1;
  var n = 0;
  while (months.contains(_month(DateTime(now.year, now.month - back - n)))) {
    n++;
  }
  return n;
}

extension Awarding on Ledger {
  /// Adds this month to a list of months something was done in.
  Future<void> noteMonth(String key) async {
    final months = {
      ...(await setting(key) ?? '').split(',').where((m) => m.isNotEmpty),
      _month(clock()),
    };
    await setSetting(key, months.join(','));
  }

  Future<void> bump(String key) async =>
      setSetting(key, '${(int.tryParse(await setting(key) ?? '') ?? 0) + 1}');

  Future<int> _count(String sql) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $sql').getSingle())
          .read<int>('n');

  Future<Set<String>> _months(String key) async => {
    ...(await setting(key) ?? '').split(',').where((m) => m.isNotEmpty),
  };

  /// Finished months with entries and nothing left uncategorised.
  Future<Set<String>> sortedMonths() async {
    final rows = await db
        .customSelect(
          'SELECT substr(t.local_day, 1, 7) AS m, SUM(t.kind = '
          "'expense' AND (c.id IS NULL OR c.icon = ?)) AS unsorted "
          'FROM txn t LEFT JOIN category c ON c.id = t.category_id '
          'WHERE t.deleted_at IS NULL GROUP BY m',
          variables: [Variable(Ledger.otherIcon)],
        )
        .get();
    final now = _month(clock());
    return {
      for (final r in rows)
        if (r.read<int>('unsorted') == 0 &&
            r.read<String>('m').compareTo(now) < 0)
          r.read<String>('m'),
    };
  }

  int _longestRun(Set<String> months) {
    var best = 0;
    for (final m in months) {
      final at = DateTime.parse('$m-01');
      var n = 0;
      while (months.contains(_month(DateTime(at.year, at.month - n)))) {
        n++;
      }
      best = max(best, n);
    }
    return best;
  }

  /// The longest run of days after a break of three or more.
  int _comeback(Set<String> days) {
    final sorted = days.toList()..sort();
    var best = 0, run = 0;
    var broken = false;
    DateTime? last;
    for (final d in sorted) {
      final at = DateTime.parse('${d}T00:00:00Z');
      final gap = last == null ? 0 : at.difference(last).inDays - 1;
      if (gap >= 3) broken = true;
      run = gap == 0 ? run + 1 : 1;
      if (broken) best = max(best, run);
      last = at;
    }
    return best;
  }

  /// Periods kept within a budget, in a row up to the last finished one.
  Future<int> _budgetRun() async {
    var best = 0;
    final (_, anchor) = await payday();
    for (final b in await budgets()) {
      final row = await (db.select(
        db.budgets,
      )..where((x) => x.id.equals(b.id))).getSingle();
      var day = DateTime(b.from.year, b.from.month, b.from.day - 1);
      var run = 0;
      // Bounded, so an old budget stays quick to work out.
      for (var i = 0; i < 24; i++) {
        final (from, to) = b.period == BudgetPeriod.custom
            ? (b.from, b.to)
            : periodOf(b.period, day, payday: row.onPayday ? anchor : null);
        // Only periods the budget saw from their first day, and now over.
        if (row.createdDay.compareTo(dayOf(from)) > 0 ||
            dayOf(to).compareTo(today) >= 0) {
          break;
        }
        final used = b.categoryId == null
            ? (await spent(dayOf(from), dayOf(to))).minor
            : (await budgetEntries(
                b.categoryId!,
                from,
                to,
              )).fold<int>(0, (s, t) => s + t.spending.minor);
        if (used > b.amount.minor) break;
        run++;
        if (b.period == BudgetPeriod.custom) break;
        day = DateTime(from.year, from.month, from.day - 1);
      }
      best = max(best, run);
    }
    return best;
  }

  Future<int> _billMonths() async {
    final first =
        (await db
                .customSelect(
                  'SELECT MIN(local_day) AS d FROM txn '
                  'WHERE bill_id IS NOT NULL AND deleted_at IS NULL',
                )
                .getSingle())
            .read<String?>('d');
    if (first == null) return 0;
    if ((await bills()).any((b) => b.due.compareTo(today) < 0)) return 0;
    final late = await setting('bills.late') ?? first;
    final from = parseDay(late.compareTo(first) > 0 ? late : first);
    final now = clock();
    final months = (now.year - from.year) * 12 + now.month - from.month;
    return max(0, now.day < from.day ? months - 1 : months);
  }

  Future<int> _cardsCleared() async {
    var n = 0;
    for (final a in await accounts()) {
      if (a.type != AccountType.card) continue;
      final paid = await _count(
        "txn WHERE kind = 'transfer' AND deleted_at IS NULL "
        "AND to_account_id = '${a.id.replaceAll("'", "''")}'",
      );
      if (paid > 0 && (await cardStatus(a.id)).due.minor == 0) n++;
    }
    return n;
  }

  /// Every figure, or only those [wanted].
  Future<Map<Fact, int>> awardFacts([Set<Fact>? wanted]) async {
    final days = await countedDays();
    final streak = streakOf(days, clock());
    Future<int> of(Fact fact) async => switch (fact) {
      Fact.entries => _count('txn WHERE deleted_at IS NULL'),
      Fact.named => (await profile()).name.isEmpty ? 0 : 1,
      Fact.backups =>
        (await setting('backup.last') != null ||
                (await _months('months.backup')).isNotEmpty)
            ? 1
            : 0,
      Fact.goals => _count('goal'),
      Fact.budgets => _count('budget WHERE deleted_at IS NULL'),
      Fact.reports => await setting('seen.report') == null ? 0 : 1,
      Fact.bestStreak => streak.best,
      Fact.daysEver => streak.daysEver,
      Fact.comeback => _comeback(days),
      Fact.goalFunded => _count('goal_entry WHERE amount > 0'),
      Fact.goalPercent => (await goals()).fold<int>(
        0,
        (m, g) => max(m, g.closed ? 100 : g.percent),
      ),
      Fact.goalsDone =>
        (await goals())
            .where(
              (g) => g.closed || (g.target.minor > 0 && g.holding >= g.target),
            )
            .length,
      Fact.monthsKept => () async {
        // Against an ordinary month: the last three finished ones spent in.
        final spent = [
          for (final (month, m) in await monthlySpendBefore(3))
            if (month.compareTo(_month(clock())) < 0 && m > 0) m,
        ];
        if (spent.isEmpty) return 0;
        final usual = spent.fold(0, (s, m) => s + m) ~/ spent.length;
        final most = (await goals()).fold<int>(
          0,
          (m, g) => max(m, g.holding.minor),
        );
        return usual == 0 ? 0 : most * 100 ~/ usual;
      }(),
      Fact.savingRun => _run({
        for (final r
            in await db
                .customSelect(
                  'SELECT substr(day, 1, 7) AS m FROM goal_entry '
                  'GROUP BY m HAVING SUM(amount) > 0',
                )
                .get())
          r.read<String>('m'),
      }, clock()),
      Fact.budgetRun => _budgetRun(),
      Fact.quietDays => _count('habit_day'),
      Fact.affordChecks =>
        int.tryParse(await setting('count.afford') ?? '') ?? 0,
      Fact.billMonths => _billMonths(),
      Fact.cardsCleared => _cardsCleared(),
      Fact.debtsDone =>
        (await loans()).where((l) => l.left.minor <= 0).length +
            await _finishedPlans(),
      Fact.squared =>
        await _count('settlement WHERE deleted_at IS NULL') > 0 &&
                (await people()).every((p) => p.balance.minor == 0)
            ? 1
            : 0,
      Fact.shared => _count(
        'txn t WHERE t.deleted_at IS NULL AND (t.paid_by IS NOT NULL OR '
        'EXISTS (SELECT 1 FROM share s WHERE s.txn_id = t.id))',
      ),
      Fact.inboxCleared => await setting('inbox.cleared') == null ? 0 : 1,
      Fact.sortedRun => _longestRun(await sortedMonths()),
      Fact.rated => _count(
        'txn WHERE worth IS NOT NULL AND deleted_at IS NULL',
      ),
      Fact.checkRun => _run(await _months('months.checked'), clock()),
      Fact.receipts => _count(
        'receipt r JOIN txn t ON t.id = r.txn_id WHERE t.deleted_at IS NULL',
      ),
      Fact.backupRun => _run(await _months('months.backup'), clock()),
    };
    return {for (final f in wanted ?? Fact.values.toSet()) f: await of(f)};
  }

  /// Spending of this month and the [count] before it, by `yyyy-mm`.
  Future<List<(String, int)>> monthlySpendBefore(int count) async {
    final now = clock();
    return [
      for (var i = count; i >= 0; i--)
        await () async {
          final month = DateTime(now.year, now.month - i);
          final (from, to) = monthRange(month);
          return (_month(month), (await spent(from, to)).minor);
        }(),
    ];
  }

  Future<int> _finishedPlans() async {
    var n = 0;
    for (final a in await accounts()) {
      if (a.type != AccountType.card) continue;
      final status = await cardStatus(a.id);
      n += status.plans.where((p) => p.unbilled.minor == 0).length;
    }
    return n;
  }

  Future<List<AwardRow>> earnedAwards() => (db.select(
    db.awardsEarned,
  )..orderBy([(a) => OrderingTerm.asc(a.earnedDay)])).get();

  /// Grants what is newly met and returns everything earned. The first time,
  /// what was already done is granted as seen, with one summary.
  Future<List<AwardRow>> refreshAwards() async {
    var earned = await earnedAwards();
    if (await setting('awards') == 'off' || await setting('sample') == 'yes') {
      return earned;
    }
    final have = {for (final a in earned) a.id};
    final open = [
      for (final a in awards)
        if (!have.contains(a.id)) a,
    ];
    final facts = await awardFacts({for (final a in open) a.fact});
    final met = [
      for (final a in open)
        if (a.metBy(facts)) a,
    ];
    final started = await db.getSetting('awards.started') != null;
    for (final a in met) {
      await db
          .into(db.awardsEarned)
          .insert(
            AwardsEarnedCompanion.insert(
              id: a.id,
              earnedDay: today,
              seen: Value(!started),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    // Not through setSetting: the caller is already loading.
    if (!started) {
      await db.putSetting('awards.started', 'yes');
      if (met.isNotEmpty) {
        await db.putSetting('awards.summary', '${met.length}');
      }
    }
    if (met.isNotEmpty) earned = await earnedAwards();
    return earned;
  }

  /// How many were granted quietly and not yet looked at.
  Future<int> awardSummary() async =>
      int.tryParse(await setting('awards.summary') ?? '') ?? 0;

  Future<void> seeAward(String id) async {
    await (db.update(db.awardsEarned)..where((a) => a.id.equals(id))).write(
      const AwardsEarnedCompanion(seen: Value(true)),
    );
    await changed();
  }
}
