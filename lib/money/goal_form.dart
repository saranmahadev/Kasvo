import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/wealth.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';

class GoalForm extends StatefulWidget {
  const GoalForm({super.key, required this.deps, this.edit});

  final Deps deps;
  final GoalView? edit;

  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  late final edit = widget.edit;
  late final _name = TextEditingController(text: edit?.name);
  late final _target = TextEditingController(
    text: edit == null || edit!.target.minor == 0 ? '' : edit!.target.plain,
  );
  late final _each = TextEditingController(
    text: edit == null || edit!.perPayday.minor == 0
        ? ''
        : edit!.perPayday.plain,
  );
  final _hold = TextEditingController();
  late DateTime? _by = edit?.by == null ? null : parseDay(edit!.by!);
  late String? _account = edit?.account?.id;
  int? _place;
  int _others = 0;
  List<(AccountView, Money)> _accounts = [];

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final ledger = widget.deps.ledger;
    final accounts = [
      for (final a in await ledger.accounts())
        if (canHoldGoals(a)) (a, await ledger.freeIn(a.id)),
    ];
    final others = (await ledger.goals()).where((g) => !g.closed).length;
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _others = others;
      _account ??= accounts.firstOrNull?.$1.id;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _each.dispose();
    _hold.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = widget.deps.ledger.clock();
    final day = await showDatePicker(
      context: context,
      initialDate: _by ?? DateTime(now.year, now.month + 3, now.day),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 30),
    );
    if (day != null) setState(() => _by = day);
  }

  Future<void> _save() async {
    final ledger = widget.deps.ledger;
    final messenger = ScaffoldMessenger.of(context);
    final name = _name.text.trim();
    final target = Money.tryParse(_target.text.isEmpty ? '0' : _target.text);
    final each = Money.tryParse(_each.text.isEmpty ? '0' : _each.text);
    final hold = Money.tryParse(_hold.text.isEmpty ? '0' : _hold.text);
    if (name.isEmpty ||
        target == null ||
        target.isNegative ||
        each == null ||
        hold == null ||
        hold.isNegative) {
      return refuse(messenger, tr('Enter a name and check the amounts'));
    }
    if (_account == null) {
      return refuse(messenger, tr('Add a bank or cash account first'));
    }
    final (account, free) = _accounts.firstWhere((a) => a.$1.id == _account);
    if (hold > free) {
      return refuse(
        messenger,
        trf('Only {money} is free in {account}', {
          'money': widget.deps.money(free),
          'account': account.name,
        }),
      );
    }
    final navigator = Navigator.of(context);
    final id = await ledger.addGoal(
      id: edit?.id,
      name: name,
      target: target,
      by: _by,
      perPayday: each,
      accountId: _account,
      place: _place,
    );
    if (hold.minor > 0) await ledger.addToGoal(id, hold);
    navigator.pop();
    cues.play(Cue.saved);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: edit == null ? tr('New goal') : tr('Edit goal'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(
        key: const Key('goal-name'),
        label: tr('What for?'),
        controller: _name,
      ),
      Field(
        key: const Key('goal-target'),
        label: tr('Target (leave empty to just keep money)'),
        controller: _target,
        number: true,
      ),
      SectionLabel(tr('Held in')),
      Choices<String>(
        options: [
          for (final (a, free) in _accounts)
            (
              a.id,
              [
                a.name,
                trf('{money} free', {'money': widget.deps.money(free)}),
              ].join(' · '),
            ),
        ],
        value: _account,
        onChanged: (a) => setState(() => _account = a),
      ),
      if (edit == null)
        Field(
          key: const Key('goal-hold'),
          label: tr('Hold now (optional)'),
          controller: _hold,
          number: true,
        ),
      Field(
        label: tr('Each payday (optional)'),
        controller: _each,
        number: true,
      ),
      if (edit == null && _others > 0) ...[
        SectionLabel(tr('Priority')),
        Choices<int>(
          options: [
            (0, tr('1st')),
            if (_others > 1) (1, tr('2nd')),
            (_others, tr('Last')),
          ],
          value: _place ?? _others,
          onChanged: (p) => setState(() => _place = p),
        ),
      ],
      const SizedBox(height: 12),
      Panel(
        children: [
          ItemRow(
            title: tr('By (optional)'),
            value: _by == null
                ? tr('No date')
                : '${shortDay(dayOf(_by!))} ${_by!.year}',
            onTap: _pick,
          ),
        ],
      ),
      if (edit != null) ...[
        const SizedBox(height: 16),
        BigButton(
          tr('Remove goal'),
          quiet: true,
          onPressed: () async {
            Navigator.of(context)
              ..pop()
              ..pop();
            await widget.deps.ledger.removeGoal(edit!.id);
            cues.play(Cue.weighty);
          },
        ),
      ],
    ],
  );
}

/// "I bought it": the expense, then the goal is done.
class BuyGoalForm extends StatefulWidget {
  const BuyGoalForm({super.key, required this.deps, required this.goal});

  final Deps deps;
  final GoalView goal;

  @override
  State<BuyGoalForm> createState() => _BuyGoalFormState();
}

class _BuyGoalFormState extends State<BuyGoalForm> {
  late final GoalView goal = widget.goal;
  late final _amount = TextEditingController(
    text: (goal.target.minor > 0 ? goal.target : goal.holding).plain,
  );
  List<CategoryRow> _categories = [];
  String? _category;

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.categories().then((all) {
      if (mounted) setState(() => _categories = all);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = Money.tryParse(_amount.text);
    if (amount == null || amount.minor <= 0) {
      return refuse(ScaffoldMessenger.of(context), tr('Check the amount'));
    }
    final navigator = Navigator.of(context);
    await widget.deps.ledger.buyGoal(
      goal.id,
      amount: amount,
      categoryId: _category,
    );
    navigator.pop();
    cues.play(Cue.reward);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: goal.name,
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Text(
        trf('This records an expense from {account} and closes the goal.', {
          'account': goal.account!.name,
        }),
      ),
      Field(
        key: const Key('bought-amount'),
        label: tr('What did it cost?'),
        controller: _amount,
        number: true,
      ),
      SectionLabel(tr('Category')),
      Choices<String>(
        options: [for (final c in _categories) (c.id, c.name)],
        value: _category,
        onChanged: (c) => setState(() => _category = c),
      ),
    ],
  );
}
