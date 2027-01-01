import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'txn_detail.dart';

class TxnTile extends StatelessWidget {
  const TxnTile(this.deps, this.txn, {super.key, this.showDay = false});

  final Deps deps;
  final TxnView txn;
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final sign = switch (txn.kind) {
      TxnKind.income || TxnKind.refund => '+',
      TxnKind.expense => '−',
      // A fix carries its own sign.
      _ => '',
    };
    return ItemRow(
      title: txn.label,
      subtitle: [
        if (showDay) dayText(txn.day, deps),
        if (txn.title.isNotEmpty) ?txn.categoryName,
        if (txn.paidByName != null)
          trf('paid by {paidByName}', {'paidByName': txn.paidByName!}),
        if (txn.paidByName == null) txn.accountName,
        if (txn.isShared)
          trf('your share {money}', {'money': deps.money(txn.share)}),
      ].join(' · '),
      icon: txnIcon(txn),
      colour: txn.kind == TxnKind.expense ? txn.categoryColor : null,
      value: '$sign${deps.money(txn.amount)}',
      valueColor: sign == '+' ? context.tokens.link : null,
      onTap: () => push(context, TxnDetailScreen(deps: deps, id: txn.id)),
    );
  }
}
