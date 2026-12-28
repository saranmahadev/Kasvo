import 'package:material_ui/material_ui.dart';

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
        title: 'Reminders',
        children: [
          const Text(
            'Made on this phone. They never show names or amounts on the lock '
            'screen.',
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              SwitchListTile(
                title: const Text('Evening check-in'),
                subtitle: const Text('Skipped once you have logged something'),
                value: checkIn.isNotEmpty,
                onChanged: (on) => setReminder(
                  context,
                  deps,
                  'remind.checkin',
                  on ? '${21 * 60}' : '',
                ),
              ),
              SwitchListTile(
                title: const Text('Bills'),
                subtitle: const Text('The morning before one is due'),
                value: bills,
                onChanged: (on) =>
                    setReminder(context, deps, 'remind.bills', on ? 'yes' : ''),
              ),
              SwitchListTile(
                title: const Text('Backup'),
                subtitle: const Text('A month after the last one'),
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
            const SectionLabel('Check in at'),
            Choices<String>(
              options: const [
                ('1200', '8 pm'),
                ('1260', '9 pm'),
                ('1320', '10 pm'),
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
