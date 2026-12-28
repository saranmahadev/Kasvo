import 'package:material_ui/material_ui.dart';

import 'cues.dart';

/// A switch row that is felt when flipped.
class CueSwitch extends StatelessWidget {
  const CueSwitch({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: title,
    subtitle: subtitle,
    value: value,
    enableFeedback: false,
    onChanged: onChanged == null
        ? null
        : (v) {
            onChanged!(v);
            cues.play(Cue.tick);
          },
  );
}
