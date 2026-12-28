import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';

/// Adds or edits an expense, income or transfer.
class TxnForm extends StatefulWidget {
  const TxnForm({
    super.key,
    required this.deps,
    this.edit,
    this.kind = TxnKind.expense,
    this.from,
  });

  final Deps deps;
  final TxnView? edit;
  final TxnKind kind;

  /// The account to start with.
  final String? from;

  @override
  State<TxnForm> createState() => _TxnFormState();
}

class _TxnFormState extends State<TxnForm> {
  late final edit = widget.edit;
  late TxnKind _kind = edit?.kind ?? widget.kind;
  late final _amount = TextEditingController(text: edit?.amount.plain);
  late final _fee = TextEditingController(
    text: edit == null || edit!.fee == Money.zero ? '' : edit!.fee.plain,
  );
  late final _title = TextEditingController(text: edit?.title);
  late final _note = TextEditingController(text: edit?.note);
  late String? _account = edit?.accountId ?? widget.from;
  late String? _to = edit?.toAccountId;
  late String? _category = edit?.categoryId;
  late DateTime _at = edit?.at ?? widget.deps.ledger.clock();
  List<AccountView>? _accounts;
  List<CategoryRow> _categories = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await widget.deps.ledger.accounts();
    final categories = await widget.deps.ledger.categories();
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _categories = categories;
      _account ??= accounts.firstOrNull?.id;
      _category ??= categories.firstOrNull?.id;
    });
  }

  @override
  void dispose() {
    for (final c in [_amount, _fee, _title, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = widget.deps.ledger.clock();
    final day = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
    );
    if (day == null) return;
    setState(
      () => _at = DateTime(day.year, day.month, day.day, _at.hour, _at.minute),
    );
  }

  String? _problem() {
    final amount = Money.tryParse(_amount.text);
    if (amount == null || amount.minor <= 0) return tr('Enter an amount');
    if (_account == null && edit?.paidBy == null) {
      return tr('Add an account first');
    }
    final others = edit?.shares.values.fold(0, (a, b) => a + b.minor) ?? 0;
    final mine = edit?.paidBy == null ? 0 : edit!.share.minor;
    if (amount.minor < others || amount.minor < mine) {
      return tr('Less than the split. Change the split first.');
    }
    if (edit != null && amount.minor < edit!.refunded.minor) {
      return tr('Less than the refund. Delete the refund first.');
    }
    if (_kind == TxnKind.transfer && (_to == null || _to == _account)) {
      return tr('Choose two different accounts');
    }
    if (_fee.text.isNotEmpty && Money.tryParse(_fee.text) == null) {
      return tr('Check the fee');
    }
    return null;
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final problem = _problem();
    if (problem != null) return refuse(messenger, problem);
    if (_saving) return;
    _saving = true;
    final draft = TxnDraft(
      kind: _kind,
      amount: Money.tryParse(_amount.text)!,
      accountId: _account ?? '',
      billId: edit?.billId,
      shares: edit?.shares ?? const {},
      paidBy: edit?.paidBy,
      myShare: edit?.paidBy == null ? null : edit!.share,
      toAccountId: _to,
      fee: Money.tryParse(_fee.text) ?? Money.zero,
      categoryId: _category,
      title: _title.text,
      note: _note.text,
      at: _at,
      // The price in another currency still holds while the amount does.
      orig: edit != null && edit!.amount == Money.tryParse(_amount.text)
          ? edit!.orig
          : null,
    );
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    if (edit == null) {
      final id = await ledger.addTxn(draft);
      cues.play(Cue.saved);
      say(
        messenger,
        trf('Saved {money}', {'money': widget.deps.money(draft.amount)}),
        undo: () => ledger.deleteTxn(id),
      );
    } else {
      await ledger.updateTxn(edit!.id, draft);
      cues.play(Cue.saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = _accounts;
    Widget accountChoices(String? value, ValueChanged<String> pick) =>
        Choices<String>(
          options: [for (final a in accounts ?? []) (a.id, a.name)],
          value: value,
          onChanged: pick,
        );
    return SubPage(
      title: edit == null
          ? tr(switch (_kind) {
              TxnKind.income => 'Add income',
              TxnKind.transfer => 'Add transfer',
              _ => 'Add expense',
            })
          : tr('Edit'),
      footer: BigButton(
        tr('Save'),
        key: const Key('save'),
        onPressed: accounts == null ? null : _save,
      ),
      children: [
        if (edit == null)
          Choices<TxnKind>(
            options: [
              (TxnKind.expense, tr('Expense')),
              (TxnKind.income, tr('Income')),
              (TxnKind.transfer, tr('Transfer')),
            ],
            value: _kind,
            onChanged: (k) => setState(() => _kind = k),
          ),
        Field(
          key: const Key('amount'),
          label: tr('Amount'),
          controller: _amount,
          number: true,
        ),
        if (edit?.paidBy == null) ...[
          SectionLabel(_kind == TxnKind.income ? tr('Into') : tr('From')),
          accountChoices(_account, (a) => setState(() => _account = a)),
        ],
        if (_kind == TxnKind.transfer) ...[
          SectionLabel(tr('To')),
          accountChoices(_to, (a) => setState(() => _to = a)),
          Field(label: tr('Fee (optional)'), controller: _fee, number: true),
        ],
        if (_kind == TxnKind.expense) ...[
          SectionLabel(tr('Category')),
          Choices<String>(
            options: [for (final c in _categories) (c.id, c.name)],
            value: _category,
            onChanged: (c) => setState(() => _category = c),
          ),
        ],
        Field(
          label: _kind == TxnKind.income
              ? tr('Source')
              : tr('Title (optional)'),
          controller: _title,
        ),
        Field(label: tr('Note (optional)'), controller: _note),
        const SizedBox(height: 12),
        Panel(
          children: [
            ItemRow(
              title: tr('Date'),
              value: dayLabel(dayOf(_at), widget.deps.ledger.clock()),
              onTap: _pickDate,
            ),
          ],
        ),
        if (_kind == TxnKind.transfer)
          Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              tr(
                'A transfer moves your own money. It is not spending; its fee is.',
              ),
            ),
          ),
      ],
    );
  }
}
