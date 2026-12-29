import 'dart:math';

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
    required this.holding,
    required this.perPayday,
    required this.paydays,
    required this.needed,
    required this.reaches,
    required this.by,
    required this.accountId,
    required this.account,
    required this.closedDay,
    required this.bought,
    required this.entries,
  });

  final String id, name;
  final String? by, accountId, closedDay;

  /// The account that holds the money; null if one has to be chosen.
  final AccountView? account;

  /// Zero when the goal is just money kept by.
  final Money target;

  /// What you meant it to hold, and what the balance lets it hold.
  final Money saved, holding;

  /// What "I bought it" paid.
  final Money bought;
  final Money perPayday;

  /// Paydays left up to the target day; zero without one.
  final int paydays;

  /// What each of them must add, and what the current amount reaches.
  final Money needed, reaches;

  /// Newest first: day and amount.
  final List<(String, Money)> entries;

  bool get closed => closedDay != null;
  bool get needsAccount => !closed && account == null;
  Money get short => closed || holding >= saved ? Money.zero : saved - holding;

  /// Counted by the daily number: held where it looks, or not yet anywhere.
  bool get heldFromDaily => accountId == null || (account?.spendable ?? false);

  int get percent => target.minor <= 0
      ? 0
      : (holding.minor * 100 ~/ target.minor).clamp(0, 100);
}

/// Where goal money can sit.
bool canHoldGoals(AccountView a) =>
    a.type != AccountType.card && a.type != AccountType.loan;

extension Goals on Ledger {
  /// [place] is the position among open goals; without it a new goal is last.
  Future<String> addGoal({
    required String name,
    required Money target,
    DateTime? by,
    Money perPayday = Money.zero,
    String? accountId,
    String? id,
    int? place,
  }) async {
    if (target.isNegative) throw ArgumentError.value(target, 'target');
    final key = id ?? newId();
    final open = [
      for (final g in await goals())
        if (!g.closed) g.id,
    ];
    final last = await db
        .customSelect('SELECT COALESCE(MAX(priority), 0) AS p FROM goal')
        .getSingle();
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
            priority: open.contains(key)
                ? const Value.absent()
                : Value(last.read<int>('p') + 1),
          ),
        );
    if (place != null) {
      open.remove(key);
      await orderGoals(open..insert(min(place, open.length), key));
    }
    await changed();
    return key;
  }

  Future<void> _writeGoal(String id, GoalsCompanion values) =>
      (db.update(db.goals)..where((g) => g.id.equals(id))).write(values);

  Future<void> removeGoal(String id) async {
    await _writeGoal(
      id,
      GoalsCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
    );
    await changed();
  }

  /// First gets its money first.
  Future<void> orderGoals(List<String> ids) async {
    await db.transaction(() async {
      for (final (i, id) in ids.indexed) {
        await _writeGoal(id, GoalsCompanion(priority: Value(i)));
      }
    });
    await changed();
  }

  Future<void> moveGoal(String id, String accountId) async {
    await _writeGoal(id, GoalsCompanion(accountId: Value(accountId)));
    await changed();
  }

  /// Positive to hold more, negative to use. Never meant to hold less than
  /// nothing.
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

  /// Records what was bought from the goal's account and closes the goal.
  Future<String> buyGoal(
    String id, {
    required Money amount,
    String? categoryId,
  }) async {
    final goal = (await goals()).firstWhere((g) => g.id == id);
    final account = goal.account;
    if (amount.minor <= 0 || account == null || goal.closed) {
      throw ArgumentError.value(amount, 'amount');
    }
    return addTxn(
      TxnDraft.expense(
        amount,
        account.id,
        title: goal.name,
        categoryId: categoryId,
      ),
      also: (txn) => _writeGoal(
        id,
        GoalsCompanion(
          closedDay: Value(today),
          boughtTxn: Value(txn),
          boughtHeld: Value(goal.holding.minor),
        ),
      ),
    );
  }

  /// In priority order. What each holds is worked out from the balances.
  Future<List<GoalView>> goals() async {
    final rows =
        await (db.select(db.goals)
              ..where((g) => g.deletedAt.isNull())
              ..orderBy([
                (g) => OrderingTerm.asc(g.priority),
                (g) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
              ]))
            .get();
    final entries = await (db.select(
      db.goalEntries,
    )..orderBy([(e) => OrderingTerm.desc(e.day)])).get();
    final purchases = {
      for (final r
          in await db
              .customSelect(
                'SELECT g.id AS id, t.amount AS amount FROM goal g '
                'JOIN txn t ON t.id = g.bought_txn WHERE t.deleted_at IS NULL',
              )
              .get())
        r.read<String>('id'): Money(r.read<int>('amount')),
    };
    final byId = {
      for (final a in await accounts())
        if (canHoldGoals(a)) a.id: a,
    };
    final left = {for (final a in byId.values) a.id: max(0, a.balance.minor)};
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
          // Deleting the purchase opens the goal again.
          final closed = r.closedDay != null && purchases.containsKey(r.id)
              ? r.closedDay
              : null;
          var holding = 0;
          if (closed == null) {
            final account = r.accountId;
            if (account == null) {
              holding = saved;
            } else if (left[account] case final free?) {
              holding = min(saved, free);
              left[account] = free - holding;
            }
          }
          var paydays = 0;
          if (r.targetDay != null && cycle != Cycle.irregular) {
            var day = nextPayday(cycle, anchor, now);
            while (dayOf(day).compareTo(r.targetDay!) <= 0 && paydays < 600) {
              paydays++;
              day = nextPayday(cycle, anchor, day);
            }
          }
          final toGo = r.target - saved;
          return GoalView(
            id: r.id,
            name: r.name,
            target: Money(r.target),
            saved: Money(saved),
            holding: Money(holding),
            perPayday: Money(r.perPayday),
            paydays: paydays,
            needed: paydays == 0 || toGo <= 0
                ? Money.zero
                : Money((toGo / paydays / 100).ceil() * 100),
            reaches: Money(saved + paydays * r.perPayday),
            by: r.targetDay,
            accountId: r.accountId,
            account: byId[r.accountId],
            closedDay: closed,
            bought: closed == null ? Money.zero : purchases[r.id]!,
            entries: mine,
          );
        }(),
    ];
  }

  /// What is left of an account once its goals have theirs.
  Future<Money> freeIn(String accountId) async {
    final account = (await accounts()).firstWhere((a) => a.id == accountId);
    var free = account.balance.minor;
    for (final g in await goals()) {
      if (g.accountId == accountId) free -= g.holding.minor;
    }
    return Money(max(0, free));
  }

  /// Goal money that sits where the daily number would count it.
  Future<Money> heldForGoals() async => (await goals()).fold<Money>(
    Money.zero,
    (s, g) => g.heldFromDaily ? s + g.holding : s,
  );
}
