import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/reports.dart';
import '../design/charts.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'month_name.dart';
import 'period_picker.dart';

/// One category, account, tag or place over the report's days.
class GroupScreen extends StatelessWidget {
  const GroupScreen({
    super.key,
    required this.deps,
    required this.by,
    required this.name,
    required this.period,
  });

  final Deps deps;
  final GroupBy by;
  final String name;
  final ReportPeriod period;

  @override
  Widget build(BuildContext context) => Watch<GroupDetail>(
    on: deps.ledger,
    load: () => deps.ledger.detail(
      by,
      name,
      from: period.fromDay,
      to: period.toDay,
      beforeFrom: period.before.fromDay,
      beforeTo: period.before.toDay,
    ),
    builder: (context, d) {
      final change = d.total - d.before;
      return SubPage(
        title: name,
        children: [
          Figure(
            caption: trf('{name} in {period}', {
              'name': name,
              'period': period.label,
            }),
            value: deps.money(d.total),
            note: trf(
              change.isNegative
                  ? tr('{money} less than {period}')
                  : tr('{money} more than {period}'),
              {
                'money': deps.money(Money(change.minor.abs())),
                'period': period.before.label,
              },
            ),
            hero: true,
          ),
          if (!deps.hideAmounts) ...[
            SectionLabel(tr('Six months')),
            Panel(
              padding: const EdgeInsets.all(16),
              children: [
                BarChart(
                  values: [for (final (_, m) in d.months) m.minor],
                  labels: [for (final (m, _) in d.months) shortMonth(m)],
                  semantics: [
                    for (final (m, amount) in d.months)
                      '${shortMonth(m)}: ${deps.money(amount)}',
                  ].join(', '),
                ),
              ],
            ),
          ],
          if (d.budget case final b?) ...[
            SectionLabel(tr('Budget')),
            Panel(
              children: [
                ItemRow(
                  title: trf('{spent} of {limit}', {
                    'spent': deps.money(b.spent),
                    'limit': deps.money(b.limit),
                  }),
                  value: b.limit.minor == 0
                      ? null
                      : '${b.spent.minor * 100 ~/ b.limit.minor}%',
                ),
              ],
            ),
          ],
          // A lone part named like the page says nothing new.
          if (d.parts.isNotEmpty &&
              (d.parts.length > 1 || d.parts.single.$1 != name)) ...[
            SectionLabel(tr('Made up of')),
            Panel(
              children: [
                for (final (part, amount) in d.parts)
                  ItemRow(title: part, value: deps.money(amount)),
              ],
            ),
          ],
          if (d.places.any((p) => p.$1 != tr('No place'))) ...[
            SectionLabel(tr('Where')),
            Panel(
              children: [
                for (final (place, amount, count) in d.places.take(8))
                  ItemRow(
                    title: place,
                    subtitle: count == 1
                        ? tr('Once')
                        : trf('{count} times', {'count': count}),
                    value: deps.money(amount),
                  ),
              ],
            ),
          ],
          if (d.biggest.isNotEmpty) ...[
            SectionLabel(tr('Biggest')),
            Panel(
              children: [
                for (final t in d.biggest) TxnTile(deps, t, showDay: true),
              ],
            ),
          ],
          if (d.total.minor == 0)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr('Nothing spent in these days.'),
                style: TextStyle(color: context.tokens.inkMuted),
              ),
            ),
        ],
      );
    },
  );
}
