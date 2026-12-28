import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../design/widgets.dart';
import '../feedback/cue_widgets.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';

class FeedbackScreen extends StatelessWidget {
  const FeedbackScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(bool, bool)>(
    on: deps.ledger,
    load: () async => (cues.sound, cues.haptic),
    builder: (context, data) {
      final (sound, haptic) = data;
      Widget tryRow(String name, Cue cue) => ItemRow(
        title: name,
        icon: Icons.play_arrow,
        onTap: () => cues.play(cue),
      );
      return SubPage(
        title: tr('Sound and touch'),
        children: [
          CueSwitch(
            title: Text(tr('Sounds')),
            subtitle: Text(tr('Silent when your phone is silent')),
            value: sound,
            onChanged: (on) => deps.setSounds(on),
          ),
          CueSwitch(
            title: Text(tr('Haptics')),
            subtitle: Text(tr('Follows your phone’s touch feedback setting')),
            value: haptic,
            onChanged: (on) => deps.setHaptics(on),
          ),
          SectionLabel(tr('Try them')),
          Panel(
            children: [
              tryRow(tr('Key press'), Cue.tick),
              tryRow(tr('Record saved'), Cue.saved),
              tryRow(tr('Paid or settled'), Cue.cleared),
              tryRow(tr('Achievement'), Cue.reward),
              tryRow(tr('Cannot save'), Cue.refused),
            ],
          ),
        ],
      );
    },
  );
}
