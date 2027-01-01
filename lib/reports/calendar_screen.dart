import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/reports.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';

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
