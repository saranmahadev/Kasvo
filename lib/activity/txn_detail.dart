import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/organise.dart';
import '../entry/details_screen.dart';
import '../l10n/tr.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../entry/txn_form.dart';
import '../shared/refund_form.dart';
import '../shared/split_screen.dart';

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

  Future<void> _split(BuildContext context, TxnView t) async {
    final result = await push<SplitResult>(
      context,
      SplitScreen(deps: deps, total: t.amount, initial: SplitResult.of(t)),
    );
    if (result == null) return;
    final lastAccount = await deps.ledger.lastAccountId();
    await deps.ledger.updateTxn(
      t.id,
      TxnDraft.expense(
        t.amount,
        t.accountId.isNotEmpty ? t.accountId : lastAccount ?? '',
        categoryId: t.categoryId,
        title: t.title,
        note: t.note,
        at: t.at,
        billId: t.billId,
        shares: result.shares,
        paidBy: result.paidBy,
        myShare: result.myShare,
      ),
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
          Figure(
            caption: t.label,
            value: deps.money(t.amount, t.currency),
            note: t.homeAmount == null
                ? null
                : '≈ ${deps.money(t.homeAmount!)}',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (key, label, action) in [
                if (t.kind != TxnKind.refund && t.kind != TxnKind.adjustment)
                  (
                    'edit',
                    'Edit',
                    () => push(context, TxnForm(deps: deps, edit: t)),
                  ),
                if (t.kind != TxnKind.refund && t.kind != TxnKind.adjustment)
                  ('repeat', 'Repeat', () => _repeat(context, t)),
                if (t.kind == TxnKind.expense && t.amount != t.refunded)
                  (
                    'refund',
                    'Refund',
                    () => push(context, RefundForm(deps: deps, txn: t)),
                  ),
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
              if (t.paidByName != null)
                ItemRow(title: 'Paid by', value: t.paidByName)
              else
                ItemRow(
                  title: t.kind == TxnKind.income || t.kind == TxnKind.refund
                      ? 'Into'
                      : 'From',
                  value: t.accountName,
                ),
              if (t.isShared)
                ItemRow(title: 'Your share', value: deps.money(t.share)),
              if (t.refunded.minor > 0)
                ItemRow(title: 'Refunded', value: deps.money(t.refunded)),
              if (t.toAccountName != null)
                ItemRow(title: 'To', value: t.toAccountName),
              if (t.fee.minor > 0)
                ItemRow(title: 'Fee', value: deps.money(t.fee)),
              if (t.categoryName != null)
                ItemRow(title: 'Category', value: t.categoryName),
              if (t.note.isNotEmpty) ItemRow(title: 'Note', subtitle: t.note),
              if (t.orig != null)
                ItemRow(
                  title: tr('Price'),
                  value: deps.money(t.orig!.$2, t.orig!.$1),
                ),
              if (t.place.isNotEmpty)
                ItemRow(title: tr('Place'), value: t.place),
              if (t.tags.isNotEmpty)
                ItemRow(title: tr('Tags'), subtitle: t.tags.values.join(', ')),
            ],
          ),
          if (t.kind == TxnKind.expense) ...[
            _Receipt(deps: deps, id: id),
            if (t.paidBy == null) ...[
              const SizedBox(height: 8),
              BigButton(
                tr('Make template'),
                quiet: true,
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await deps.ledger.templateFrom(id);
                  say(messenger, tr('Saved as a template'));
                },
              ),
            ],
            const SectionLabel('Was it worth it?'),
            Choices<bool>(
              options: const [(true, 'Worth it'), (false, 'Not worth it')],
              value: t.worth,
              onChanged: (v) =>
                  deps.ledger.setWorth(id, v == t.worth ? null : v),
            ),
            const SizedBox(height: 12),
            if (t.currency == null)
              BigButton(
                t.isShared ? 'Edit split' : 'Split',
                quiet: true,
                onPressed: () => _split(context, t),
              ),
          ],
        ],
      );
    },
  );
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.deps, required this.id});

  final Deps deps;
  final String id;

  Future<void> _attach({required bool camera}) async {
    final bytes = await deps.device.pickPhoto(camera: camera);
    if (bytes != null) await deps.ledger.setReceipt(id, bytes);
  }

  @override
  Widget build(BuildContext context) => Watch<Object>(
    on: deps.ledger,
    // False stands for "none", as a load may not be null.
    load: () async => await deps.ledger.receipt(id) ?? false,
    builder: (context, bytes) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(tr('Receipt')),
        if (bytes is Uint8List) ...[
          ReceiptImage(bytes),
          TextButton(
            onPressed: () => deps.ledger.setReceipt(id, null),
            child: Text(tr('Remove photo')),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: BigButton(
                  tr('Take photo'),
                  quiet: true,
                  onPressed: () => _attach(camera: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BigButton(
                  tr('Choose photo'),
                  quiet: true,
                  onPressed: () => _attach(camera: false),
                ),
              ),
            ],
          ),
      ],
    ),
  );
}
