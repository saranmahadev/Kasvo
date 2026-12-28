import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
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

/// Where the money is first; everything else is one tap further.
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(List<AccountView>, NetWorth)>(
    key: const Key('screen-money'),
    on: deps.ledger,
    load: () async =>
        (await deps.ledger.accounts(loans: true), await deps.ledger.netWorth()),
    builder: (context, data) {
      final (all, worth) = data;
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
      // Money to spend, then money kept aside, then cards to pay.
      int order(AccountView a) =>
          a.type == AccountType.card ? 2 : (a.spendable ? 0 : 1);
      final sorted = [
        for (var i = 0; i < 3; i++) ...accounts.where((a) => order(a) == i),
      ];
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TabTitle(
            tr('Money'),
            trailing: IconButton(
              key: const Key('manage'),
              tooltip: tr('Manage'),
              onPressed: () => push(context, ManageMoneyScreen(deps: deps)),
              icon: const Icon(Icons.tune),
            ),
          ),
          _Summary(deps: deps, spendable: spendable, worth: worth.total),
          const SizedBox(height: 16),
          if (sorted.isNotEmpty)
            Panel(
              children: [
                for (final a in sorted)
                  ItemRow(
                    title: a.name,
                    // Said only where it changes what the money is.
                    subtitle: switch (order(a)) {
                      1 => tr('Kept aside'),
                      2 => tr('To pay'),
                      _ => null,
                    },
                    icon: accountIcon(a.type),
                    value: deps.money(a.balance, a.currency),
                    onTap: () => push(
                      context,
                      AccountDetailScreen(deps: deps, id: a.id),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton.icon(
                key: const Key('add-account'),
                onPressed: () => push(context, AccountForm(deps: deps)),
                icon: const Icon(Icons.add, size: 18),
                label: Text(tr('Add account')),
              ),
              TextButton.icon(
                onPressed: () =>
                    push(context, TxnForm(deps: deps, kind: TxnKind.transfer)),
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: Text(tr('Transfer')),
              ),
            ],
          ),
          SectionLabel(tr('Plan')),
          _Tiles([
            (tr('Budgets'), Icons.track_changes, BudgetsScreen(deps: deps)),
            (tr('Repeating'), Icons.event_repeat, BillsScreen(deps: deps)),
            (tr('Goals'), Icons.flag_outlined, GoalsScreen(deps: deps)),
            (
              tr('Loans'),
              Icons.account_balance_outlined,
              LoansScreen(deps: deps),
            ),
          ]),
        ],
      );
    },
  );
}

/// The one figure that matters, with net worth a tap below it.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.deps,
    required this.spendable,
    required this.worth,
  });

  final Deps deps;
  final Money spendable, worth;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = TextStyle(color: t.onHero);
    return Panel(
      color: t.hero,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Spendable now'), style: ink),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  deps.money(spendable),
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: t.onHero,
                  ),
                ),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: () => push(context, NetWorthScreen(deps: deps)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
            child: Row(
              children: [
                Expanded(child: Text(tr('Net worth'), style: ink)),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      deps.money(worth),
                      style: ink.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: t.onHero),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Two to a row, each as tall as its words need.
class _Tiles extends StatelessWidget {
  const _Tiles(this.items);

  final List<(String, IconData, Widget)> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget tile((String, IconData, Widget) item) => Expanded(
      child: Panel(
        children: [
          InkWell(
            onTap: () => push(context, item.$3),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(item.$2, color: t.link),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.$1,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile(items[i]),
                  const SizedBox(width: 8),
                  tile(items[i + 1]),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// What is set up once and visited rarely.
class ManageMoneyScreen extends StatelessWidget {
  const ManageMoneyScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<AccountRow>>(
    on: deps.ledger,
    load: deps.ledger.hiddenAccounts,
    builder: (context, hidden) {
      ItemRow row(String title, String text, IconData icon, Widget to) =>
          ItemRow(
            title: title,
            subtitle: text,
            icon: icon,
            onTap: () => push(context, to),
          );
      return SubPage(
        title: tr('Manage'),
        children: [
          Panel(
            children: [
              row(
                tr('Payday and set-asides'),
                tr('Money kept out of your daily number'),
                Icons.savings_outlined,
                PaydayScreen(deps: deps),
              ),
              row(
                tr('Categories'),
                tr('Food, travel and so on'),
                Icons.category_outlined,
                CategoriesScreen(deps: deps),
              ),
              row(
                tr('Templates'),
                tr('Expenses you repeat, saved for one tap'),
                Icons.bolt_outlined,
                TemplatesScreen(deps: deps),
              ),
              row(
                tr('Deposits and assets'),
                tr('Fixed deposits, gold and more'),
                Icons.shield_outlined,
                AssetsScreen(deps: deps),
              ),
            ],
          ),
          if (hidden.isNotEmpty) ...[
            SectionLabel(tr('Hidden accounts')),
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
        ],
      );
    },
  );
}
