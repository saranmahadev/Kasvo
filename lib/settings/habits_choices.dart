import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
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
      options: [
        (ThemeMode.system, tr('Match phone')),
        (ThemeMode.light, tr('Light')),
        (ThemeMode.dark, tr('Dark')),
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
    return refuse(
      messenger,
      tr('Allow notifications for Kasvo to use reminders'),
    );
  }
  await deps.ledger.setSetting(key, value);
}

/// Each language is named in itself, so it can always be found.
class LanguageChoices extends StatelessWidget {
  const LanguageChoices({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
    valueListenable: deps.languageCode,
    builder: (context, code, _) => Choices<String>(
      options: const [('en', 'English'), ('ta', 'தமிழ்')],
      value: code,
      onChanged: deps.setLanguage,
    ),
  );
}
