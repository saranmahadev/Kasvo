import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/deposit.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';
import '../l10n/tr.dart';
import 'database.dart';
import 'ledger.dart';
import 'plan.dart';

enum AssetKind {
  deposit('Fixed deposit'),
  gold('Gold'),
  property('Property'),
  vehicle('Vehicle'),
  other('Other');

  const AssetKind(this.label);
  final String label;
}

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

class AssetView {
  const AssetView({
    required this.id,
    required this.name,
    required this.kind,
    required this.typed,
    required this.value,
    required this.valuedDay,
    required this.counted,
    required this.rateBp,
    this.start,
    this.maturity,
  });

  final String id, name, valuedDay;
  final String? start, maturity;
  final AssetKind kind;

  /// What was typed, and what it is worth today.
  final Money typed, value;
  final bool counted;
  final int rateBp;
}

class NetWorth {
  const NetWorth({
    required this.cash,
    required this.deposits,
    required this.assets,
    required this.owedToYou,
    required this.youOwe,
    required this.cards,
    required this.loans,
    required this.history,
  });

  final Money cash, deposits, assets, owedToYou, youOwe, cards, loans;

  /// The last day of each of six months, ending today.
  final List<(DateTime, Money)> history;

  Money get total =>
      cash + deposits + assets + owedToYou - youOwe - cards - loans;
}

Money _valueOn(AssetRow r, DateTime on) => Money(
  r.kind == AssetKind.deposit.name
      ? depositValue(
          r.value,
          r.rateBp,
          parseDay(r.startDay!),
          on,
          maturity: r.maturityDay == null ? null : parseDay(r.maturityDay!),
        )
      : r.value,
);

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

  // Assets

  /// [from] takes the money out of an account, which is not spending.
  Future<String> addAsset({
    required String name,
    required AssetKind kind,
    required Money value,
    int rateBp = 0,
    DateTime? start,
    DateTime? maturity,
    bool counted = true,
    String? from,
    String? id,
  }) async {
    if (value.minor <= 0 || rateBp < 0) {
      throw ArgumentError.value(value, 'value');
    }
    final key = id ?? newId();
    final deposit = kind == AssetKind.deposit;
    await db
        .into(db.assets)
        .insertOnConflictUpdate(
          AssetsCompanion.insert(
            id: key,
            kind: kind.name,
            name: name,
            value: value.minor,
            rateBp: rateBp,
            startDay: Value(deposit ? dayOf(start ?? clock()) : null),
            maturityDay: Value(maturity == null ? null : dayOf(maturity)),
            valuedDay: today,
            counted: counted,
          ),
        );
    if (from != null) {
      await addTxn(
        TxnDraft(
          kind: TxnKind.adjustment,
          amount: -value,
          accountId: from,
          title: trf('To {name}', {'name': name}),
        ),
      );
    }
    await changed();
    return key;
  }

  Future<void> removeAsset(String id) async {
    await (db.update(db.assets)..where((a) => a.id.equals(id))).write(
      AssetsCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
    );
    await changed();
  }

  /// Puts the deposit back into [into]; what it grew by is income.
  Future<void> closeDeposit(String id, {required String into}) async {
    final a = (await assets()).firstWhere((a) => a.id == id);
    await addTxn(
      TxnDraft(
        kind: TxnKind.adjustment,
        amount: a.typed,
        accountId: into,
        title: trf('From {name}', {'name': a.name}),
      ),
    );
    final interest = a.value - a.typed;
    if (interest.minor > 0) {
      await addTxn(
        TxnDraft.income(
          interest,
          into,
          title: trf('Interest: {name}', {'name': a.name}),
        ),
      );
    }
    await removeAsset(id);
  }

  Future<List<AssetView>> assets() async {
    final now = clock();
    return [
      for (final r in await (db.select(
        db.assets,
      )..where((a) => a.deletedAt.isNull())).get())
        AssetView(
          id: r.id,
          name: r.name,
          kind: AssetKind.values.byName(r.kind),
          typed: Money(r.value),
          value: _valueOn(r, DateTime(now.year, now.month, now.day)),
          valuedDay: r.valuedDay,
          counted: r.counted,
          rateBp: r.rateBp,
          start: r.startDay,
          maturity: r.maturityDay,
        ),
    ];
  }

  Future<NetWorth> netWorth() async {
    final now = clock();
    final rows = await (db.select(
      db.assets,
    )..where((a) => a.deletedAt.isNull() & a.counted.equals(true))).get();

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
      var deposits = 0, other = 0;
      for (final r in rows) {
        final deposit = r.kind == AssetKind.deposit.name;
        if (deposit && r.startDay!.compareTo(dayOf(day)) > 0) continue;
        final value = _valueOn(r, day).minor;
        deposit ? deposits += value : other += value;
      }
      var owed = 0, owing = 0;
      for (final p in await people(asOf: dayOf(day))) {
        p.balance.isNegative
            ? owing -= p.balance.minor
            : owed += p.balance.minor;
      }
      return [
        for (final v in [cash, deposits, other, owed, owing, cards, loans])
          Money(v),
      ];
    }

    Money sum(List<Money> v) => v[0] + v[1] + v[2] + v[3] - v[4] - v[5] - v[6];

    final day = DateTime(now.year, now.month, now.day);
    final current = await at(day);
    return NetWorth(
      cash: current[0],
      deposits: current[1],
      assets: current[2],
      owedToYou: current[3],
      youOwe: current[4],
      cards: current[5],
      loans: current[6],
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
