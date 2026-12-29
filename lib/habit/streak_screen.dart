import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/habit.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/streak.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';

/// "Level 6 · Grower".
String levelName(Streak s) => trf('Level {n} · {name}', {
  'n': s.level + 1,
  'name': tr(streakLevels[s.level].$2),
});

class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  late DateTime _month = widget.deps.ledger.clock();

  Deps get deps => widget.deps;

  void _step(int by) => setState(() {
    cues.play(Cue.tick);
    _month = DateTime(_month.year, _month.month + by);
  });

  Future<(Streak, Set<String>)> _load() async {
    final days = await deps.ledger.countedDays();
    return (streakOf(days, deps.ledger.clock()), days);
  }

  @override
  Widget build(BuildContext context) => Watch<(Streak, Set<String>)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (s, days) = data;
      final t = context.tokens;
      final from = streakLevels[s.level].$1;
      return SubPage(
        title: tr('Streak'),
        children: [
          Figure(
            caption: tr('Days in a row'),
            value: '${s.current}',
            note: s.doneToday
                ? tr('Today is counted')
                : tr('Today is still open'),
            hero: true,
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              ItemRow(title: tr('Best run'), value: '${s.best}'),
              ItemRow(title: tr('Days counted'), value: '${s.daysEver}'),
              ItemRow(title: tr('Weeks in a row'), value: '${s.weeks}'),
              ItemRow(
                title: tr('Rest days'),
                subtitle: tr('They cover a missed day by themselves'),
                value: '${s.rests}',
              ),
            ],
          ),
          SectionLabel(tr('Level')),
          Panel(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                levelName(s),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (s.nextAt case final next?) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (s.daysEver - from) / (next - from),
                  color: t.link,
                  backgroundColor: t.hairline,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  semanticsLabel: levelName(s),
                ),
                const SizedBox(height: 4),
                Text(
                  trf('{count} more days to {name}', {
                    'count': next - s.daysEver,
                    'name': tr(streakLevels[s.level + 1].$2),
                  }),
                  style: TextStyle(color: t.inkMuted),
                ),
              ],
            ],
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
          _grid(context, days),
        ],
      );
    },
  );

  Widget _grid(BuildContext context, Set<String> days) {
    final t = context.tokens;
    final last = DateTime(_month.year, _month.month + 1, 0).day;
    final blank = DateTime(_month.year, _month.month).weekday - 1;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        children: [
          for (var i = 0; i < blank; i++) const SizedBox.shrink(),
          for (var d = 1; d <= last; d++)
            () {
              final done = days.contains(
                dayOf(DateTime(_month.year, _month.month, d)),
              );
              return Semantics(
                label: done ? trf('{day}, counted', {'day': d}) : '$d',
                excludeSemantics: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: done ? t.action : t.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$d',
                      style: TextStyle(
                        color: done ? t.onAction : t.inkMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}
