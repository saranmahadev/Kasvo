import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/plan.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';

/// Marks a bill paid from its account, with Undo.
Future<void> quickPay(BuildContext context, Deps deps, BillView bill) async {
  final messenger = ScaffoldMessenger.of(context);
  final account =
      bill.accountId ??
      await deps.ledger.lastAccountId() ??
      (await deps.ledger.accounts()).firstOrNull?.id;
  if (account == null) return say(messenger, 'Add an account first');
  final payment = await deps.ledger.payBill(bill.id, accountId: account);
  say(
    messenger,
    '${bill.name} paid',
    undo: () => deps.ledger.undoPayment(payment),
  );
}

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<BillView>>(
    on: deps.ledger,
    load: deps.ledger.bills,
    builder: (context, bills) => SubPage(
      title: 'Recurring bills',
      footer: BigButton(
        'Add bill',
        key: const Key('add-bill'),
        onPressed: () => push(context, BillForm(deps: deps)),
      ),
      children: [
        if (bills.isEmpty)
          const Text('Add rent, subscriptions and loan payments here.')
        else
          Panel(
            children: [
              for (final b in bills)
                ItemRow(
                  title: b.name,
                  subtitle:
                      '${b.frequency.label}, due ${shortDay(b.due)}'
                      '${b.due.compareTo(deps.ledger.today) < 0 ? ' (overdue)' : ''}',
                  value: deps.money(b.amount),
                  onTap: () => push(context, BillForm(deps: deps, edit: b)),
                ),
            ],
          ),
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
  List<AccountView> _accounts = [];
  List<CategoryRow> _categories = [];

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
      _category ??= categories.where((c) => c.icon == 'bills').firstOrNull?.id;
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
      say(messenger, 'Enter a name and an amount');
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
        categoryId: _category,
      );
    } else {
      await ledger.updateBill(
        edit!.id,
        name: name,
        amount: amount,
        frequency: _frequency,
        due: _due,
        accountId: _account,
        categoryId: _category,
      );
    }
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
    say(messenger, 'Paid', undo: () => ledger.undoPayment(payment));
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: edit == null ? 'New bill' : 'Edit bill',
    footer: BigButton('Save', key: const Key('save'), onPressed: _save),
    children: [
      Field(key: const Key('bill-name'), label: 'Name', controller: _name),
      Field(
        key: const Key('bill-amount'),
        label: 'Amount',
        controller: _amount,
        number: true,
      ),
      const SectionLabel('Repeats'),
      Choices<Frequency>(
        options: [for (final f in Frequency.values) (f, f.label)],
        value: _frequency,
        onChanged: (f) => setState(() => _frequency = f),
      ),
      const SizedBox(height: 12),
      Panel(
        children: [
          ItemRow(
            title: 'Next due',
            value: shortDay(dayOf(_due)),
            onTap: _pickDue,
          ),
        ],
      ),
      const SectionLabel('Paid from'),
      Choices<String>(
        options: [for (final a in _accounts) (a.id, a.name)],
        value: _account,
        onChanged: (a) => setState(() => _account = a),
      ),
      const SectionLabel('Category'),
      Choices<String>(
        options: [for (final c in _categories) (c.id, c.name)],
        value: _category,
        onChanged: (c) => setState(() => _category = c),
      ),
      if (edit != null) ...[
        const SizedBox(height: 16),
        BigButton('Pay this amount now', quiet: true, onPressed: _payThis),
        const SizedBox(height: 8),
        BigButton(
          'Stop this bill',
          quiet: true,
          onPressed: () async {
            Navigator.of(context).pop();
            await widget.deps.ledger.removeBill(edit!.id);
          },
        ),
      ],
    ],
  );
}
