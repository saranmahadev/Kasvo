import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/reports.dart';
import '../design/charts.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';
import 'group_screen.dart';
import 'pdf_screen.dart';
import 'period_picker.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late ReportPeriod _period = ReportPeriod.of(
    Span.month,
    widget.deps.ledger.clock(),
  );
  GroupBy _by = GroupBy.category;

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.setSetting('seen.report', 'yes');
  }

  Color _colour(KasvoTokens t, Breakdown r, String name, int i) =>
      t.categories[r.colours[name] ?? i % t.categories.length].$1;

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    final t = context.tokens;
    return SubPage(
      title: tr('Reports'),
      actions: [
        IconButton(
          key: const Key('pdf'),
          tooltip: tr('PDF report'),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          onPressed: () =>
              push(context, PdfScreen(deps: deps, period: _period)),
        ),
      ],
      children: [
        PeriodPicker(
          value: _period,
          now: deps.ledger.clock(),
          onChanged: (p) => setState(() => _period = p),
        ),
        Choices<GroupBy>(
          options: [for (final g in GroupBy.values) (g, tr(g.label))],
          value: _by,
          onChanged: (g) => setState(() => _by = g),
        ),
        const SizedBox(height: 8),
        Watch<Breakdown>(
          on: deps.ledger,
          of: (_period.fromDay, _period.toDay, _by),
          load: () =>
              deps.ledger.breakdown(_period.fromDay, _period.toDay, _by),
          builder: (context, r) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r.lines.isEmpty || deps.hideAmounts)
                Figure(
                  caption: tr('Spent'),
                  value: deps.money(r.total),
                  hero: true,
                )
              else
                Center(
                  child: DonutChart(
                    values: [for (final (_, m) in r.lines) m.minor],
                    colours: [
                      for (final (i, (name, _)) in r.lines.indexed)
                        _colour(t, r, name, i),
                    ],
                    semantics: [
                      for (final (name, m) in r.lines)
                        '$name ${m.minor * 100 ~/ r.total.minor}%',
                    ].join(', '),
                    centre: Column(
                      children: [
                        Text(
                          deps.money(r.total),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(tr('Spent'), style: TextStyle(color: t.inkMuted)),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (r.lines.isEmpty) Text(tr('Nothing spent in these days.')),
              if (r.lines.isNotEmpty)
                Panel(
                  children: [
                    for (final (i, (name, amount)) in r.lines.indexed)
                      ItemRow(
                        leading: ExcludeSemantics(
                          child: CircleAvatar(
                            radius: 7,
                            backgroundColor: _colour(t, r, name, i),
                          ),
                        ),
                        title: name,
                        subtitle: trf('{percent}% of spending', {
                          'percent': amount.minor * 100 ~/ r.total.minor,
                        }),
                        value: deps.money(amount),
                        // People are not a kind of spending to look into.
                        onTap: _by == GroupBy.person
                            ? null
                            : () => push(
                                context,
                                GroupScreen(
                                  deps: deps,
                                  by: _by,
                                  name: name,
                                  period: _period,
                                ),
                              ),
                      ),
                  ],
                ),
              if (_by == GroupBy.tag && r.lines.length > 1)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    tr('An entry with two tags is counted under both.'),
                  ),
                ),
            ],
          ),
        ),
        Watch<List<TxnView>>(
          on: deps.ledger,
          of: (_period.fromDay, _period.toDay),
          load: () async => [
            for (final t in await deps.ledger.txns(
              from: _period.fromDay,
              to: _period.toDay,
              kind: TxnKind.expense,
            ))
              if (t.worth == false) t,
          ],
          builder: (context, regrets) => regrets.isEmpty
              ? const SizedBox()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionLabel(tr('Not worth it')),
                    Panel(
                      children: [
                        for (final t in regrets)
                          TxnTile(deps, t, showDay: true),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
