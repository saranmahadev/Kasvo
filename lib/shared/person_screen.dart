import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';

/// Asks for a name and returns the new person's id.
Future<String?> askPerson(BuildContext context, Deps deps) async {
  final name = await showDialog<String>(
    context: context,
    builder: (context) => const _NameDialog(),
  );
  if (name == null || name.isEmpty) return null;
  return deps.ledger.addPerson(name);
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Add person')),
    content: Field(
      key: const Key('person-name'),
      label: tr('Name'),
      controller: _name,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Cancel')),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _name.text.trim()),
        child: Text(tr('Add')),
      ),
    ],
  );
}

class PersonScreen extends StatelessWidget {
  const PersonScreen({super.key, required this.deps, required this.id});

  final Deps deps;
  final String id;

  Future<(PersonView, List<TxnView>, List<SettlementView>)> _load() async => (
    (await deps.ledger.people()).firstWhere((p) => p.id == id),
    await deps.ledger.txnsWith(id),
    await deps.ledger.settlementsWith(id),
  );

  Future<void> _rename(BuildContext context, PersonView person) async {
    var name = person.name;
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Rename')),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          onChanged: (v) => name = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Keep')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    if (save != true || name.trim().isEmpty) return;
    await deps.ledger.renamePerson(person.id, name);
    cues.play(Cue.saved);
  }

  @override
  Widget build(
    BuildContext context,
  ) => Watch<(PersonView, List<TxnView>, List<SettlementView>)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (person, txns, settlements) = data;
      final owes = !person.balance.isNegative;
      final open = owes ? person.balance : -person.balance;
      return SubPage(
        title: person.name,
        children: [
          Figure(
            caption: person.balance.minor == 0
                ? tr('Settled up')
                : owes
                ? trf('{name} owes you', {'name': person.name})
                : trf('You owe {name}', {'name': person.name}),
            value: deps.money(open),
          ),
          if (open.minor > 0) ...[
            const SizedBox(height: 12),
            BigButton(
              owes ? tr('Record payment received') : tr('Record payment made'),
              key: const Key('settle'),
              onPressed: () =>
                  push(context, SettleForm(deps: deps, person: person)),
            ),
          ],
          if (owes && open.minor > 0) ...[
            const SizedBox(height: 8),
            BigButton(
              tr('Send a reminder'),
              key: const Key('remind'),
              quiet: true,
              onPressed: () => push(
                context,
                RemindScreen(
                  deps: deps,
                  name: person.name,
                  amount: deps.money(open),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            key: const Key('rename-person'),
            onPressed: () => _rename(context, person),
            child: Text(tr('Rename')),
          ),
          if (person.balance.minor == 0)
            TextButton(
              key: const Key('remove-person'),
              onPressed: () async {
                final navigator = Navigator.of(context);
                final yes = await confirm(
                  context,
                  title: trf('Remove {name}?', {'name': person.name}),
                  body: tr('Past records stay as they are.'),
                  action: tr('Remove'),
                );
                if (!yes) return;
                navigator.pop();
                await deps.ledger.removePerson(person.id);
                cues.play(Cue.weighty);
              },
              child: Text(tr('Remove')),
            ),
          if (settlements.isNotEmpty) ...[
            SectionLabel(tr('Payments')),
            Panel(
              children: [
                for (final s in settlements)
                  ItemRow(
                    title: s.amount.isNegative
                        ? tr('You paid')
                        : trf('{name} paid', {'name': person.name}),
                    subtitle: shortDay(s.day),
                    value: deps.money(
                      s.amount.isNegative ? -s.amount : s.amount,
                    ),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await deps.ledger.deleteSettlement(s.id);
                      cues.play(Cue.weighty);
                      say(messenger, tr('Payment removed'));
                    },
                  ),
              ],
            ),
          ],
          SectionLabel(tr('Shared expenses')),
          Panel(
            children: [for (final t in txns) TxnTile(deps, t, showDay: true)],
          ),
        ],
      );
    },
  );
}

enum _Tone { friendly, short, formal }

/// Kasvo writes the message; the person's own app sends it.
class RemindScreen extends StatefulWidget {
  const RemindScreen({
    super.key,
    required this.deps,
    required this.name,
    required this.amount,
  });

  final Deps deps;
  final String name, amount;

  @override
  State<RemindScreen> createState() => _RemindScreenState();
}

class _RemindScreenState extends State<RemindScreen> {
  _Tone _tone = _Tone.friendly;

  String get _message => switch (_tone) {
    _Tone.friendly => trf(
      'Hi {name}, a gentle reminder: {amount} is pending between us. Thanks!',
      {'name': widget.name, 'amount': widget.amount},
    ),
    _Tone.short => trf('{name}: {amount} pending.', {
      'name': widget.name,
      'amount': widget.amount,
    }),
    _Tone.formal => trf(
      'Dear {name}, {amount} remains outstanding. Please settle it at your convenience.',
      {'name': widget.name, 'amount': widget.amount},
    ),
  };

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Send a reminder'),
    footer: BigButton(
      tr('Share message'),
      onPressed: () => widget.deps.device.shareText(_message),
    ),
    children: [
      SectionLabel(tr('Tone')),
      Choices<_Tone>(
        options: [
          (_Tone.friendly, tr('Friendly')),
          (_Tone.short, tr('Short')),
          (_Tone.formal, tr('Formal')),
        ],
        value: _tone,
        onChanged: (v) => setState(() => _tone = v),
      ),
      const SizedBox(height: 12),
      Panel(padding: const EdgeInsets.all(16), children: [Text(_message)]),
    ],
  );
}

/// Full or part payment.
class SettleForm extends StatefulWidget {
  const SettleForm({super.key, required this.deps, required this.person});

  final Deps deps;
  final PersonView person;

  @override
  State<SettleForm> createState() => _SettleFormState();
}

class _SettleFormState extends State<SettleForm> {
  late final _amount = TextEditingController(
    text: Money(widget.person.balance.minor.abs()).plain,
  );
  List<AccountView> _accounts = [];
  String? _account;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await widget.deps.ledger.accounts(homeOnly: true);
    final last = await widget.deps.ledger.lastAccountId();
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _account = last ?? accounts.firstOrNull?.id;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = Money.tryParse(_amount.text);
    final open = widget.person.balance.minor.abs();
    final messenger = ScaffoldMessenger.of(context);
    if (amount == null || amount.minor <= 0 || amount.minor > open) {
      return refuse(
        messenger,
        trf('Enter up to {Money}', {'Money': widget.deps.money(Money(open))}),
      );
    }
    final signed = widget.person.balance.isNegative ? -amount : amount;
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    final id = await ledger.settle(
      widget.person.id,
      signed,
      accountId: _account,
    );
    cues.play(amount.minor == open ? Cue.cleared : Cue.saved);
    say(messenger, tr('Recorded'), undo: () => ledger.deleteSettlement(id));
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: trf('Settle with {name}', {'name': widget.person.name}),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(label: tr('Amount'), controller: _amount, number: true),
      SectionLabel(widget.person.balance.isNegative ? tr('From') : tr('Into')),
      Choices<String>(
        options: [for (final a in _accounts) (a.id, a.name)],
        value: _account,
        onChanged: (a) => setState(() => _account = a),
      ),
    ],
  );
}
