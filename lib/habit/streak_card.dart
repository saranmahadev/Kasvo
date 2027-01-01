import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/habit.dart';
import '../design/widgets.dart';
import '../domain/streak.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'streak_screen.dart';

/// Home's line about the habit, with the way to count a day without spending.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.deps, required this.streak});

  final Deps deps;
  final Streak streak;

  @override
  Widget build(BuildContext context) => Panel(
    children: [
      ItemRow(
        key: const Key('streak'),
        icon: Icons.local_fire_department_outlined,
        title: trf('{count}-day streak', {'count': streak.current}),
        subtitle: streak.doneToday
            ? tr('Today is counted')
            : tr('Log something, or mark no spending'),
        onTap: () => push(context, StreakScreen(deps: deps)),
      ),
      if (!streak.doneToday)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: FilledButton.tonal(
            key: const Key('no-spend'),
            onPressed: () async {
              cues.play(Cue.saved);
              await deps.ledger.noSpendToday();
            },
            child: Text(tr('No spend today')),
          ),
        ),
    ],
  );
}
