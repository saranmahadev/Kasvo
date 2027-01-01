import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../l10n/tr.dart';
import '../app/deps.dart';
import '../design/widgets.dart';
import 'habits_choices.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(String, bool, bool)>(
    on: deps.ledger,
    load: () async => (
      await deps.ledger.setting('remind.checkin') ?? '',
      await deps.ledger.setting('remind.bills') == 'yes',
      await deps.ledger.setting('remind.backup') == 'yes',
    ),
    builder: (context, data) {
      final (checkIn, bills, backup) = data;
      return SubPage(
        title: tr('Reminders'),
        children: [
          Text(
            tr(
              'Made on this phone. They never show names or amounts on the lock screen.',
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              CueSwitch(
                title: Text(tr('Evening check-in')),
                subtitle: Text(tr('Skipped once you have logged something')),
                value: checkIn.isNotEmpty,
                onChanged: (on) => setReminder(
                  context,
                  deps,
                  'remind.checkin',
                  on ? '${21 * 60}' : '',
                ),
              ),
              CueSwitch(
                title: Text(tr('Bills')),
                subtitle: Text(tr('The morning before one is due')),
                value: bills,
                onChanged: (on) =>
                    setReminder(context, deps, 'remind.bills', on ? 'yes' : ''),
              ),
              CueSwitch(
                title: Text(tr('Backup')),
                subtitle: Text(tr('A month after the last one')),
                value: backup,
                onChanged: (on) => setReminder(
                  context,
                  deps,
                  'remind.backup',
                  on ? 'yes' : '',
                ),
              ),
            ],
          ),
          if (checkIn.isNotEmpty) ...[
            SectionLabel(tr('Check in at')),
            Choices<String>(
              options: [
                ('1200', tr('8 pm')),
                ('1260', tr('9 pm')),
                ('1320', tr('10 pm')),
              ],
              value: checkIn,
              onChanged: (v) => setReminder(context, deps, 'remind.checkin', v),
            ),
          ],
        ],
      );
    },
  );
}
