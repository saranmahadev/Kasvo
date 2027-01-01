import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/reports.dart';
import '../design/charts.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'month_name.dart';

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

/// The months drawn, what moved, and the money flow over those months.
typedef _Trends = (
  List<(DateTime, Money)>,
  List<(String, Money, Money)>,
  MoneyFlow,
);

class _TrendsScreenState extends State<TrendsScreen> {
  /// Zero is everything.
  int _months = 6;

  Deps get deps => widget.deps;

  Future<_Trends> _load() async {
    final ledger = deps.ledger;
    final count = _months == 0 ? await ledger.monthsRecorded() : _months;
    final months = await ledger.monthlySpend(count);
    return (
      months,
      await ledger.changes(),
      await ledger.flow(
        monthRange(months.first.$1).$1,
        monthRange(months.last.$1).$2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Trends'),
    children: [
      Choices<int>(
        options: [
          (3, tr('3 months')),
          (6, tr('6 months')),
          (12, tr('1 year')),
          (0, tr('All')),
        ],
        value: _months,
        onChanged: (m) => setState(() => _months = m),
      ),
      Watch<_Trends>(
        on: deps.ledger,
        of: _months,
        load: _load,
        builder: (context, data) {
          final (months, changes, flow) = data;
          String label(DateTime d) =>
              months.length > 12 ? '${shortMonth(d)} ${d.year}' : shortMonth(d);
          Widget row(String name, Money amount) =>
              ItemRow(title: name, value: deps.money(amount));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!deps.hideAmounts) ...[
                SectionLabel(tr('Spent each month')),
                Panel(
                  padding: const EdgeInsets.all(16),
                  children: [
                    LineChart(
                      values: [for (final (_, m) in months) m.minor],
                      labels: [for (final (d, _) in months) label(d)],
                      semantics: [
                        for (final (d, m) in months)
                          '${label(d)}: ${deps.money(m)}',
                      ].join(', '),
                    ),
                  ],
                ),
              ],
              if (changes.isNotEmpty) ...[
                SectionLabel(tr('Changed most')),
                Panel(
                  children: [
                    for (final (name, by, last) in changes)
                      ItemRow(
                        title: name,
                        subtitle: _change(by, last),
                        value:
                            '${by.isNegative ? '−' : '+'}'
                            '${deps.money(Money(by.minor.abs()))}',
                        valueColor: by.isNegative ? null : context.tokens.warn,
                      ),
                  ],
                ),
              ],
              SectionLabel(tr('Money flow')),
              Panel(
                children: [
                  row(tr('Came in'), flow.came),
                  row(tr('Spent'), flow.spent),
                  row(tr('Loans repaid'), flow.repaid),
                  row(tr('Saved to goals'), flow.saved),
                  row(tr('Still free'), flow.left),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );

  String _change(Money by, Money last) {
    final month = DateTime(
      deps.ledger.clock().year,
      deps.ledger.clock().month - 1,
    );
    final name = tr(monthNames[month.month - 1]);
    if (last.minor == 0) return trf('New since {month}', {'month': name});
    final percent = by.minor.abs() * 100 ~/ last.minor.abs();
    return trf(
      by.isNegative
          ? tr('Down {percent}% on {month}')
          : tr('Up {percent}% on {month}'),
      {'percent': percent, 'month': name},
    );
  }
}
