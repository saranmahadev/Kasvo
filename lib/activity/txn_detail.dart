import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../entry/txn_form.dart';

String dayText(String day, Deps deps) => dayLabel(day, deps.ledger.clock());

String timeText(DateTime t) =>
    '${t.hour % 12 == 0 ? 12 : t.hour % 12}:'
    '${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'am' : 'pm'}';

class TxnDetailScreen extends StatelessWidget {
  const TxnDetailScreen({super.key, required this.deps, required this.id});

  final Deps deps;
  final String id;

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await deps.ledger.deleteTxn(id);
    say(messenger, 'Deleted', undo: () => deps.ledger.restoreTxn(id));
  }

  Future<void> _repeat(BuildContext context, TxnView t) async {
    final messenger = ScaffoldMessenger.of(context);
    final copy = await deps.ledger.addTxn(t.toDraft());
    say(
      messenger,
      'Added again for today',
      undo: () => deps.ledger.deleteTxn(copy),
    );
  }

  @override
  Widget build(BuildContext context) => Watch<TxnView?>(
    on: deps.ledger,
    load: () => deps.ledger.txn(id),
    builder: (context, t) {
      if (t == null) return const SubPage(title: 'Deleted', children: []);
      return SubPage(
        title: t.kind.label,
        children: [
          Figure(caption: t.label, value: deps.money(t.amount)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (key, label, action) in [
                (
                  'edit',
                  'Edit',
                  () => push(context, TxnForm(deps: deps, edit: t)),
                ),
                ('repeat', 'Repeat', () => _repeat(context, t)),
                ('delete', 'Delete', () => _delete(context)),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: OutlinedButton(
                      key: Key(key),
                      onPressed: action,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(label),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              ItemRow(
                title: 'Date and time',
                value: '${shortDay(t.day)}, ${timeText(t.at)}',
              ),
              ItemRow(
                title: t.kind == TxnKind.income ? 'Into' : 'From',
                value: t.accountName,
              ),
              if (t.toAccountName != null)
                ItemRow(title: 'To', value: t.toAccountName),
              if (t.fee.minor > 0)
                ItemRow(title: 'Fee', value: deps.money(t.fee)),
              if (t.categoryName != null)
                ItemRow(title: 'Category', value: t.categoryName),
              if (t.note.isNotEmpty) ItemRow(title: 'Note', subtitle: t.note),
            ],
          ),
        ],
      );
    },
  );
}
