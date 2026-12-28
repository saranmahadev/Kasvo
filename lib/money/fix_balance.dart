import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/insights.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../feedback/cue_widgets.dart';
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

  /// Overdrawn for money, or paid ahead for a card.
  late bool _flipped = _card
      ? widget.account.balance.minor > 0
      : widget.account.balance.isNegative;

  bool get _card => widget.account.type == AccountType.card;

  @override
  void dispose() {
    _actual.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final typed = Money.tryParse(_actual.text);
    if (typed == null) {
      return refuse(ScaffoldMessenger.of(context), tr('Enter the amount'));
    }
    Navigator.of(context).pop();
    cues.play(Cue.saved);
    await widget.deps.ledger.checkBalance(
      widget.account.id,
      _card != _flipped ? -typed : typed,
    );
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Check balance'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Text(
        trf(
          'Kasvo has {money} in {name}. A difference is saved as a balance fix, not as spending.',
          {
            'money': widget.deps.money(
              widget.account.balance,
              widget.account.currency,
            ),
            'name': widget.account.name,
          },
        ),
      ),
      Field(
        label: _card ? tr('What you owe now') : tr('What it really holds'),
        controller: _actual,
        number: true,
      ),
      CueSwitch(
        title: Text(_card ? tr('They owe me') : tr('Below zero (overdrawn)')),
        value: _flipped,
        onChanged: (v) => setState(() => _flipped = v),
      ),
    ],
  );
}
