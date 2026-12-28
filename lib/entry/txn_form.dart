import 'package:material_ui/material_ui.dart';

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
    if (amount == null || amount.minor <= 0) return 'Enter an amount';
    if (_account == null && edit?.paidBy == null) {
      return 'Add an account first';
    }
    final others = edit?.shares.values.fold(0, (a, b) => a + b.minor) ?? 0;
    final mine = edit?.paidBy == null ? 0 : edit!.share.minor;
    if (amount.minor < others || amount.minor < mine) {
      return 'Less than the split. Change the split first.';
    }
    if (_kind == TxnKind.transfer && (_to == null || _to == _account)) {
      return 'Choose two different accounts';
    }
    if (_fee.text.isNotEmpty && Money.tryParse(_fee.text) == null) {
      return 'Check the fee';
    }
    return null;
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final problem = _problem();
    if (problem != null) return say(messenger, problem);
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
    );
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    if (edit == null) {
      final id = await ledger.addTxn(draft);
      say(
        messenger,
        'Saved ${widget.deps.money(draft.amount)}',
        undo: () => ledger.deleteTxn(id),
      );
    } else {
      await ledger.updateTxn(edit!.id, draft);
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
      title: edit == null ? 'Add ${_kind.label.toLowerCase()}' : 'Edit',
      footer: BigButton(
        'Save',
        key: const Key('save'),
        onPressed: accounts == null ? null : _save,
      ),
      children: [
        if (edit == null)
          Choices<TxnKind>(
            options: const [
              (TxnKind.expense, 'Expense'),
              (TxnKind.income, 'Income'),
              (TxnKind.transfer, 'Transfer'),
            ],
            value: _kind,
            onChanged: (k) => setState(() => _kind = k),
          ),
        Field(
          key: const Key('amount'),
          label: 'Amount',
          controller: _amount,
          number: true,
        ),
        if (edit?.paidBy == null) ...[
          SectionLabel(_kind == TxnKind.income ? 'Into' : 'From'),
          accountChoices(_account, (a) => setState(() => _account = a)),
        ],
        if (_kind == TxnKind.transfer) ...[
          const SectionLabel('To'),
          accountChoices(_to, (a) => setState(() => _to = a)),
          Field(label: 'Fee (optional)', controller: _fee, number: true),
        ],
        if (_kind == TxnKind.expense) ...[
          const SectionLabel('Category'),
          Choices<String>(
            options: [for (final c in _categories) (c.id, c.name)],
            value: _category,
            onChanged: (c) => setState(() => _category = c),
          ),
        ],
        Field(
          label: _kind == TxnKind.income ? 'Source' : 'Title (optional)',
          controller: _title,
        ),
        Field(label: 'Note (optional)', controller: _note),
        const SizedBox(height: 12),
        Panel(
          children: [
            ItemRow(
              title: 'Date',
              value: dayLabel(dayOf(_at), widget.deps.ledger.clock()),
              onTap: _pickDate,
            ),
          ],
        ),
        if (_kind == TxnKind.transfer)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'A transfer moves your own money. It is not spending; its fee is.',
            ),
          ),
      ],
    );
  }
}
