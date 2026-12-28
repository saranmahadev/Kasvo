import 'package:material_ui/material_ui.dart';

import 'feedback_screen.dart';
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
        title: tr('Settings'),
        children: [
          SectionLabel(tr('Protect')),
          Panel(
            children: [
              row(
                tr('Security'),
                Icons.lock_outline,
                SecurityScreen(deps: deps),
              ),
            ],
          ),
          SectionLabel(tr('Make it quicker')),
          Panel(
            children: [
              row(
                tr('Reminders'),
                Icons.notifications_none,
                RemindersScreen(deps: deps),
              ),
              row(
                tr('Widgets and milestones'),
                Icons.emoji_events_outlined,
                ExtrasScreen(deps: deps),
              ),
              ItemRow(
                title: tr('Widget, shortcut and tile'),
                subtitle: tr(
                  'Long-press the app icon, or add the Kasvo widget or quick settings tile from your phone',
                ),
                icon: Icons.bolt_outlined,
              ),
            ],
          ),
          SectionLabel(tr('Your money')),
          Panel(
            children: [
              row(
                tr('Payday and set-asides'),
                Icons.savings_outlined,
                PaydayScreen(deps: deps),
              ),
              row(
                tr('Recurring bills'),
                Icons.event_repeat,
                BillsScreen(deps: deps),
              ),
              row(
                tr('Categories'),
                Icons.category_outlined,
                CategoriesScreen(deps: deps),
              ),
            ],
          ),
          SectionLabel(tr('Your data')),
          Panel(
            children: [
              row(tr('Books'), Icons.book_outlined, BooksScreen(deps: deps)),
              row(
                tr('Currencies'),
                Icons.currency_exchange,
                CurrenciesScreen(deps: deps),
              ),
              row(
                tr('Import CSV'),
                Icons.upload_file,
                ImportScreen(deps: deps),
              ),
              row(
                tr('Export and backup'),
                Icons.save_alt,
                ExportScreen(deps: deps),
              ),
            ],
          ),
          SectionLabel(tr('Appearance')),
          Appearance(deps: deps),
          SectionLabel(tr('Feel')),
          Panel(
            children: [
              row(
                tr('Sound and touch'),
                Icons.graphic_eq,
                FeedbackScreen(deps: deps),
              ),
            ],
          ),
          SectionLabel(tr('Language')),
          LanguageChoices(deps: deps),
          SectionLabel(tr('Currency')),
          Choices<String>(
            options: const [
              ('INR', 'INR'),
              ('USD', 'USD'),
              ('EUR', 'EUR'),
              ('GBP', 'GBP'),
            ],
            value: currency,
            onChanged: (code) async {
              if (code == deps.currency) return;
              final used = (await deps.ledger.accounts(loans: true)).isNotEmpty;
              if (used) {
                if (!context.mounted) return;
                final yes = await confirm(
                  context,
                  title: tr('Change the currency?'),
                  body: tr(
                    'Your amounts are not converted. Only the symbol shown beside them changes.',
                  ),
                  action: tr('Change'),
                );
                if (!yes) return;
              }
              await deps.setCurrency(code);
            },
          ),
        ],
      ),
    );
  }
}
