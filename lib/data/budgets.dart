import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/period.dart';
import '../l10n/tr.dart';
import 'database.dart';
import 'ledger.dart';
import 'plan.dart';

class BudgetView {
  const BudgetView({
    required this.id,
    required this.name,
    required this.icon,
    required this.categoryId,
    required this.period,
    required this.amount,
    required this.limit,
    required this.spent,
    required this.from,
    required this.to,
    required this.plannedByToday,
    required this.perDay,
    required this.carry,
    required this.alerts,
    required this.onPayday,
    this.keptFrom,
  });

  /// The first day of the period before, if it stayed within the amount.
  final String? keptFrom;

  final String id, name;
  final String? icon, categoryId;
  final BudgetPeriod period;

  /// [limit] is [amount] plus anything carried over.
  final Money amount, limit, spent, plannedByToday, perDay;
  final DateTime from, to;
  final bool carry, alerts, onPayday;

  Money get left => limit - spent;
  int get percent => limit.minor <= 0 ? 0 : spent.minor * 100 ~/ limit.minor;
}

class BudgetAlert {
  const BudgetAlert(this.id, this.percent, this.title, this.body);

  final int id, percent;
  final String title, body;
}

Money _rupees(int minor) => Money(minor ~/ 100 * 100);

extension Budgeting on Ledger {
  Future<String> addBudget({
    required Money amount,
    required BudgetPeriod period,
    String? categoryId,
    DateTime? from,
    DateTime? to,
    bool carry = false,
    bool alerts = true,
    bool onPayday = false,
  }) async {
    final id = newId();
    await db
        .into(db.budgets)
        .insert(
          BudgetsCompanion.insert(
            id: id,
            amount: 0,
            period: period.name,
            createdDay: today,
          ),
        );
    await updateBudget(
      id,
      amount: amount,
      period: period,
      categoryId: categoryId,
      from: from,
      to: to,
      carry: carry,
      alerts: alerts,
      onPayday: onPayday,
    );
    return id;
  }

  Future<void> updateBudget(
    String id, {
    required Money amount,
    required BudgetPeriod period,
    String? categoryId,
    DateTime? from,
    DateTime? to,
    bool carry = false,
    bool alerts = true,
    bool onPayday = false,
  }) async {
    if (amount.minor <= 0) throw ArgumentError.value(amount, 'amount');
    final custom = period == BudgetPeriod.custom;
    if (custom && (from == null || to == null || to.isBefore(from))) {
      throw ArgumentError('custom budgets need two dates');
    }
    await (db.update(db.budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(
        amount: Value(amount.minor),
        period: Value(period.name),
        categoryId: Value(categoryId),
        fromDay: Value(custom ? dayOf(from!) : null),
        toDay: Value(custom ? dayOf(to!) : null),
        carry: Value(carry && !custom),
        alerts: Value(alerts),
        onPayday: Value(onPayday && period == BudgetPeriod.month),
      ),
    );
    await changed();
  }

  Future<void> removeBudget(String id) async {
    await (db.update(db.budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
    );
    await changed();
  }

  /// What counted against [categoryId], or everything, between two days.
  Future<List<TxnView>> budgetEntries(
    String? categoryId,
    DateTime from,
    DateTime to,
  ) async => [
    for (final t in await txns(
      from: dayOf(from),
      to: dayOf(to),
      categoryId: categoryId,
    ))
      if (t.spending.minor > 0) t,
  ];

  Future<int> _used(String? category, DateTime from, DateTime to) async =>
      category == null
      ? (await spent(dayOf(from), dayOf(to))).minor
      : (await budgetEntries(
          category,
          from,
          to,
        )).fold<int>(0, (s, t) => s + t.spending.minor);

  Future<List<BudgetView>> budgets() async {
    final rows = await (db.select(
      db.budgets,
    )..where((b) => b.deletedAt.isNull())).get();
    final names = {for (final c in await categories()) c.id: c};
    final now = clock();
    final (_, anchor) = await payday();
    final out = <BudgetView>[];
    for (final r in rows) {
      final category = names[r.categoryId];
      // A budget for a removed category is no longer shown.
      if (r.categoryId != null && category == null) continue;
      final period = BudgetPeriod.values.byName(r.period);
      (DateTime, DateTime) at(DateTime day) => periodOf(
        period,
        day,
        from: r.fromDay == null ? null : parseDay(r.fromDay!),
        to: r.toDay == null ? null : parseDay(r.toDay!),
        payday: r.onPayday ? anchor : null,
      );
      final (from, to) = at(now);
      var carried = 0;
      if (r.carry) {
        var (a, b) = at(parseDay(r.createdDay));
        // Bounded, so an old budget stays quick to work out.
        for (var i = 0; i < 120 && a.isBefore(from); i++) {
          final left = r.amount + carried - await _used(r.categoryId, a, b);
          carried = left > 0 ? left : 0;
          (a, b) = at(DateTime(b.year, b.month, b.day + 1));
        }
      }
      final limit = r.amount + carried;
      // Only for a period the budget saw from its first day.
      String? kept;
      if (period != BudgetPeriod.custom) {
        final (a, b) = at(DateTime(from.year, from.month, from.day - 1));
        if (r.createdDay.compareTo(dayOf(a)) <= 0 &&
            await _used(r.categoryId, a, b) <= r.amount) {
          kept = dayOf(a);
        }
      }
      final spentNow = await _used(r.categoryId, from, to);
      final days = daysBetween(from, to);
      final gone = daysBetween(from, now).clamp(0, days);
      final left = limit - spentNow;
      final remaining = daysBetween(now, to).clamp(0, days);
      out.add(
        BudgetView(
          id: r.id,
          name: category?.name ?? tr('Everything'),
          icon: category?.icon,
          categoryId: r.categoryId,
          period: period,
          amount: Money(r.amount),
          limit: Money(limit),
          spent: Money(spentNow),
          from: from,
          to: to,
          plannedByToday: _rupees(limit * gone ~/ days),
          perDay: left <= 0 || remaining == 0
              ? Money.zero
              : _rupees(left ~/ remaining),
          carry: r.carry,
          alerts: r.alerts,
          onPayday: r.onPayday,
          keptFrom: kept,
        ),
      );
    }
    return out..sort((a, b) => b.percent.compareTo(a.percent));
  }

  /// Steps newly reached since the last call, each told once a period.
  Future<List<BudgetAlert>> takeBudgetAlerts() async {
    final out = <BudgetAlert>[];
    for (final (i, b) in (await budgets()).indexed) {
      final level = b.percent >= 100 ? 100 : (b.percent >= 80 ? 80 : 0);
      if (!b.alerts || level == 0) continue;
      final key = 'alerted.${b.id}.${dayOf(b.from)}';
      final told = int.tryParse(await setting(key) ?? '') ?? 0;
      if (level <= told) continue;
      // Written quietly: nothing on screen depends on it.
      await db.putSetting(key, '$level');
      out.add(
        BudgetAlert(
          400 + i,
          level,
          tr(
            level == 100 ? tr('A budget is used up') : tr('A budget is at 80%'),
          ),
          tr('Open Kasvo to see which.'),
        ),
      );
    }
    return out;
  }
}
