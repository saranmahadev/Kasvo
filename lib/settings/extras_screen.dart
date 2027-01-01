import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/widget_snapshot.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';

/// Widgets and festival greetings.
class ExtrasScreen extends StatelessWidget {
  const ExtrasScreen({super.key, required this.deps});

  final Deps deps;

  Future<(bool, bool)> _load() async => (
    await deps.ledger.setting('widget.amounts') == 'yes',
    await deps.ledger.setting('seasonal') != 'off',
  );

  @override
  Widget build(BuildContext context) => Watch<(bool, bool)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (amounts, seasonal) = data;
      return SubPage(
        title: tr('Widgets and greetings'),
        children: [
          CueSwitch(
            title: Text(tr('Show amounts on widgets')),
            subtitle: Text(
              tr('Anyone who sees your home screen can read them'),
            ),
            value: amounts,
            onChanged: (on) async {
              await deps.ledger.setSetting('widget.amounts', on ? 'yes' : 'no');
              await deps.device.updateWidgets(await widgetSnapshot(deps));
              await deps.ledger.changed();
            },
          ),
          CueSwitch(
            title: Text(tr('Festival greetings')),
            value: seasonal,
            onChanged: (on) async {
              await deps.ledger.setSetting('seasonal', on ? 'yes' : 'off');
              await deps.ledger.changed();
            },
          ),
        ],
      );
    },
  );
}
