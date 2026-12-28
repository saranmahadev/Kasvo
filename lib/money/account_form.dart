import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/money.dart';

class AccountForm extends StatefulWidget {
  const AccountForm({super.key, required this.deps, this.edit});

  final Deps deps;
  final AccountView? edit;

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  late final edit = widget.edit;
  late AccountType _type = edit?.type ?? AccountType.bank;
  late final _name = TextEditingController(text: edit?.name);
  late final _opening = TextEditingController(
    text: edit == null ? '' : Money(edit!.opening.minor.abs()).plain,
  );
  late bool _spendable = edit?.spendable ?? true;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final opening = Money.tryParse(_opening.text.isEmpty ? '0' : _opening.text);
    if (name.isEmpty || opening == null) {
      return say(ScaffoldMessenger.of(context), 'Enter a name and a balance');
    }
    final spendable = _type != AccountType.card && _spendable;
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    if (edit == null) {
      await ledger.addAccount(
        name: name,
        type: _type,
        opening: opening,
        spendable: spendable,
      );
    } else {
      await ledger.updateAccount(
        edit!.id,
        name: name,
        type: _type,
        opening: opening,
        spendable: spendable,
      );
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: edit == null ? 'New account' : 'Edit account',
    footer: BigButton('Save', key: const Key('save'), onPressed: _save),
    children: [
      Choices<AccountType>(
        options: [for (final t in AccountType.values) (t, t.label)],
        value: _type,
        onChanged: (t) => setState(() {
          _type = t;
          _spendable = t != AccountType.savings && t != AccountType.card;
        }),
      ),
      Field(key: const Key('account-name'), label: 'Name', controller: _name),
      Field(
        key: const Key('account-opening'),
        label: _type == AccountType.card
            ? 'Amount you still owe'
            : 'Starting balance',
        controller: _opening,
        number: true,
      ),
      if (_type != AccountType.card)
        SwitchListTile(
          title: const Text('Count in safe to spend'),
          subtitle: const Text('Turn off for money you keep aside'),
          value: _spendable,
          onChanged: (v) => setState(() => _spendable = v),
        ),
    ],
  );
}
