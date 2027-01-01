import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import '../reports/calendar_screen.dart';
import '../reports/reports_screen.dart';
import '../reports/trends_screen.dart';
import 'txn_row.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late DateTime _month = widget.deps.ledger.clock();
  final _query = TextEditingController();
  TxnKind? _kind;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _step(int by) {
    cues.play(Cue.tick);
    setState(() => _month = DateTime(_month.year, _month.month + by));
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    final (from, to) = monthRange(_month);
    return ListView(
      key: const Key('screen-activity'),
      padding: const EdgeInsets.all(20),
      children: [
        TabTitle(
          tr('Activity'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('calendar'),
                tooltip: tr('Calendar'),
                onPressed: () => push(context, CalendarScreen(deps: deps)),
                icon: const Icon(Icons.calendar_month_outlined),
              ),
              IconButton(
                key: const Key('trends'),
                tooltip: tr('Trends'),
                onPressed: () => push(context, TrendsScreen(deps: deps)),
                icon: const Icon(Icons.trending_up),
              ),
              IconButton(
                key: const Key('reports'),
                tooltip: tr('Reports'),
                onPressed: () => push(context, ReportsScreen(deps: deps)),
                icon: const Icon(Icons.analytics_outlined),
              ),
            ],
          ),
        ),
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
        Field(
          label: tr('Search this month'),
          controller: _query,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Choices<TxnKind?>(
          options: [
            (null, tr('All')),
            (TxnKind.expense, tr('Expenses')),
            (TxnKind.income, tr('Income')),
            (TxnKind.transfer, tr('Transfers')),
          ],
          value: _kind,
          onChanged: (k) => setState(() => _kind = k),
        ),
        Watch<List<TxnView>>(
          on: deps.ledger,
          of: (from, to, _query.text, _kind),
          load: () => deps.ledger.txns(
            from: from,
            to: to,
            query: _query.text,
            kind: _kind,
          ),
          builder: (context, txns) {
            if (txns.isEmpty) {
              return Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  tr('Nothing here yet'),
                  textAlign: TextAlign.center,
                ),
              );
            }
            final days = <String, List<TxnView>>{};
            for (final t in txns) {
              (days[t.day] ??= []).add(t);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final MapEntry(key: day, value: list) in days.entries) ...[
                  SectionLabel(
                    dayLabel(day, deps.ledger.clock()),
                    trailing: _spentText(list),
                  ),
                  Panel(children: [for (final t in list) TxnTile(deps, t)]),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  String? _spentText(List<TxnView> list) {
    final spent = list.fold<Money>(Money.zero, (sum, t) => sum + t.spending);
    return spent == Money.zero
        ? null
        : trf('Spent {money}', {'money': widget.deps.money(spent)});
  }
}
