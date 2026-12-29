import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../design/widgets.dart';
import '../domain/awards.dart';
import '../l10n/tr.dart';
import 'award_screen.dart';
import 'awards_screen.dart';
import 'medal.dart';

/// Home's line about awards not yet looked at. It never covers anything.
class AwardNews extends StatelessWidget {
  const AwardNews({
    super.key,
    required this.deps,
    required this.unseen,
    required this.summary,
  });

  final Deps deps;

  /// Id and the day earned, oldest first.
  final List<(String, String)> unseen;

  /// How many were granted quietly after an upgrade.
  final int summary;

  @override
  Widget build(BuildContext context) {
    if (summary > 0) {
      return Panel(
        children: [
          ItemRow(
            key: const Key('award-summary'),
            icon: Icons.emoji_events_outlined,
            title: summary == 1
                ? tr('1 award for what you’ve already done')
                : trf('{count} awards for what you’ve already done', {
                    'count': summary,
                  }),
            onTap: () => push(context, AwardsScreen(deps: deps)),
          ),
        ],
      );
    }
    final (id, day) = unseen.first;
    final award = awards.firstWhere((a) => a.id == id);
    return Panel(
      children: [
        ItemRow(
          key: const Key('new-award'),
          leading: Medal(award, earned: true),
          title: trf('New award: {name}', {'name': tr(award.name)}),
          subtitle: unseen.length == 1
              ? tr(award.detail)
              : trf('And {count} more', {'count': unseen.length - 1}),
          onTap: () =>
              push(context, AwardScreen(deps: deps, award: award, day: day)),
        ),
      ],
    );
  }
}
