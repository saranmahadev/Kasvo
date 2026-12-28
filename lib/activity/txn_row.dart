import 'package:material_ui/material_ui.dart';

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
      TxnKind.income => '+',
      TxnKind.expense => '−',
      _ => '',
    };
    return ItemRow(
      title: txn.label,
      subtitle: [
        if (showDay) dayText(txn.day, deps),
        if (txn.title.isNotEmpty) ?txn.categoryName,
        txn.accountName,
      ].join(' · '),
      icon: txnIcon(txn),
      value: '$sign${deps.money(txn.amount)}',
      valueColor: txn.kind == TxnKind.income ? context.tokens.link : null,
      onTap: () => push(context, TxnDetailScreen(deps: deps, id: txn.id)),
    );
  }
}
