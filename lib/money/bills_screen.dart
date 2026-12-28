import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/plan.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';
import '../l10n/tr.dart';

/// The word for marking one of these done.
String doneWord(TxnKind kind) => tr(switch (kind) {
  TxnKind.income => tr('Received'),
  TxnKind.transfer => tr('Moved'),
  _ => tr('Paid'),
});

/// Marks one done on its account, with Undo.
Future<void> quickPay(BuildContext context, Deps deps, BillView bill) {
  final messenger = ScaffoldMessenger.of(context);
  return once('pay.${bill.id}', () async {
    final open = [for (final a in await deps.ledger.accounts()) a.id];
    final home = await deps.ledger.accounts(homeOnly: true);
    // A hidden account is never paid from.
    final account =
        [
          bill.accountId,
          await deps.ledger.lastAccountId(),
        ].where(open.contains).firstOrNull ??
        home.firstOrNull?.id;
    if (account == null) return refuse(messenger, tr('Add an account first'));
    final payment = await deps.ledger.payBill(bill.id, accountId: account);
    cues.play(bill.kind == TxnKind.expense ? Cue.cleared : Cue.saved);
    say(
      messenger,
      '${bill.name} · ${doneWord(bill.kind)}',
      undo: () => deps.ledger.undoPayment(payment),
    );
  }, settle: const Duration(milliseconds: 600));
}

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<BillView>>(
    on: deps.ledger,
    load: deps.ledger.bills,
    builder: (context, bills) => SubPage(
      title: tr('Repeating'),
      footer: BigButton(
        tr('Add repeating'),
        key: const Key('add-bill'),
        onPressed: () => push(context, BillForm(deps: deps)),
      ),
      children: [
        if (bills.isEmpty)
          Text(tr('Add rent, subscriptions, salary and savings here.'))
        else
          for (final (kind, heading) in [
            (TxnKind.income, tr('Income')),
            (TxnKind.expense, tr('Bills')),
            (TxnKind.transfer, tr('Transfers')),
          ])
            if (bills.any((b) => b.kind == kind)) ...[
              SectionLabel(tr(heading)),
              Panel(
                children: [
                  for (final b in bills.where((b) => b.kind == kind))
                    ItemRow(
                      title: b.name,
                      subtitle:
                          '${tr(b.frequency.label)} · ${shortDay(b.due)}'
                          '${b.due.compareTo(deps.ledger.today) < 0 ? ' · ${tr('Overdue')}' : ''}',
                      value: deps.money(b.amount),
                      onTap: () => push(context, BillForm(deps: deps, edit: b)),
                    ),
                ],
              ),
            ],
      ],
    ),
  );
}

class BillForm extends StatefulWidget {
  const BillForm({super.key, required this.deps, this.edit});

  final Deps deps;
  final BillView? edit;

  @override
  State<BillForm> createState() => _BillFormState();
}

class _BillFormState extends State<BillForm> {
  late final edit = widget.edit;
  late final _name = TextEditingController(text: edit?.name);
  late final _amount = TextEditingController(text: edit?.amount.plain);
  late Frequency _frequency = edit?.frequency ?? Frequency.monthly;
  late DateTime _due = edit == null
      ? widget.deps.ledger.clock()
      : parseDay(edit!.due);
  late String? _account = edit?.accountId;
  late String? _category = edit?.categoryId;
  late TxnKind _kind = edit?.kind ?? TxnKind.expense;
  late String? _to = edit?.toAccountId;
  List<AccountView> _accounts = [];
  List<CategoryRow> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await widget.deps.ledger.accounts(homeOnly: true);
    final categories = await widget.deps.ledger.categories();
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _categories = categories;
      _account ??= accounts.firstOrNull?.id;
      _category ??= categories.where((c) => c.icon == 'bills').firstOrNull?.id;
      _to ??= accounts.where((a) => a.id != _account).firstOrNull?.id;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime(2000),
      lastDate: DateTime(widget.deps.ledger.clock().year + 5),
    );
    if (day != null) setState(() => _due = day);
  }

  Money? _valid(ScaffoldMessengerState messenger) {
    final amount = Money.tryParse(_amount.text);
    if (_name.text.trim().isEmpty || amount == null || amount.minor <= 0) {
      refuse(messenger, tr('Enter a name and an amount'));
      return null;
    }
    if (_kind == TxnKind.transfer && (_to == null || _to == _account)) {
      refuse(messenger, tr('Choose two different accounts'));
      return null;
    }
    return amount;
  }

  Future<void> _save() async {
    final amount = _valid(ScaffoldMessenger.of(context));
    if (amount == null) return;
    final ledger = widget.deps.ledger;
    final name = _name.text.trim();
    Navigator.of(context).pop();
    if (edit == null) {
      await ledger.addBill(
        name: name,
        amount: amount,
        frequency: _frequency,
        due: _due,
        accountId: _account,
        categoryId: _kind == TxnKind.expense ? _category : null,
        kind: _kind,
        toAccountId: _kind == TxnKind.transfer ? _to : null,
      );
    } else {
      await ledger.updateBill(
        edit!.id,
        name: name,
        amount: amount,
        frequency: _frequency,
        due: _due,
        accountId: _account,
        categoryId: _kind == TxnKind.expense ? _category : null,
        kind: _kind,
        toAccountId: _kind == TxnKind.transfer ? _to : null,
      );
    }
    cues.play(Cue.saved);
  }

  /// Pays with the amount typed, and keeps it for next time.
  Future<void> _payThis() async {
    final messenger = ScaffoldMessenger.of(context);
    final amount = _valid(messenger);
    if (amount == null || _account == null) return;
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    final payment = await ledger.payBill(
      edit!.id,
      accountId: _account!,
      amount: amount,
      remember: true,
    );
    cues.play(edit!.kind == TxnKind.expense ? Cue.cleared : Cue.saved);
    say(
      messenger,
      doneWord(edit!.kind),
      undo: () => ledger.undoPayment(payment),
    );
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr(edit == null ? tr('New repeating') : tr('Edit repeating')),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Choices<TxnKind>(
        options: [
          (TxnKind.expense, tr('Bill')),
          (TxnKind.income, tr('Income')),
          (TxnKind.transfer, tr('Transfer')),
        ],
        value: _kind,
        onChanged: (k) => setState(() => _kind = k),
      ),
      Field(key: const Key('bill-name'), label: tr('Name'), controller: _name),
      Field(
        key: const Key('bill-amount'),
        label: tr('Amount'),
        controller: _amount,
        number: true,
      ),
      SectionLabel(tr('Repeats')),
      Choices<Frequency>(
        options: [for (final f in Frequency.values) (f, tr(f.label))],
        value: _frequency,
        onChanged: (f) => setState(() => _frequency = f),
      ),
      const SizedBox(height: 12),
      Panel(
        children: [
          ItemRow(
            title: tr('Next due'),
            value: shortDay(dayOf(_due)),
            onTap: _pickDue,
          ),
        ],
      ),
      SectionLabel(tr(_kind == TxnKind.income ? tr('Into') : tr('Paid from'))),
      Choices<String>(
        options: [for (final a in _accounts) (a.id, a.name)],
        value: _account,
        onChanged: (a) => setState(() => _account = a),
      ),
      if (_kind == TxnKind.expense) ...[
        SectionLabel(tr('Category')),
        Choices<String>(
          options: [for (final c in _categories) (c.id, c.name)],
          value: _category,
          onChanged: (c) => setState(() => _category = c),
        ),
      ],
      if (_kind == TxnKind.transfer) ...[
        SectionLabel(tr('To')),
        Choices<String>(
          options: [for (final a in _accounts) (a.id, '→ ${a.name}')],
          value: _to,
          onChanged: (a) => setState(() => _to = a),
        ),
      ],
      if (edit != null) ...[
        const SizedBox(height: 16),
        BigButton(
          tr('Record this amount now'),
          quiet: true,
          onPressed: _payThis,
        ),
        const SizedBox(height: 8),
        BigButton(
          tr('Stop repeating'),
          quiet: true,
          onPressed: () async {
            Navigator.of(context).pop();
            await widget.deps.ledger.removeBill(edit!.id);
            cues.play(Cue.weighty);
          },
        ),
      ],
    ],
  );
}
