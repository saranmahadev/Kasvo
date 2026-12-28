import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/money.dart';

class RefundForm extends StatefulWidget {
  const RefundForm({super.key, required this.deps, required this.txn});

  final Deps deps;
  final TxnView txn;

  @override
  State<RefundForm> createState() => _RefundFormState();
}

class _RefundFormState extends State<RefundForm> {
  late final _left = widget.txn.amount - widget.txn.refunded;
  late final _amount = TextEditingController(text: _left.plain);
  List<AccountView> _accounts = [];
  late String? _account = widget.txn.accountId.isEmpty
      ? null
      : widget.txn.accountId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = [
      for (final a in await widget.deps.ledger.accounts())
        if (a.currency == widget.txn.currency) a,
    ];
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _account ??= accounts.firstOrNull?.id;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = Money.tryParse(_amount.text);
    final messenger = ScaffoldMessenger.of(context);
    if (amount == null ||
        amount.minor <= 0 ||
        amount.minor > _left.minor ||
        _account == null) {
      return refuse(
        messenger,
        trf('Enter up to {money}', {'money': widget.deps.money(_left)}),
      );
    }
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    await ledger.refund(widget.txn.id, amount, accountId: _account!);
    cues.play(Cue.saved);
    say(messenger, tr('Refund recorded'));
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Refund'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Text(
        trf('For {label}. It lowers that expense, not your income.', {
          'label': widget.txn.label,
        }),
      ),
      Field(label: tr('Amount'), controller: _amount, number: true),
      SectionLabel(tr('Into')),
      Choices<String>(
        options: [for (final a in _accounts) (a.id, a.name)],
        value: _account,
        onChanged: (a) => setState(() => _account = a),
      ),
    ],
  );
}
