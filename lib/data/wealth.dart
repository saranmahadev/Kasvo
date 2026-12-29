import '../domain/day.dart';
import '../domain/money.dart';
import 'ledger.dart';

export 'goals.dart';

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
