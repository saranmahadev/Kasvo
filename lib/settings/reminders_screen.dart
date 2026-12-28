import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../design/widgets.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key, required this.deps});

  final Deps deps;

  Future<void> _set(BuildContext context, String key, String value) async {
    final messenger = ScaffoldMessenger.of(context);
    if (value.isNotEmpty && !await deps.device.requestNotifications()) {
      return say(messenger, 'Allow notifications for Kasvo to use reminders');
    }
    await deps.ledger.setSetting(key, value);
  }

  @override
  Widget build(BuildContext context) => Watch<(String, bool)>(
    on: deps.ledger,
    load: () async => (
      await deps.ledger.setting('remind.checkin') ?? '',
      await deps.ledger.setting('remind.bills') == 'yes',
    ),
    builder: (context, data) {
      final (checkIn, bills) = data;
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
                onChanged: (on) =>
                    _set(context, 'remind.checkin', on ? '${21 * 60}' : ''),
              ),
              SwitchListTile(
                title: const Text('Bills'),
                subtitle: const Text('The morning before one is due'),
                value: bills,
                onChanged: (on) =>
                    _set(context, 'remind.bills', on ? 'yes' : ''),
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
              onChanged: (v) => _set(context, 'remind.checkin', v),
            ),
          ],
        ],
      );
    },
  );
}
