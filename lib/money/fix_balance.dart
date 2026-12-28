import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/insights.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/money.dart';

/// Compare with the bank or wallet and record the difference.
class FixBalance extends StatefulWidget {
  const FixBalance({super.key, required this.deps, required this.account});

  final Deps deps;
  final AccountView account;

  @override
  State<FixBalance> createState() => _FixBalanceState();
}

class _FixBalanceState extends State<FixBalance> {
  late final _actual = TextEditingController(
    text: Money(widget.account.balance.minor.abs()).plain,
  );

  bool get _card => widget.account.type == AccountType.card;

  @override
  void dispose() {
    _actual.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final typed = Money.tryParse(_actual.text);
    if (typed == null) {
      return say(ScaffoldMessenger.of(context), 'Enter the amount');
    }
    Navigator.of(context).pop();
    await widget.deps.ledger.checkBalance(
      widget.account.id,
      _card ? -typed : typed,
    );
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Check balance',
    footer: BigButton('Save', key: const Key('save'), onPressed: _save),
    children: [
      Text(
        'Kasvo has ${widget.deps.money(widget.account.balance, widget.account.currency)} in '
        '${widget.account.name}. A difference is saved as a balance fix, not '
        'as spending.',
      ),
      Field(
        label: _card ? 'What you owe now' : 'What it really holds',
        controller: _actual,
        number: true,
      ),
    ],
  );
}
