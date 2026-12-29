import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../settings/export_screen.dart';
import '../settings/habits_choices.dart';
import 'steps.dart';

/// Frequent categories, reminders and appearance.
class HabitsStep extends StatefulWidget {
  const HabitsStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<HabitsStep> createState() => _HabitsStepState();
}

class _HabitsStepState extends State<HabitsStep> {
  List<CategoryRow> _categories = [];
  final _picked = <String>{};

  Deps get deps => widget.deps;

  @override
  void initState() {
    super.initState();
    deps.ledger.categories().then((c) {
      if (mounted) setState(() => _categories = c);
    });
  }

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 6,
    title: tr('Make logging effortless'),
    why: tr('Your picks show first when you add an expense.'),
    onContinue: () async {
      await deps.ledger.preferCategories([
        for (final c in _categories)
          if (_picked.contains(c.id)) c.id,
      ]);
      cues.play(Cue.saved);
      widget.onNext();
    },
    children: [
      SectionLabel(tr('What do you buy most?')),
      Wrap(
        spacing: 8,
        children: [
          for (final c in _categories)
            FilterChip(
              key: Key('choice-${c.name}'),
              label: Text(c.name),
              selected: _picked.contains(c.id),
              onSelected: (on) {
                cues.play(Cue.tick);
                setState(() => on ? _picked.add(c.id) : _picked.remove(c.id));
              },
            ),
        ],
      ),
      SectionLabel(tr('Reminders')),
      Watch<(bool, bool)>(
        on: deps.ledger,
        load: () async => (
          (await deps.ledger.setting('remind.checkin') ?? '').isNotEmpty,
          await deps.ledger.setting('remind.bills') == 'yes',
        ),
        builder: (context, on) => Panel(
          children: [
            CueSwitch(
              title: Text(tr('Evening check-in')),
              subtitle: Text(tr('At 9 pm, only if nothing was logged')),
              value: on.$1,
              onChanged: (v) => setReminder(
                context,
                deps,
                'remind.checkin',
                v ? '${21 * 60}' : '',
              ),
            ),
            CueSwitch(
              title: Text(tr('Bills')),
              subtitle: Text(tr('The morning before one is due')),
              value: on.$2,
              onChanged: (v) =>
                  setReminder(context, deps, 'remind.bills', v ? 'yes' : ''),
            ),
          ],
        ),
      ),
      SectionLabel(tr('Appearance')),
      Appearance(deps: deps),
    ],
  );
}

/// A backup is the only way back, so offer the first one now.
class BackupStep extends StatefulWidget {
  const BackupStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<BackupStep> createState() => _BackupStepState();
}

class _BackupStepState extends State<BackupStep> {
  bool _remind = false;

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 7,
    title: tr('Keep it recoverable'),
    why: tr(
      'There is no account and no server. A backup is the only way back if this phone is lost or you forget the PIN.',
    ),
    onSkip: widget.onNext,
    children: [
      CueSwitch(
        title: Text(tr('Remind me to back up')),
        subtitle: Text(tr('Once a month, on this phone')),
        value: _remind,
        onChanged: (v) async {
          await setReminder(
            context,
            widget.deps,
            'remind.backup',
            v ? 'yes' : '',
          );
          final on = await widget.deps.ledger.setting('remind.backup') == 'yes';
          if (mounted) setState(() => _remind = on);
        },
      ),
      BackupForm(
        deps: widget.deps,
        button: tr('Save first backup'),
        onSaved: widget.onNext,
      ),
    ],
  );
}
