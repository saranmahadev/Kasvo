import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/wealth.dart';
import '../design/charts.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';

class NetWorthScreen extends StatelessWidget {
  const NetWorthScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<NetWorth>(
    on: deps.ledger,
    load: deps.ledger.netWorth,
    builder: (context, n) {
      Widget line(String name, Money amount, {bool owed = false}) =>
          ItemRow(title: tr(name), value: deps.money(owed ? -amount : amount));
      return SubPage(
        title: tr('Net worth'),
        children: [
          Figure(caption: tr('Today'), value: deps.money(n.total), hero: true),
          const SizedBox(height: 12),
          if (!deps.hideAmounts)
            Panel(
              padding: const EdgeInsets.all(16),
              children: [
                BarChart(
                  values: [for (final (_, m) in n.history) m.minor],
                  labels: [
                    for (final (d, _) in n.history)
                      tr(monthNames[d.month - 1]).characters.take(3).string,
                  ],
                  semantics: [
                    for (final (d, m) in n.history)
                      '${tr(monthNames[d.month - 1])}: ${deps.money(m)}',
                  ].join(', '),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Panel(
            children: [
              line(tr('Bank and cash'), n.cash),
              if (n.owedToYou.minor != 0) line(tr('Owed to you'), n.owedToYou),
              if (n.youOwe.minor != 0)
                line(tr('You owe'), n.youOwe, owed: true),
              if (n.cards.minor != 0) line(tr('Cards'), n.cards, owed: true),
              if (n.loans.minor != 0) line(tr('Loans'), n.loans, owed: true),
            ],
          ),
        ],
      );
    },
  );
}
