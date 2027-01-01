import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/awards.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/awards.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'award_screen.dart';
import 'medal.dart';
import 'shelf_screen.dart';

class AwardsScreen extends StatelessWidget {
  const AwardsScreen({super.key, required this.deps});

  final Deps deps;

  Future<(bool, Map<String, String>)> _load() async {
    final earned = await deps.ledger.refreshAwards();
    // Looking here is looking at the summary.
    if (await deps.ledger.awardSummary() > 0) {
      await deps.ledger.db.putSetting('awards.summary', '');
    }
    return (
      await deps.ledger.setting('awards') != 'off',
      {for (final a in earned) a.id: a.earnedDay},
    );
  }

  @override
  Widget build(BuildContext context) => Watch<(bool, Map<String, String>)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (on, earned) = data;
      final t = context.tokens;
      return SubPage(
        title: tr('Awards'),
        children: [
          Panel(
            children: [
              SwitchListTile(
                key: const Key('awards-on'),
                title: Text(tr('Awards')),
                subtitle: Text(tr('For looking after money, never spending')),
                value: on,
                onChanged: (v) {
                  cues.play(Cue.tick);
                  deps.ledger.setSetting('awards', v ? 'on' : 'off');
                },
              ),
            ],
          ),
          if (on) ...[
            const SizedBox(height: 12),
            Figure(
              caption: tr('Earned so far'),
              value: trf('{n} of {total}', {
                'n': earned.length,
                'total': awards.length,
              }),
              hero: true,
            ),
            const SizedBox(height: 12),
            BigButton(
              tr('Year shelf'),
              key: const Key('shelf'),
              quiet: true,
              onPressed: () => push(context, ShelfScreen(deps: deps)),
            ),
            for (final group in AwardGroup.values) ...[
              SectionLabel(
                tr(group.label),
                trailing: trf('{n} of {total}', {
                  'n': awards
                      .where(
                        (a) => a.group == group && earned.containsKey(a.id),
                      )
                      .length,
                  'total': 6,
                }),
              ),
              Panel(
                children: [
                  for (final a in awards.where((a) => a.group == group))
                    ItemRow(
                      leading: Medal(a, earned: earned.containsKey(a.id)),
                      title: tr(a.name),
                      subtitle: tr(a.detail),
                      trailing: earned.containsKey(a.id)
                          ? Icon(
                              Icons.check_circle,
                              color: t.link,
                              semanticLabel: tr('Earned'),
                            )
                          : null,
                      onTap: earned[a.id] == null
                          ? null
                          : () => push(
                              context,
                              AwardScreen(
                                deps: deps,
                                award: a,
                                day: earned[a.id]!,
                              ),
                            ),
                    ),
                ],
              ),
            ],
          ],
        ],
      );
    },
  );
}
