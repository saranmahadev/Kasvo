import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../design/widgets.dart';

/// Match the phone, light or dark.
class Appearance extends StatelessWidget {
  const Appearance({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: deps.themeMode,
    builder: (context, mode, _) => Choices<ThemeMode>(
      options: const [
        (ThemeMode.system, 'Match phone'),
        (ThemeMode.light, 'Light'),
        (ThemeMode.dark, 'Dark'),
      ],
      value: mode,
      onChanged: deps.setThemeMode,
    ),
  );
}

/// Turns a reminder on or off, asking to notify the first time.
Future<void> setReminder(
  BuildContext context,
  Deps deps,
  String key,
  String value,
) async {
  final messenger = ScaffoldMessenger.of(context);
  if (value.isNotEmpty && !await deps.device.requestNotifications()) {
    return say(messenger, 'Allow notifications for Kasvo to use reminders');
  }
  await deps.ledger.setSetting(key, value);
}
