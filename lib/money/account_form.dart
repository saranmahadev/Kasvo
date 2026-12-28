import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import '../data/cards.dart';
import '../data/currencies.dart';
import '../l10n/tr.dart';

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
  late String _currency = edit?.currency ?? '';
  List<RateView> _rates = [];
  final _limit = TextEditingController();
  final _statement = TextEditingController();
  final _dueDay = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.rates().then((r) {
      if (mounted) setState(() => _rates = r);
    });
    if (edit?.type == AccountType.card) _loadTerms();
  }

  Future<void> _loadTerms() async {
    final c = await widget.deps.ledger.cardStatus(edit!.id);
    if (!mounted) return;
    _limit.text = c.limit?.plain ?? '';
    _statement.text = c.statementDay?.day.toString() ?? '';
    _dueDay.text = c.dueDay?.day.toString() ?? '';
  }

  static int? _day(String text) {
    final n = int.tryParse(text.trim());
    return n == null || n < 1 || n > 31 ? null : n;
  }

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    _limit.dispose();
    _statement.dispose();
    _dueDay.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final opening = Money.tryParse(_opening.text.isEmpty ? '0' : _opening.text);
    if (name.isEmpty || opening == null) {
      return refuse(
        ScaffoldMessenger.of(context),
        tr('Enter a name and a balance'),
      );
    }
    final spendable = _type != AccountType.card && _spendable;
    final ledger = widget.deps.ledger;
    final type = _type;
    final limit = Money.tryParse(_limit.text);
    final statement = _day(_statement.text), due = _day(_dueDay.text);
    Navigator.of(context).pop();
    cues.play(Cue.saved);
    var id = edit?.id;
    if (id == null) {
      id = await ledger.addAccount(
        currency: _currency.isEmpty || type == AccountType.card
            ? null
            : _currency,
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
    if (type == AccountType.card) {
      await ledger.setCardTerms(
        id,
        limit: limit,
        statementDay: statement,
        dueDay: due,
      );
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: edit == null ? tr('New account') : tr('Edit account'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Choices<AccountType>(
        options: [
          for (final t in AccountType.values)
            if (t != AccountType.loan) (t, tr(t.label)),
        ],
        value: _type,
        onChanged: (t) => setState(() {
          _type = t;
          _spendable = t != AccountType.savings && t != AccountType.card;
        }),
      ),
      Field(
        key: const Key('account-name'),
        label: tr('Name'),
        controller: _name,
      ),
      // Fixed once made, so no past amount changes its meaning.
      if (edit == null && _rates.isNotEmpty && _type != AccountType.card) ...[
        SectionLabel(tr('Currency')),
        Choices<String>(
          options: [
            ('', widget.deps.currency),
            for (final r in _rates) (r.code, r.code),
          ],
          value: _currency,
          onChanged: (c) => setState(() => _currency = c),
        ),
      ],
      Field(
        key: const Key('account-opening'),
        label: _type == AccountType.card
            ? tr('Amount you still owe')
            : tr('Starting balance'),
        controller: _opening,
        number: true,
      ),
      if (_type == AccountType.card) ...[
        Field(
          label: tr('Credit limit (optional)'),
          controller: _limit,
          number: true,
        ),
        Field(
          label: tr('Statement day of month'),
          controller: _statement,
          number: true,
        ),
        Field(label: tr('Due day of month'), controller: _dueDay, number: true),
      ],
      if (_type != AccountType.card)
        CueSwitch(
          title: Text(tr('Count in safe to spend')),
          subtitle: Text(tr('Turn off for money you keep aside')),
          value: _spendable,
          onChanged: (v) => setState(() => _spendable = v),
        ),
    ],
  );
}
