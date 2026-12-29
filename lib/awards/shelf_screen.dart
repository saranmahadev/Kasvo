import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/awards.dart';
import '../data/habit.dart';
import '../data/wealth.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/streak.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import '../reports/month_name.dart';

typedef _Shelf = (
  Set<String> sealed,
  Set<String> days,
  List<String> goalDays,
  List<String> awardDays,
);

/// A seal for every finished month with everything sorted.
class ShelfScreen extends StatefulWidget {
  const ShelfScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends State<ShelfScreen> {
  late int _year = widget.deps.ledger.clock().year;

  Deps get deps => widget.deps;

  Future<_Shelf> _load() async => (
    await deps.ledger.sortedMonths(),
    await deps.ledger.countedDays(),
    [for (final g in await deps.ledger.goals()) ?g.closedDay],
    [for (final a in await deps.ledger.earnedAwards()) a.earnedDay],
  );

  @override
  Widget build(BuildContext context) => Watch<_Shelf>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (sealed, days, goalDays, awardDays) = data;
      final t = context.tokens;
      bool inYear(String d, int y) => d.startsWith('$y-');
      int seals(int y) => sealed.where((m) => inYear(m, y)).length;
      final mine = {
        for (final d in days)
          if (inYear(d, _year)) d,
      };
      final earlier = {
        for (final d in days) parseDay(d).year,
        for (final d in awardDays) parseDay(d).year,
      }.where((y) => y < _year).toList()..sort((a, b) => b - a);
      return SubPage(
        title: tr('Year shelf'),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: tr('Earlier'),
                onPressed: () {
                  cues.play(Cue.tick);
                  setState(() => _year--);
                },
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  trf('Your {year}', {'year': '$_year'}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: tr('Later'),
                onPressed: _year >= deps.ledger.clock().year
                    ? null
                    : () {
                        cues.play(Cue.tick);
                        setState(() => _year++);
                      },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Text(
            tr('A seal for every finished month with everything sorted'),
            textAlign: TextAlign.center,
            style: TextStyle(color: t.inkMuted),
          ),
          const SizedBox(height: 12),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (var m = 1; m <= 12; m++)
                  _seal(
                    context,
                    DateTime(_year, m),
                    sealed.contains(dayOf(DateTime(_year, m)).substring(0, 7)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              ItemRow(title: tr('Days counted'), value: '${mine.length}'),
              ItemRow(
                title: tr('Best run'),
                value: '${streakOf(mine, DateTime(_year, 12, 31)).best}',
              ),
              ItemRow(
                title: tr('Goals done'),
                value: '${goalDays.where((d) => inYear(d, _year)).length}',
              ),
            ],
          ),
          if (earlier.isNotEmpty) ...[
            SectionLabel(tr('Earlier years')),
            Panel(
              children: [
                for (final y in earlier)
                  ItemRow(
                    title: '$y',
                    subtitle: trf('{seals} seals · {awards} awards', {
                      'seals': seals(y),
                      'awards': awardDays.where((d) => inYear(d, y)).length,
                    }),
                    onTap: () => setState(() => _year = y),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );

  Widget _seal(BuildContext context, DateTime month, bool earned) {
    final t = context.tokens;
    final name = shortMonth(month);
    return Semantics(
      label: earned ? trf('{month}, sealed', {'month': name}) : name,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: earned ? t.tint : null,
          border: Border.all(color: earned ? t.link : t.hairline, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (earned) Icon(Icons.verified, color: t.link, size: 20),
            Text(name, style: TextStyle(color: earned ? t.ink : t.inkMuted)),
          ],
        ),
      ),
    );
  }
}
