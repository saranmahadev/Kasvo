import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/icons.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import '../entry/txn_form.dart';
import 'account_detail.dart';
import '../home/safe_screen.dart';
import 'account_form.dart';
import '../l10n/tr.dart';
import 'bills_screen.dart';
import 'budgets_screen.dart';
import '../data/wealth.dart';
import '../settings/templates_screen.dart';
import 'categories_screen.dart';
import 'goals_screen.dart';
import 'worth_screen.dart';
import 'loans_screen.dart';
import '../data/database.dart';

class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<AccountView>>(
    key: const Key('screen-money'),
    on: deps.ledger,
    load: () => deps.ledger.accounts(loans: true),
    builder: (context, all) {
      final accounts = [
        for (final a in all)
          if (a.type != AccountType.loan) a,
      ];
      final spendable = accounts.fold<Money>(
        Money.zero,
        (s, a) =>
            a.spendable && a.type != AccountType.card && a.currency == null
            ? s + a.balance
            : s,
      );
      final groups = {
        tr('Spendable'): accounts.where(
          (a) => a.spendable && a.type != AccountType.card,
        ),
        tr('Kept aside'): accounts.where(
          (a) => !a.spendable && a.type != AccountType.card,
        ),
        tr('To pay'): accounts.where((a) => a.type == AccountType.card),
      };
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TabTitle(tr('Money')),
          Figure(
            caption: tr('Spendable now'),
            value: deps.money(spendable),
            note: tr('Bank and cash counted in the daily number'),
          ),
          for (final MapEntry(key: name, value: list) in groups.entries)
            if (list.isNotEmpty) ...[
              SectionLabel(name),
              Panel(
                children: [
                  for (final a in list)
                    ItemRow(
                      title: a.name,
                      subtitle: tr(a.type.label),
                      icon: accountIcon(a.type),
                      value: deps.money(a.balance, a.currency),
                      onTap: () => push(
                        context,
                        AccountDetailScreen(deps: deps, id: a.id),
                      ),
                    ),
                ],
              ),
            ],
          const SizedBox(height: 16),
          BigButton(
            tr('Add account'),
            key: const Key('add-account'),
            onPressed: () => push(context, AccountForm(deps: deps)),
          ),
          const SizedBox(height: 12),
          Watch<NetWorth>(
            on: deps.ledger,
            load: deps.ledger.netWorth,
            builder: (context, worth) => Panel(
              children: [
                ItemRow(
                  title: tr('Net worth'),
                  subtitle: tr('What you have, less what you owe'),
                  value: deps.money(worth.total),
                  onTap: () => push(context, NetWorthScreen(deps: deps)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              ItemRow(
                title: tr('Budgets'),
                subtitle: tr('A limit for what you spend'),
                icon: Icons.track_changes,
                onTap: () => push(context, BudgetsScreen(deps: deps)),
              ),
              ItemRow(
                title: tr('Repeating'),
                subtitle: tr('Rent, salary and subscriptions'),
                icon: Icons.event_repeat,
                onTap: () => push(context, BillsScreen(deps: deps)),
              ),
              ItemRow(
                title: tr('Loans'),
                subtitle: tr('What you borrowed and repay'),
                icon: Icons.account_balance_outlined,
                onTap: () => push(context, LoansScreen(deps: deps)),
              ),
              ItemRow(
                title: tr('Goals'),
                subtitle: tr('Save for something you want'),
                icon: Icons.flag_outlined,
                onTap: () => push(context, GoalsScreen(deps: deps)),
              ),
              ItemRow(
                title: tr('Deposits and assets'),
                subtitle: tr('Fixed deposits, gold and more'),
                icon: Icons.shield_outlined,
                onTap: () => push(context, AssetsScreen(deps: deps)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(tr('Transfer moves money between your own accounts.')),
          const SizedBox(height: 4),
          BigButton(
            tr('Transfer'),
            quiet: true,
            onPressed: () =>
                push(context, TxnForm(deps: deps, kind: TxnKind.transfer)),
          ),
          Watch<List<AccountRow>>(
            on: deps.ledger,
            load: deps.ledger.hiddenAccounts,
            builder: (context, hidden) => hidden.isEmpty
                ? const SizedBox()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionLabel(tr('Hidden accounts')),
                      Panel(
                        children: [
                          for (final a in hidden)
                            ItemRow(
                              title: a.name,
                              trailing: TextButton(
                                key: Key('restore-${a.name}'),
                                onPressed: () =>
                                    deps.ledger.unhideAccount(a.id),
                                child: Text(tr('Restore')),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
          SectionLabel(tr('Organise')),
          Panel(
            children: [
              ItemRow(
                title: tr('Payday and set-asides'),
                subtitle: tr('Money kept out of your daily number'),
                icon: Icons.savings_outlined,
                onTap: () => push(context, PaydayScreen(deps: deps)),
              ),
              ItemRow(
                title: tr('Templates'),
                subtitle: tr('Expenses you repeat, saved for one tap'),
                icon: Icons.bolt_outlined,
                onTap: () => push(context, TemplatesScreen(deps: deps)),
              ),
              ItemRow(
                title: tr('Categories'),
                subtitle: tr('Food, travel and so on'),
                icon: Icons.category_outlined,
                onTap: () => push(context, CategoriesScreen(deps: deps)),
              ),
            ],
          ),
        ],
      );
    },
  );
}
