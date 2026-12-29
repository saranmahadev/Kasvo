import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';
import 'database.dart';
import 'ledger.dart';
import 'plan.dart';

class GoalView {
  const GoalView({
    required this.id,
    required this.name,
    required this.target,
    required this.saved,
    required this.perPayday,
    required this.paydays,
    required this.needed,
    required this.reaches,
    required this.by,
    required this.accountId,
    required this.entries,
  });

  final String id, name;
  final String? by, accountId;
  final Money target, saved, perPayday;

  /// Paydays left up to the target day; zero without one.
  final int paydays;

  /// What each of them must add, and what the current amount reaches.
  final Money needed, reaches;

  /// Newest first: day and amount.
  final List<(String, Money)> entries;

  int get percent =>
      target.minor <= 0 ? 0 : (saved.minor * 100 ~/ target.minor).clamp(0, 100);
}

class NetWorth {
  const NetWorth({
    required this.cash,
    required this.owedToYou,
    required this.youOwe,
    required this.cards,
    required this.loans,
    required this.history,
  });

  final Money cash, owedToYou, youOwe, cards, loans;

  /// The last day of each of six months, ending today.
  final List<(DateTime, Money)> history;

  Money get total => cash + owedToYou - youOwe - cards - loans;
}

extension Wealth on Ledger {
  // Goals

  Future<String> addGoal({
    required String name,
    required Money target,
    DateTime? by,
    Money perPayday = Money.zero,
    String? accountId,
    String? id,
  }) async {
    if (target.minor <= 0) throw ArgumentError.value(target, 'target');
    final key = id ?? newId();
    await db
        .into(db.goals)
        .insertOnConflictUpdate(
          GoalsCompanion.insert(
            id: key,
            name: name,
            target: target.minor,
            targetDay: Value(by == null ? null : dayOf(by)),
            perPayday: perPayday.minor,
            accountId: Value(accountId),
          ),
        );
    await changed();
    return key;
  }

  Future<void> removeGoal(String id) async {
    await (db.update(db.goals)..where((g) => g.id.equals(id))).write(
      GoalsCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
    );
    await changed();
  }

  /// Positive to save, negative to use. Never leaves less than nothing.
  Future<void> addToGoal(String goalId, Money amount) async {
    final goal = (await goals()).firstWhere((g) => g.id == goalId);
    if (amount.minor == 0 || (goal.saved + amount).isNegative) {
      throw ArgumentError.value(amount, 'amount');
    }
    await db
        .into(db.goalEntries)
        .insert(
          GoalEntriesCompanion.insert(
            id: newId(),
            goalId: goalId,
            amount: amount.minor,
            day: today,
          ),
        );
    await changed();
  }

  Future<List<GoalView>> goals() async {
    final rows = await (db.select(
      db.goals,
    )..where((g) => g.deletedAt.isNull())).get();
    final entries = await (db.select(
      db.goalEntries,
    )..orderBy([(e) => OrderingTerm.desc(e.day)])).get();
    final (cycle, anchor) = await payday();
    final now = clock();
    return [
      for (final r in rows)
        () {
          final mine = [
            for (final e in entries)
              if (e.goalId == r.id) (e.day, Money(e.amount)),
          ];
          final saved = mine.fold(0, (s, e) => s + e.$2.minor);
          var paydays = 0;
          if (r.targetDay != null && cycle != Cycle.irregular) {
            var day = nextPayday(cycle, anchor, now);
            while (dayOf(day).compareTo(r.targetDay!) <= 0 && paydays < 600) {
              paydays++;
              day = nextPayday(cycle, anchor, day);
            }
          }
          final left = r.target - saved;
          return GoalView(
            id: r.id,
            name: r.name,
            target: Money(r.target),
            saved: Money(saved),
            perPayday: Money(r.perPayday),
            paydays: paydays,
            needed: paydays == 0 || left <= 0
                ? Money.zero
                : Money((left / paydays / 100).ceil() * 100),
            reaches: Money(saved + paydays * r.perPayday),
            by: r.targetDay,
            accountId: r.accountId,
            entries: mine,
          );
        }(),
    ];
  }

  /// Goal money that sits where the daily number would count it.
  Future<Money> heldForGoals() async {
    final spendable = {
      for (final a in await accounts())
        if (a.spendable) a.id,
    };
    return (await goals()).fold<Money>(
      Money.zero,
      (s, g) => g.accountId == null || spendable.contains(g.accountId)
          ? s + g.saved
          : s,
    );
  }

  Future<NetWorth> netWorth() async {
    final now = clock();

    Future<List<Money>> at(DateTime day) async {
      var cash = 0, cards = 0, loans = 0;
      for (final a in await accounts(loans: true, asOf: dayOf(day))) {
        switch (a.type) {
          case AccountType.card:
            cards -= a.balance.minor;
          case AccountType.loan:
            loans -= a.balance.minor;
          default:
            cash += a.balance.minor;
        }
      }
      var owed = 0, owing = 0;
      for (final p in await people(asOf: dayOf(day))) {
        p.balance.isNegative
            ? owing -= p.balance.minor
            : owed += p.balance.minor;
      }
      return [
        for (final v in [cash, owed, owing, cards, loans]) Money(v),
      ];
    }

    Money sum(List<Money> v) => v[0] + v[1] - v[2] - v[3] - v[4];

    final day = DateTime(now.year, now.month, now.day);
    final current = await at(day);
    return NetWorth(
      cash: current[0],
      owedToYou: current[1],
      youOwe: current[2],
      cards: current[3],
      loans: current[4],
      history: [
        for (var i = 5; i > 0; i--)
          (
            DateTime(now.year, now.month - i + 1, 0),
            sum(await at(DateTime(now.year, now.month - i + 1, 0))),
          ),
        (day, sum(current)),
      ],
    );
  }
}
