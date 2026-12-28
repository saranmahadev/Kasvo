import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/milestones.dart';
import '../data/widget_snapshot.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';

/// Widgets, milestones and festival greetings.
class ExtrasScreen extends StatelessWidget {
  const ExtrasScreen({super.key, required this.deps});

  final Deps deps;

  Future<(bool, bool, bool, List<Milestone>)> _load() async => (
    await deps.main.setting('widget.amounts') == 'yes',
    await deps.ledger.setting('milestones') != 'off',
    await deps.main.setting('seasonal') != 'off',
    await deps.ledger.milestones(),
  );

  @override
  Widget build(BuildContext context) =>
      Watch<(bool, bool, bool, List<Milestone>)>(
        on: deps.ledger,
        load: _load,
        builder: (context, data) {
          final (amounts, milestones, seasonal, list) = data;
          return SubPage(
            title: tr('Widgets and milestones'),
            children: [
              CueSwitch(
                title: Text(tr('Show amounts on widgets')),
                subtitle: Text(
                  tr('Anyone who sees your home screen can read them'),
                ),
                value: amounts,
                onChanged: (on) async {
                  await deps.main.setSetting(
                    'widget.amounts',
                    on ? 'yes' : 'no',
                  );
                  await deps.device.updateWidgets(await widgetSnapshot(deps));
                  await deps.ledger.changed();
                },
              ),
              CueSwitch(
                title: Text(tr('Festival greetings')),
                value: seasonal,
                onChanged: (on) async {
                  await deps.main.setSetting('seasonal', on ? 'yes' : 'off');
                  await deps.ledger.changed();
                },
              ),
              CueSwitch(
                title: Text(tr('Milestones')),
                value: milestones,
                onChanged: (on) async {
                  await deps.ledger.setSetting('milestones', on ? 'on' : 'off');
                  await deps.ledger.changed();
                },
              ),
              if (milestones)
                Panel(
                  children: [
                    for (final m in list)
                      ItemRow(
                        title: tr(m.title),
                        subtitle: tr(m.hint),
                        icon: m.done
                            ? Icons.emoji_events
                            : Icons.emoji_events_outlined,
                        value: m.done ? tr('Done') : null,
                      ),
                  ],
                ),
            ],
          );
        },
      );
}
