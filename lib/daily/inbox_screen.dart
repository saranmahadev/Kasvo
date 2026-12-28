import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/insights.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../money/bills_screen.dart';
import '../money/fix_balance.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<Inbox>(
    on: deps.ledger,
    load: deps.ledger.inbox,
    builder: (context, inbox) => SubPage(
      title: 'To review',
      children: [
        if (inbox.count == 0) const Text('All clear.'),
        if (inbox.bills.isNotEmpty) ...[
          const SectionLabel('Bills'),
          Panel(
            children: [
              for (final b in inbox.bills)
                ItemRow(
                  title: '${b.name} · ${deps.money(b.amount)}',
                  subtitle: 'Due ${shortDay(b.due)}',
                  trailing: FilledButton.tonal(
                    onPressed: () => quickPay(context, deps, b),
                    child: Text(doneWord(b.kind)),
                  ),
                ),
            ],
          ),
        ],
        if (inbox.repayments.isNotEmpty) ...[
          const SectionLabel('Was this a repayment?'),
          Panel(
            children: [
              for (final (t, p) in inbox.repayments)
                ItemRow(
                  title: '${p.name} sent ${deps.money(t.amount)}?',
                  subtitle: 'Recorded as income ${shortDay(t.day)}',
                  trailing: FilledButton.tonal(
                    onPressed: () => deps.ledger.asRepayment(t.id, p.id),
                    child: const Text('Yes'),
                  ),
                ),
            ],
          ),
        ],
        if (inbox.uncategorised.isNotEmpty) ...[
          const SectionLabel('Still in Other'),
          Panel(
            children: [
              for (final t in inbox.uncategorised)
                TxnTile(deps, t, showDay: true),
            ],
          ),
        ],
        if (inbox.unchecked.isNotEmpty) ...[
          const SectionLabel('Check these balances'),
          Panel(
            children: [
              for (final a in inbox.unchecked)
                ItemRow(
                  title: a.name,
                  value: deps.money(a.balance, a.currency),
                  onTap: () =>
                      push(context, FixBalance(deps: deps, account: a)),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}
