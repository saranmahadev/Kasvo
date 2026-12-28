import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../design/widgets.dart';
import '../home/safe_screen.dart';
import '../money/bills_screen.dart';
import '../l10n/tr.dart';
import '../money/categories_screen.dart';
import 'books_screen.dart';
import 'currencies_screen.dart';
import 'export_screen.dart';
import 'extras_screen.dart';
import 'habits_choices.dart';
import 'import_screen.dart';
import 'reminders_screen.dart';
import 'security_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) {
    Widget row(String title, IconData icon, Widget screen) =>
        ItemRow(title: title, icon: icon, onTap: () => push(context, screen));
    return Watch<String>(
      on: deps.ledger,
      load: () async => deps.currency,
      builder: (context, currency) => SubPage(
        title: 'Settings',
        children: [
          const SectionLabel('Protect'),
          Panel(
            children: [
              row('Security', Icons.lock_outline, SecurityScreen(deps: deps)),
            ],
          ),
          const SectionLabel('Make it quicker'),
          Panel(
            children: [
              row(
                'Reminders',
                Icons.notifications_none,
                RemindersScreen(deps: deps),
              ),
              row(
                tr('Widgets and milestones'),
                Icons.emoji_events_outlined,
                ExtrasScreen(deps: deps),
              ),
              const ItemRow(
                title: 'Widget, shortcut and tile',
                subtitle:
                    'Long-press the app icon, or add the Kasvo widget or '
                    'quick settings tile from your phone',
                icon: Icons.bolt_outlined,
              ),
            ],
          ),
          const SectionLabel('Your money'),
          Panel(
            children: [
              row(
                'Payday and set-asides',
                Icons.savings_outlined,
                PaydayScreen(deps: deps),
              ),
              row(
                'Recurring bills',
                Icons.event_repeat,
                BillsScreen(deps: deps),
              ),
              row(
                'Categories',
                Icons.category_outlined,
                CategoriesScreen(deps: deps),
              ),
            ],
          ),
          const SectionLabel('Your data'),
          Panel(
            children: [
              row(tr('Books'), Icons.book_outlined, BooksScreen(deps: deps)),
              row(
                tr('Currencies'),
                Icons.currency_exchange,
                CurrenciesScreen(deps: deps),
              ),
              row('Import CSV', Icons.upload_file, ImportScreen(deps: deps)),
              row(
                'Export and backup',
                Icons.save_alt,
                ExportScreen(deps: deps),
              ),
            ],
          ),
          const SectionLabel('Appearance'),
          Appearance(deps: deps),
          const SectionLabel('Currency'),
          Choices<String>(
            options: const [
              ('INR', 'INR'),
              ('USD', 'USD'),
              ('EUR', 'EUR'),
              ('GBP', 'GBP'),
            ],
            value: currency,
            onChanged: deps.setCurrency,
          ),
        ],
      ),
    );
  }
}
