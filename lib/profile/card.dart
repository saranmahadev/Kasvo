import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../awards/medal.dart';
import '../data/awards.dart';
import '../data/habit.dart';
import '../data/profile.dart';
import '../domain/streak.dart';
import '../habit/streak_screen.dart';
import '../design/widgets.dart';
import '../domain/awards.dart';
import '../domain/day.dart';
import '../l10n/tr.dart';
import 'avatar.dart';
import 'background.dart';

/// The person's card, on the background they chose.
class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.deps});

  final Deps deps;

  /// The award chosen for the card, while awards are on.
  Future<Award?> _shown() async {
    if (await deps.ledger.setting('awards') == 'off') return null;
    final id = await deps.ledger.setting('awards.shown');
    return awards.where((a) => a.id == id).firstOrNull;
  }

  @override
  Widget build(BuildContext context) =>
      Watch<(Profile, List<Background>, Streak, int, Award?)>(
        on: deps.ledger,
        load: () async => (
          await deps.ledger.profile(),
          await loadBackgrounds(),
          await deps.ledger.streak(),
          await deps.ledger.setting('awards') == 'off'
              ? 0
              : (await deps.ledger.earnedAwards()).length,
          await _shown(),
        ),
        builder: (context, data) {
          final (me, all, streak, count, shown) = data;
          final back = all.firstWhere(
            (b) => b.id == me.background,
            orElse: () => all.last,
          );
          final ink = TextStyle(color: back.ink);
          return ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: CustomPaint(
              painter: BackgroundPainter(back),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 190),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Avatar(
                        name: me.name,
                        avatar: me.avatar,
                        photo: me.photo,
                        size: 64,
                      ),
                      const SizedBox(height: 40),
                      Text(
                        me.name.isEmpty ? tr('Your profile') : me.name,
                        style: ink.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (me.since != null)
                        Text(
                          trf('With Kasvo since {month}', {
                            'month': monthLabel(parseDay(me.since!)),
                          }),
                          style: ink,
                        ),
                      Text(
                        [
                          trf('{count}-day streak', {'count': streak.current}),
                          if (count == 1) tr('1 award'),
                          if (count > 1)
                            trf('{count} awards', {'count': count}),
                          levelName(streak),
                        ].join(' · '),
                        style: ink.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (shown != null)
                        Row(
                          children: [
                            Medal(shown, earned: true, size: 28),
                            const SizedBox(width: 8),
                            Flexible(child: Text(tr(shown.name), style: ink)),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
}
