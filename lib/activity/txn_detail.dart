import '../feedback/cues.dart';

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
    cues.play(Cue.weighty);
    say(messenger, tr('Deleted'), undo: () => deps.ledger.restoreTxn(id));
  }

  Future<void> _repeat(BuildContext context, TxnView t) {
    final messenger = ScaffoldMessenger.of(context);
    return once('repeat.${t.id}', () async {
      final copy = await deps.ledger.addTxn(t.toDraft());
      cues.play(Cue.saved);
      say(
        messenger,
        tr('Added again for today'),
        undo: () => deps.ledger.deleteTxn(copy),
      );
    }, settle: const Duration(milliseconds: 600));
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
      if (t == null) return SubPage(title: tr('Deleted'), children: []);
      return SubPage(
        title: tr(t.kind.label),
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
                    tr('Edit'),
                    () => push(context, TxnForm(deps: deps, edit: t)),
                  ),
                if (t.kind != TxnKind.refund && t.kind != TxnKind.adjustment)
                  ('repeat', tr('Repeat'), () => _repeat(context, t)),
                if (t.kind == TxnKind.expense && t.amount != t.refunded)
                  (
                    'refund',
                    tr('Refund'),
                    () => push(context, RefundForm(deps: deps, txn: t)),
                  ),
                ('delete', tr('Delete'), () => _delete(context)),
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
                title: tr('Date and time'),
                value: '${shortDay(t.day)}, ${timeText(t.at)}',
              ),
              if (t.paidByName != null)
                ItemRow(title: tr('Paid by'), value: t.paidByName)
              else
                ItemRow(
                  title: t.kind == TxnKind.income || t.kind == TxnKind.refund
                      ? tr('Into')
                      : tr('From'),
                  value: t.accountName,
                ),
              if (t.isShared)
                ItemRow(title: tr('Your share'), value: deps.money(t.share)),
              if (t.refunded.minor > 0)
                ItemRow(title: tr('Refunded'), value: deps.money(t.refunded)),
              if (t.toAccountName != null)
                ItemRow(title: tr('To'), value: t.toAccountName),
              if (t.fee.minor > 0)
                ItemRow(title: tr('Fee'), value: deps.money(t.fee)),
              if (t.categoryName != null)
                ItemRow(title: tr('Category'), value: t.categoryName),
              if (t.note.isNotEmpty)
                ItemRow(title: tr('Note'), subtitle: t.note),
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
                  cues.play(Cue.saved);
                  say(messenger, tr('Saved as a template'));
                },
              ),
            ],
            SectionLabel(tr('Was it worth it?')),
            Choices<bool>(
              options: [(true, tr('Worth it')), (false, tr('Not worth it'))],
              value: t.worth,
              onChanged: (v) =>
                  deps.ledger.setWorth(id, v == t.worth ? null : v),
            ),
            const SizedBox(height: 12),
            if (t.currency == null)
              BigButton(
                t.isShared ? tr('Edit split') : tr('Split'),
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
