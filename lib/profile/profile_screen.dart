import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../awards/awards_screen.dart';
import '../data/database.dart';
import '../data/ledger.dart';
import '../data/profile.dart';
import '../design/widgets.dart';
import '../home/safe_screen.dart';
import '../l10n/tr.dart';
import '../money/bills_screen.dart';
import '../money/categories_screen.dart';
import '../settings/export_screen.dart';
import '../settings/extras_screen.dart';
import '../settings/feedback_screen.dart';
import '../settings/habits_choices.dart';
import '../settings/import_screen.dart';
import '../settings/reminders_screen.dart';
import '../settings/security_screen.dart';
import 'card.dart';
import 'edit_profile.dart';

export 'card.dart';

/// Where site/privacy.html is published.
const privacyPolicyAddress = 'kasvo.saranmahadev.in/privacy.html';

/// The card, then every setting in one place.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(String, List<AccountRow>)>(
    on: deps.ledger,
    load: () async => (deps.currency, await deps.ledger.hiddenAccounts()),
    builder: (context, data) {
      final (currency, hidden) = data;
      ItemRow row(String title, IconData icon, Widget screen, [String? note]) =>
          ItemRow(
            title: title,
            subtitle: note,
            icon: icon,
            onTap: () => push(context, screen),
          );
      return SubPage(
        title: tr('Profile'),
        // One column, so every row is there to be found and read out.
        children: [
          _Body(
            children: [
              ProfileCard(deps: deps),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('edit-profile'),
                onPressed: () async {
                  final me = await deps.ledger.profile();
                  if (!context.mounted) return;
                  await push(context, EditProfileScreen(deps: deps, me: me));
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(tr('Edit profile')),
              ),
              const SizedBox(height: 12),
              Panel(
                children: [
                  ItemRow(
                    title: tr('Awards'),
                    icon: Icons.emoji_events_outlined,
                    onTap: () => push(context, AwardsScreen(deps: deps)),
                  ),
                ],
              ),
              SectionLabel(tr('Money setup')),
              Panel(
                children: [
                  row(
                    tr('Payday'),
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
                  row(
                    tr('Hidden accounts'),
                    Icons.visibility_off_outlined,
                    HiddenAccountsScreen(deps: deps),
                    hidden.isEmpty ? tr('None') : '${hidden.length}',
                  ),
                ],
              ),
              SectionLabel(tr('App')),
              Panel(
                children: [
                  row(
                    tr('Appearance'),
                    Icons.contrast,
                    SubPage(
                      title: tr('Appearance'),
                      children: [Appearance(deps: deps)],
                    ),
                  ),
                  row(
                    tr('Reminders'),
                    Icons.notifications_none,
                    RemindersScreen(deps: deps),
                  ),
                  row(
                    tr('Widgets and greetings'),
                    Icons.widgets_outlined,
                    ExtrasScreen(deps: deps),
                  ),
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
                onChanged: (code) => _setCurrency(context, code),
              ),
              SectionLabel(tr('Privacy and data')),
              Panel(
                children: [
                  row(
                    tr('Security'),
                    Icons.lock_outline,
                    SecurityScreen(deps: deps),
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
                  ItemRow(
                    title: tr('Widget, shortcut and tile'),
                    subtitle: tr(
                      'Long-press the app icon, or add the Kasvo widget or quick settings tile from your phone',
                    ),
                    icon: Icons.bolt_outlined,
                  ),
                ],
              ),
              SectionLabel(tr('About Kasvo')),
              Panel(
                children: [
                  ItemRow(
                    title: tr('Privacy policy'),
                    icon: Icons.policy_outlined,
                    onTap: () => _openPolicy(context),
                  ),
                  ItemRow(
                    title: tr('Open-source licences'),
                    icon: Icons.description_outlined,
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Kasvo',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
    },
  );

  /// Opens the policy in the browser, or says where to read it.
  Future<void> _openPolicy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await deps.device.openPrivacyPolicy()) return;
    say(
      messenger,
      trf('Read it at {address}', {'address': privacyPolicyAddress}),
    );
  }

  Future<void> _setCurrency(BuildContext context, String code) async {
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
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

/// Accounts put out of sight, which can be brought back.
class HiddenAccountsScreen extends StatelessWidget {
  const HiddenAccountsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<AccountRow>>(
    on: deps.ledger,
    load: deps.ledger.hiddenAccounts,
    builder: (context, hidden) => SubPage(
      title: tr('Hidden accounts'),
      children: [
        if (hidden.isEmpty)
          Text(tr('No hidden accounts.'))
        else
          Panel(
            children: [
              for (final a in hidden)
                ItemRow(
                  title: a.name,
                  trailing: TextButton(
                    key: Key('restore-${a.name}'),
                    onPressed: () => deps.ledger.unhideAccount(a.id),
                    child: Text(tr('Restore')),
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}
