import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/insights.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../money/bills_screen.dart';
import '../money/fix_balance.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  bool _had = false;

  Deps get deps => widget.deps;

  Future<Inbox> _load() async {
    final inbox = await deps.ledger.inbox();
    if (inbox.count > 0) {
      _had = true;
    } else if (_had) {
      _had = false;
      await deps.ledger.setSetting('inbox.cleared', 'yes');
    }
    return inbox;
  }

  @override
  Widget build(BuildContext context) => Watch<Inbox>(
    on: deps.ledger,
    load: _load,
    builder: (context, inbox) => SubPage(
      title: tr('To review'),
      children: [
        if (inbox.count == 0) Text(tr('All clear.')),
        if (inbox.bills.isNotEmpty) ...[
          SectionLabel(tr('Bills')),
          Panel(
            children: [
              for (final b in inbox.bills)
                ItemRow(
                  title: '${b.name} · ${deps.money(b.amount)}',
                  subtitle: trf('Due {shortDay}', {
                    'shortDay': shortDay(b.due),
                  }),
                  trailing: FilledButton.tonal(
                    onPressed: () => quickPay(context, deps, b),
                    child: Text(doneWord(b.kind)),
                  ),
                ),
            ],
          ),
        ],
        if (inbox.repayments.isNotEmpty) ...[
          SectionLabel(tr('Was this a repayment?')),
          Panel(
            children: [
              for (final (t, p) in inbox.repayments)
                ItemRow(
                  title: trf('{name} sent {money}?', {
                    'name': p.name,
                    'money': deps.money(t.amount),
                  }),
                  subtitle: trf('Recorded as income {shortDay}', {
                    'shortDay': shortDay(t.day),
                  }),
                  trailing: FilledButton.tonal(
                    onPressed: () {
                      cues.play(Cue.saved);
                      deps.ledger.asRepayment(t.id, p.id);
                    },
                    child: Text(tr('Yes')),
                  ),
                ),
            ],
          ),
        ],
        if (inbox.uncategorised.isNotEmpty) ...[
          SectionLabel(tr('Still in Other')),
          Panel(
            children: [
              for (final t in inbox.uncategorised)
                TxnTile(deps, t, showDay: true),
            ],
          ),
        ],
        if (inbox.unchecked.isNotEmpty) ...[
          SectionLabel(tr('Check these balances')),
          Panel(
            children: [
              for (final a in inbox.unchecked)
                ItemRow(
                  title: a.name,
                  value: deps.money(a.balance),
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
