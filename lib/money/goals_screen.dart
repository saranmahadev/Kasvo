import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/wealth.dart';
import '../data/plan.dart';
import '../home/safe_screen.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';

Widget _bar(BuildContext context, GoalView g) => LinearProgressIndicator(
  value: g.percent / 100,
  color: context.tokens.link,
  backgroundColor: context.tokens.hairline,
  minHeight: 8,
  borderRadius: BorderRadius.circular(4),
  semanticsLabel: g.name,
  semanticsValue: '${g.percent}%',
);

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<GoalView>>(
    on: deps.ledger,
    load: deps.ledger.goals,
    builder: (context, goals) => SubPage(
      title: tr('Goals'),
      footer: BigButton(
        tr('New goal'),
        key: const Key('add-goal'),
        onPressed: () => push(context, GoalForm(deps: deps)),
      ),
      children: [
        if (goals.isEmpty)
          Text(tr('A goal keeps money aside for something you want.')),
        Watch<List<SetAsideRow>>(
          on: deps.ledger,
          load: deps.ledger.setAsides,
          builder: (context, asides) => asides.isEmpty
              ? const SizedBox()
              : Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    children: [
                      for (final a in asides)
                        ItemRow(
                          title: a.name,
                          subtitle: tr('Kept out of your daily number'),
                          value: deps.money(Money(a.amount)),
                          onTap: () => push(context, PaydayScreen(deps: deps)),
                        ),
                    ],
                  ),
                ),
        ),
        for (final g in goals) ...[
          Panel(
            children: [
              ItemRow(
                title: g.name,
                subtitle: trf('{saved} of {target}', {
                  'saved': deps.money(g.saved),
                  'target': deps.money(g.target),
                }),
                value: '${g.percent}%',
                onTap: () =>
                    push(context, GoalDetailScreen(deps: deps, id: g.id)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _bar(context, g),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    ),
  );
}

class GoalDetailScreen extends StatefulWidget {
  const GoalDetailScreen({super.key, required this.deps, required this.id});

  final Deps deps;
  final String id;

  @override
  State<GoalDetailScreen> createState() => _GoalDetailScreenState();
}

class _GoalDetailScreenState extends State<GoalDetailScreen> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _move(GoalView g, {required bool use}) async {
    final typed = Money.tryParse(_amount.text);
    if (typed == null ||
        typed.minor <= 0 ||
        (use && typed.minor > g.saved.minor)) {
      return refuse(ScaffoldMessenger.of(context), tr('Check the amount'));
    }
    _amount.clear();
    await widget.deps.ledger.addToGoal(g.id, use ? -typed : typed);
    if (!use && (g.saved + typed).compareTo(g.target) >= 0) {
      await cues.rewardOnce(
        widget.deps.ledger,
        'goal.${g.id}',
        otherwise: Cue.saved,
      );
    } else {
      cues.play(Cue.saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return Watch<GoalView?>(
      on: deps.ledger,
      load: () async => (await deps.ledger.goals())
          .where((g) => g.id == widget.id)
          .firstOrNull,
      builder: (context, g) {
        if (g == null) return const SubPage(title: '', children: []);
        return SubPage(
          title: g.name,
          actions: [
            IconButton(
              tooltip: tr('Edit'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => push(context, GoalForm(deps: deps, edit: g)),
            ),
          ],
          children: [
            Figure(
              caption: tr('Saved'),
              value: deps.money(g.saved),
              note: trf('of {target}', {'target': deps.money(g.target)}),
              hero: true,
            ),
            const SizedBox(height: 12),
            _bar(context, g),
            const SizedBox(height: 12),
            if (g.paydays > 0)
              Panel(
                children: [
                  ItemRow(
                    title: trf('Reaches by {date}', {'date': shortDay(g.by!)}),
                    value: deps.money(g.reaches),
                  ),
                  ItemRow(
                    title: tr('To finish on time, each payday'),
                    value: deps.money(g.needed),
                  ),
                ],
              ),
            Field(
              key: const Key('goal-money'),
              label: tr('Amount'),
              controller: _amount,
              number: true,
            ),
            const SizedBox(height: 8),
            BigButton(tr('Add money'), onPressed: () => _move(g, use: false)),
            const SizedBox(height: 8),
            BigButton(
              tr('Use this money'),
              quiet: true,
              onPressed: () => _move(g, use: true),
            ),
            if (g.entries.isNotEmpty) ...[
              SectionLabel(tr('History')),
              Panel(
                children: [
                  for (final (day, amount) in g.entries.take(12))
                    ItemRow(title: shortDay(day), value: deps.money(amount)),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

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
  late final _target = TextEditingController(text: edit?.target.plain);
  late final _each = TextEditingController(
    text: edit == null || edit!.perPayday.minor == 0
        ? ''
        : edit!.perPayday.plain,
  );
  late DateTime? _by = edit?.by == null ? null : parseDay(edit!.by!);
  late String? _account = edit?.accountId;
  List<AccountView> _accounts = [];

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.accounts(homeOnly: true).then((a) {
      if (!mounted) return;
      setState(() {
        _accounts = [
          for (final x in a)
            if (x.type != AccountType.card) x,
        ];
        _account ??= _accounts.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _each.dispose();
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
    final name = _name.text.trim();
    final target = Money.tryParse(_target.text);
    final each = Money.tryParse(_each.text.isEmpty ? '0' : _each.text);
    if (name.isEmpty || target == null || target.minor <= 0 || each == null) {
      return refuse(
        ScaffoldMessenger.of(context),
        tr('Enter a name and an amount'),
      );
    }
    Navigator.of(context).pop();
    await widget.deps.ledger.addGoal(
      id: edit?.id,
      name: name,
      target: target,
      by: _by,
      perPayday: each,
      accountId: _account,
    );
    cues.play(Cue.saved);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr(edit == null ? tr('New goal') : tr('Edit goal')),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(key: const Key('goal-name'), label: tr('Name'), controller: _name),
      Field(
        key: const Key('goal-target'),
        label: tr('Target'),
        controller: _target,
        number: true,
      ),
      Field(
        label: tr('Each payday (optional)'),
        controller: _each,
        number: true,
      ),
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
      SectionLabel(tr('Held in')),
      Choices<String>(
        options: [for (final a in _accounts) (a.id, a.name)],
        value: _account,
        onChanged: (a) => setState(() => _account = a),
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
