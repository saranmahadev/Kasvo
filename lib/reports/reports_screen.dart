import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/reports.dart';
import '../design/charts.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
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
              Figure(
                caption: tr('Spent'),
                value: deps.money(r.total),
                hero: true,
              ),
              const SizedBox(height: 12),
              if (r.lines.isEmpty) Text(tr('Nothing spent in these days.')),
              if (r.lines.isNotEmpty)
                Panel(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (final (name, amount) in r.lines)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(name)),
                                Text(
                                  '${amount.minor * 100 ~/ r.total.minor}%  ',
                                  style: TextStyle(color: t.inkMuted),
                                ),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      deps.money(amount),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: (amount.minor / r.total.minor).clamp(0, 1),
                              color: r.colours[name] == null
                                  ? t.link
                                  : t.categories[r.colours[name]!].$1,
                              backgroundColor: t.hairline,
                              semanticsLabel: name,
                            ),
                          ],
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
        const SizedBox(height: 12),
        BigButton(
          tr('Trends and money flow'),
          quiet: true,
          onPressed: () =>
              push(context, TrendsScreen(deps: deps, period: _period)),
        ),
        const SizedBox(height: 8),
        BigButton(
          tr('Calendar'),
          quiet: true,
          onPressed: () => push(context, CalendarScreen(deps: deps)),
        ),
      ],
    );
  }
}

class TrendsScreen extends StatelessWidget {
  const TrendsScreen({super.key, required this.deps, required this.period});

  final Deps deps;
  final ReportPeriod period;

  Future<(List<(DateTime, Money)>, Money, Money, MoneyFlow)> _load() async => (
    await deps.ledger.monthlySpend(6),
    await deps.ledger.spent(period.fromDay, period.toDay),
    await deps.ledger.spent(period.before.fromDay, period.before.toDay),
    await deps.ledger.flow(period.fromDay, period.toDay),
  );

  @override
  Widget build(BuildContext context) =>
      Watch<(List<(DateTime, Money)>, Money, Money, MoneyFlow)>(
        on: deps.ledger,
        load: _load,
        builder: (context, data) {
          final (months, now, before, flow) = data;
          String month(DateTime d) =>
              tr(monthNames[d.month - 1]).characters.take(3).string;
          Widget row(String name, Money amount) =>
              ItemRow(title: tr(name), value: deps.money(amount));
          return SubPage(
            title: tr('Trends'),
            children: [
              SectionLabel(tr('Spending by month')),
              if (!deps.hideAmounts)
                Panel(
                  padding: const EdgeInsets.all(16),
                  children: [
                    BarChart(
                      values: [for (final (_, m) in months) m.minor],
                      labels: [for (final (d, _) in months) month(d)],
                      semantics: [
                        for (final (d, m) in months)
                          '${month(d)}: ${deps.money(m)}',
                      ].join(', '),
                    ),
                  ],
                ),
              SectionLabel(tr('Compared')),
              Panel(
                children: [
                  ItemRow(title: period.label, value: deps.money(now)),
                  ItemRow(
                    title: period.before.label,
                    value: deps.money(before),
                  ),
                  row(
                    now.compareTo(before) > 0 ? tr('More by') : tr('Less by'),
                    Money((now - before).minor.abs()),
                  ),
                ],
              ),
              SectionLabel(tr('Where the money went')),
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
      );
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month = widget.deps.ledger.clock();
  late int _day = _month.day;

  void _step(int by) => setState(() {
    cues.play(Cue.tick);
    _month = DateTime(_month.year, _month.month + by);
    _day = 1;
  });

  /// `+65k`, `-640`: short enough for a day's square.
  String _short(int minor) {
    if (widget.deps.hideAmounts) return '•';
    final units = minor ~/ 100;
    return units >= 100000
        ? '${units ~/ 100000}L'
        : units >= 1000
        ? '${units ~/ 1000}k'
        : '$units';
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    final t = context.tokens;
    final last = DateTime(_month.year, _month.month + 1, 0).day;
    final blank = DateTime(_month.year, _month.month).weekday - 1;
    final selected = dayOf(DateTime(_month.year, _month.month, _day));
    return SubPage(
      title: tr('Calendar'),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: tr('Previous month'),
              onPressed: () => _step(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                monthLabel(_month),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: tr('Next month'),
              onPressed: () => _step(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Watch<Map<int, (Money, Money)>>(
          on: deps.ledger,
          of: _month,
          load: () => deps.ledger.days(_month),
          builder: (context, days) => MediaQuery.withClampedTextScaling(
            // The squares cannot grow; the list below follows the text size.
            maxScaleFactor: 1.2,
            child: GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.8,
              children: [
                for (var i = 0; i < blank; i++) const SizedBox.shrink(),
                for (var d = 1; d <= last; d++)
                  Material(
                    color: d == _day ? t.action : t.surface,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: Key('day-$d'),
                      onTap: () => setState(() {
                        cues.play(Cue.tick);
                        _day = d;
                      }),
                      enableFeedback: false,
                      borderRadius: BorderRadius.circular(12),
                      child: DefaultTextStyle.merge(
                        style: TextStyle(
                          color: d == _day ? t.onAction : t.ink,
                          fontSize: 11,
                        ),
                        // A small square shrinks its figures to fit.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$d',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if ((days[d]?.$1.minor ?? 0) > 0)
                                Text('+${_short(days[d]!.$1.minor)}'),
                              if ((days[d]?.$2.minor ?? 0) > 0)
                                Text('−${_short(days[d]!.$2.minor)}'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SectionLabel(dayLabel(selected, deps.ledger.clock())),
        DayEntries(deps: deps, day: selected),
      ],
    );
  }
}

class DayEntries extends StatelessWidget {
  const DayEntries({super.key, required this.deps, required this.day});

  final Deps deps;
  final String day;

  @override
  Widget build(BuildContext context) => Watch<List<TxnView>>(
    on: deps.ledger,
    of: day,
    load: () => deps.ledger.txns(from: day, to: day),
    builder: (context, txns) => txns.isEmpty
        ? Text(tr('Nothing on this day'))
        : Panel(children: [for (final x in txns) TxnTile(deps, x)]),
  );
}
