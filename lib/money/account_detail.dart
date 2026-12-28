import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../entry/txn_form.dart';
import 'card_section.dart';
import 'account_form.dart';
import 'fix_balance.dart';

class AccountDetailScreen extends StatelessWidget {
  const AccountDetailScreen({super.key, required this.deps, required this.id});

  final Deps deps;
  final String id;

  Future<(AccountView?, List<TxnView>)> _load() async {
    final (from, to) = monthRange(deps.ledger.clock());
    final accounts = await deps.ledger.accounts();
    return (
      accounts.where((a) => a.id == id).firstOrNull,
      await deps.ledger.txns(accountId: id, from: from, to: to),
    );
  }

  @override
  Widget build(BuildContext context) => Watch<(AccountView?, List<TxnView>)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (a, txns) = data;
      if (a == null) return SubPage(title: tr('Account'), children: []);
      return SubPage(
        title: a.name,
        actions: [
          IconButton(
            tooltip: tr('Edit account'),
            onPressed: () => push(context, AccountForm(deps: deps, edit: a)),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            key: const Key('hide-account'),
            tooltip: tr('Hide account'),
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              final yes = await confirm(
                context,
                title: tr('Hide this account?'),
                body: tr(
                  'It leaves your lists and totals. Its records stay, and you can restore it under Manage on the Money tab.',
                ),
                action: tr('Hide'),
              );
              if (!yes) return;
              navigator.pop();
              await deps.ledger.hideAccount(id);
              cues.play(Cue.weighty);
              say(
                messenger,
                tr('Account hidden'),
                undo: () => deps.ledger.unhideAccount(id),
              );
            },
            icon: const Icon(Icons.visibility_off_outlined),
          ),
        ],
        children: [
          if (a.type == AccountType.card)
            CardSection(deps: deps, account: a)
          else
            Figure(
              caption: tr('Balance'),
              value: deps.money(a.balance, a.currency),
              note: a.currency == null ? null : '≈ ${deps.money(a.home)}',
            ),
          const SizedBox(height: 12),
          BigButton(
            tr('Add income'),
            quiet: true,
            onPressed: () => push(
              context,
              TxnForm(deps: deps, kind: TxnKind.income, from: a.id),
            ),
          ),
          const SizedBox(height: 8),
          BigButton(
            tr('Check balance'),
            quiet: true,
            onPressed: () => push(context, FixBalance(deps: deps, account: a)),
          ),
          SectionLabel(tr('This month')),
          if (txns.isEmpty)
            Text(tr('Nothing this month'))
          else
            Panel(
              children: [for (final t in txns) TxnTile(deps, t, showDay: true)],
            ),
        ],
      );
    },
  );
}
