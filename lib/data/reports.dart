import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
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
  Future<Breakdown> breakdown(String from, String to, GroupBy by) async {
    final cats = {for (final c in await categories()) c.id: c};
    final names = {for (final p in await allPeople()) p.id: p.name};
    final sums = <String, int>{};
    final colours = <String, int>{};
    void add(String name, int minor) => sums[name] = (sums[name] ?? 0) + minor;
    var total = 0;
    for (final t in await txns(from: from, to: to)) {
      final spending = t.spending.minor;
      if (spending == 0) continue;
      total += spending;
      switch (by) {
        case GroupBy.category:
          final c = cats[t.categoryId];
          final top = cats[c?.parentId] ?? c;
          final name = t.kind == TxnKind.transfer
              ? tr('Fees and interest')
              : top?.name ?? tr('No category');
          if (t.kind != TxnKind.transfer && top != null) {
            colours[name] = top.color;
          }
          add(name, spending);
        case GroupBy.account:
          add(
            t.paidByName == null
                ? t.accountName
                : trf('Paid by {name}', {'name': t.paidByName!}),
            spending,
          );
        case GroupBy.tag:
          if (t.tags.isEmpty) add(tr('No tag'), spending);
          for (final tag in t.tags.values) {
            add(tag, spending);
          }
        case GroupBy.place:
          add(t.place.isEmpty ? tr('No place') : t.place, spending);
        case GroupBy.person:
          // Spending is your own part; this says whom it was with.
          final with_ = [
            if (t.paidByName != null) t.paidByName!,
            for (final id in t.shares.keys) names[id] ?? '',
          ];
          add(with_.isEmpty ? tr('Just you') : with_.join(', '), spending);
      }
    }
    return Breakdown(
      Money(total),
      [for (final MapEntry(:key, :value) in sums.entries) (key, Money(value))]
        ..sort((a, b) => b.$2.compareTo(a.$2)),
      colours,
    );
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
    var came = 0, repaid = 0;
    for (final t in await txns(from: from, to: to)) {
      if (t.kind == TxnKind.income) came += t.amount.minor;
      if (t.kind == TxnKind.transfer && loans.contains(t.toAccountId)) {
        repaid += t.amount.minor;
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
