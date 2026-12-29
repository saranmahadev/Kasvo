import 'dart:math';

import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'budgets.dart';
import 'ledger.dart';
import 'wealth.dart';

enum GroupBy {
  category('Category'),
  account('Account'),
  tag('Tag'),
  place('Place'),
  person('Person');

  const GroupBy(this.label);
  final String label;
}

class Breakdown {
  const Breakdown(this.total, this.lines, [this.colours = const {}]);

  /// The category colour of a line, by name, when grouped by category.
  final Map<String, int> colours;

  final Money total;

  /// Name and spending, largest first.
  final List<(String, Money)> lines;
}

class GroupDetail {
  const GroupDetail({
    required this.total,
    required this.before,
    required this.months,
    required this.parts,
    required this.places,
    required this.biggest,
    required this.budget,
  });

  final Money total, before;
  final List<(DateTime, Money)> months;

  /// Sub-categories for a category, categories for anything else.
  final List<(String, Money)> parts;

  /// Name, spending and how many times.
  final List<(String, Money, int)> places;
  final List<TxnView> biggest;

  /// The category's budget, while the period includes today.
  final BudgetView? budget;
}

class MoneyFlow {
  const MoneyFlow({
    required this.came,
    required this.spent,
    required this.repaid,
    required this.saved,
  });

  /// Income; spending; loan principal; money added to goals.
  final Money came, spent, repaid, saved;

  Money get left => came - spent - repaid - saved;
}

extension Reporting on Ledger {
  /// The lines an entry is counted under in a grouping.
  Future<List<String> Function(TxnView)> _namer(GroupBy by) async {
    final cats = {for (final c in await categories()) c.id: c};
    final names = {for (final p in await allPeople()) p.id: p.name};
    List<String> linesOf(TxnView t) => switch (by) {
      GroupBy.category => [
        t.kind == TxnKind.transfer
            ? tr('Fees and interest')
            : (cats[cats[t.categoryId]?.parentId] ?? cats[t.categoryId])
                      ?.name ??
                  tr('No category'),
      ],
      GroupBy.account => [
        t.paidByName == null
            ? t.accountName
            : trf('Paid by {name}', {'name': t.paidByName!}),
      ],
      GroupBy.tag => t.tags.isEmpty ? [tr('No tag')] : [...t.tags.values],
      GroupBy.place => [t.place.isEmpty ? tr('No place') : t.place],
      // Spending is your own part; this says whom it was with.
      GroupBy.person => [
        () {
          final others = [
            if (t.paidByName != null) t.paidByName!,
            for (final id in t.shares.keys) names[id] ?? '',
          ];
          return others.isEmpty ? tr('Just you') : others.join(', ');
        }(),
      ],
    };
    return linesOf;
  }

  /// The colour of each top category, by name.
  Future<Map<String, int>> _categoryColours() async => {
    for (final c in await categories())
      if (c.parentId == null) c.name: c.color,
  };

  Future<Breakdown> breakdown(String from, String to, GroupBy by) async {
    final name = await _namer(by);
    final sums = <String, int>{};
    var total = 0;
    for (final t in await txns(from: from, to: to)) {
      final spending = t.spending.minor;
      if (spending == 0) continue;
      total += spending;
      for (final n in name(t)) {
        sums[n] = (sums[n] ?? 0) + spending;
      }
    }
    final lines = _largestFirst(sums);
    final colours = by == GroupBy.category
        ? await _categoryColours()
        : const <String, int>{};
    return Breakdown(Money(total), lines, {
      for (final (n, _) in lines) n: ?colours[n],
    });
  }

  static List<(String, Money)> _largestFirst(Map<String, int> sums) =>
      [for (final MapEntry(:key, :value) in sums.entries) (key, Money(value))]
        ..sort((a, b) => b.$2.compareTo(a.$2));

  /// Everything about one line of a report.
  Future<GroupDetail> detail(
    GroupBy by,
    String name, {
    required String from,
    required String to,
    required String beforeFrom,
    required String beforeTo,
  }) async {
    final namer = await _namer(by);
    Future<List<TxnView>> mine(String a, String b) async => [
      for (final t in await txns(from: a, to: b))
        if (t.spending.minor != 0 && namer(t).contains(name)) t,
    ];
    int sum(Iterable<TxnView> list) =>
        list.fold(0, (s, t) => s + t.spending.minor);

    final entries = await mine(from, to);
    // Six months up to the end of the period, or to now if that is sooner.
    final now = clock();
    final end = parseDay(to).isAfter(now) ? now : parseDay(to);
    final first = DateTime(end.year, end.month - 5);
    final history = await mine(dayOf(first), monthRange(end).$2);

    final cats = {for (final c in await categories()) c.id: c};
    final part = <String, int>{};
    final places = <String, (int, int)>{};
    for (final t in entries) {
      final label = by == GroupBy.category
          ? (t.kind == TxnKind.transfer
                ? name
                : cats[t.categoryId]?.name ?? name)
          : cats[t.categoryId]?.name ?? tr('No category');
      part[label] = (part[label] ?? 0) + t.spending.minor;
      final place = t.place.isEmpty ? tr('No place') : t.place;
      final (count, amount) = places[place] ?? (0, 0);
      places[place] = (count + 1, amount + t.spending.minor);
    }

    BudgetView? budget;
    final today = this.today;
    if (by == GroupBy.category &&
        from.compareTo(today) <= 0 &&
        to.compareTo(today) >= 0) {
      budget = (await budgets())
          .where((b) => b.categoryId != null && b.name == name)
          .firstOrNull;
    }

    return GroupDetail(
      total: Money(sum(entries)),
      before: Money(sum(await mine(beforeFrom, beforeTo))),
      months: [
        for (var i = 0; i < 6; i++)
          () {
            final month = DateTime(first.year, first.month + i);
            final (a, b) = monthRange(month);
            return (
              month,
              Money(
                sum(
                  history.where(
                    (t) => t.day.compareTo(a) >= 0 && t.day.compareTo(b) <= 0,
                  ),
                ),
              ),
            );
          }(),
      ],
      parts: _largestFirst(part),
      places: [
        for (final MapEntry(:key, value: (count, amount)) in places.entries)
          (key, Money(amount), count),
      ]..sort((a, b) => b.$2.compareTo(a.$2)),
      biggest: ([
        ...entries,
      ]..sort((a, b) => b.spending.compareTo(a.spending))).take(5).toList(),
      budget: budget,
    );
  }

  /// The categories that moved most since last month, and by how much.
  Future<List<(String, Money, Money)>> changes() async {
    final now = clock();
    Future<Map<String, int>> month(int back) async {
      final (from, to) = monthRange(DateTime(now.year, now.month - back));
      return {
        for (final (n, m) in (await breakdown(
          from,
          to,
          GroupBy.category,
        )).lines)
          n: m.minor,
      };
    }

    final current = await month(0);
    final last = await month(1);
    final moved = [
      for (final n in {...current.keys, ...last.keys})
        if ((current[n] ?? 0) != (last[n] ?? 0))
          (n, Money((current[n] ?? 0) - (last[n] ?? 0)), Money(last[n] ?? 0)),
    ]..sort((a, b) => b.$2.minor.abs().compareTo(a.$2.minor.abs()));
    return moved.take(3).toList();
  }

  /// Months from the first entry to now, this one included; at least one.
  Future<int> monthsRecorded() async {
    final r = await db
        .customSelect(
          'SELECT MIN(local_day) AS d FROM txn WHERE deleted_at IS NULL',
        )
        .getSingle();
    final first = r.read<String?>('d');
    if (first == null) return 1;
    final day = parseDay(first);
    final now = clock();
    return max(1, (now.year - day.year) * 12 + now.month - day.month + 1);
  }

  /// Spending of each of the last [count] months, oldest first.
  Future<List<(DateTime, Money)>> monthlySpend(int count) async {
    final now = clock();
    return [
      for (var i = count - 1; i >= 0; i--)
        () async {
          final month = DateTime(now.year, now.month - i);
          final (from, to) = monthRange(month);
          return (month, await spent(from, to));
        }(),
    ].wait;
  }

  Future<MoneyFlow> flow(String from, String to) async {
    final loans = {
      for (final a in await accounts(loans: true))
        if (a.type == AccountType.loan) a.id,
    };
    final rows = await db
        .customSelect(
          'SELECT kind, to_account_id, SUM(amount) AS total FROM txn '
          "WHERE deleted_at IS NULL AND kind IN ('income', 'transfer') "
          'AND local_day BETWEEN ? AND ? GROUP BY kind, to_account_id',
          variables: [Variable(from), Variable(to)],
        )
        .get();
    var came = 0, repaid = 0;
    for (final r in rows) {
      final total = r.read<int>('total');
      if (r.read<String>('kind') == TxnKind.income.name) came += total;
      if (r.read<String>('kind') == TxnKind.transfer.name &&
          loans.contains(r.read<String?>('to_account_id'))) {
        repaid += total;
      }
    }
    var saved = 0;
    for (final g in await goals()) {
      for (final (day, amount) in g.entries) {
        if (day.compareTo(from) >= 0 && day.compareTo(to) <= 0) {
          saved += amount.minor;
        }
      }
      // Once bought, the money is spending rather than savings.
      if (g.closedDay case final day?
          when day.compareTo(from) >= 0 && day.compareTo(to) <= 0) {
        saved -= g.saved.minor;
      }
    }
    return MoneyFlow(
      came: Money(came),
      spent: await spent(from, to),
      repaid: Money(repaid),
      saved: Money(saved),
    );
  }

  /// Money in and spending for each day of a month that had any.
  Future<Map<int, (Money, Money)>> days(DateTime month) async {
    final (from, to) = monthRange(month);
    final out = <int, (Money, Money)>{};
    for (final t in await txns(from: from, to: to)) {
      final day = parseDay(t.day).day;
      final (came, went) = out[day] ?? (Money.zero, Money.zero);
      out[day] = (
        t.kind == TxnKind.income ? came + t.amount : came,
        went + t.spending,
      );
    }
    return out;
  }
}
