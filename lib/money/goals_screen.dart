import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/wealth.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'goal_form.dart';

Widget goalBar(BuildContext context, GoalView g) => LinearProgressIndicator(
  value: g.percent / 100,
  color: context.tokens.link,
  backgroundColor: context.tokens.hairline,
  minHeight: 8,
  borderRadius: BorderRadius.circular(4),
  semanticsLabel: g.name,
  semanticsValue: '${g.percent}%',
);

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  bool _reorder = false;

  Deps get deps => widget.deps;

  Future<(List<GoalView>, List<(String, Money)>)> _load() async {
    final goals = await deps.ledger.goals();
    final used = <String, String>{
      for (final g in goals)
        if (g.account case final a? when !g.closed) a.id: a.name,
    };
    return (
      goals,
      [
        for (final MapEntry(:key, :value) in used.entries)
          (value, await deps.ledger.freeIn(key)),
      ],
    );
  }

  Future<void> _move(List<GoalView> open, int from, int to) async {
    final ids = [for (final g in open) g.id];
    ids.insert(to, ids.removeAt(from));
    cues.play(Cue.tick);
    await deps.ledger.orderGoals(ids);
  }

  @override
  Widget build(BuildContext context) =>
      Watch<(List<GoalView>, List<(String, Money)>)>(
        on: deps.ledger,
        load: _load,
        builder: (context, data) {
          final (goals, free) = data;
          final open = [
            for (final g in goals)
              if (!g.closed) g,
          ];
          final done = [
            for (final g in goals)
              if (g.closed) g,
          ];
          final held = open.fold(Money.zero, (s, g) => s + g.holding);
          return SubPage(
            title: tr('Goals'),
            footer: BigButton(
              tr('New goal'),
              key: const Key('add-goal'),
              onPressed: () => push(context, GoalForm(deps: deps)),
            ),
            children: [
              if (goals.isEmpty)
                Text(tr('A goal keeps money aside for something you want.')),
              if (open.isNotEmpty) ...[
                Figure(
                  caption: tr('Held for goals'),
                  value: deps.money(held),
                  note: [
                    for (final (name, amount) in free)
                      trf('{money} in {account} is still free', {
                        'money': deps.money(amount),
                        'account': name,
                      }),
                  ].join('\n'),
                  hero: true,
                ),
                Row(
                  children: [
                    Expanded(child: SectionLabel(tr('In priority order'))),
                    if (open.length > 1)
                      TextButton(
                        key: const Key('reorder'),
                        onPressed: () => setState(() => _reorder = !_reorder),
                        child: Text(_reorder ? tr('Finished') : tr('Reorder')),
                      ),
                  ],
                ),
              ],
              for (final (i, g) in open.indexed) ...[
                _card(context, g, i, open),
                const SizedBox(height: 8),
              ],
              if (done.isNotEmpty) ...[
                SectionLabel(tr('Done')),
                Panel(
                  children: [
                    for (final g in done)
                      ItemRow(
                        title: g.name,
                        subtitle: trf('Bought on {date}', {
                          'date': shortDay(g.closedDay!),
                        }),
                        value: deps.money(g.bought),
                        onTap: () => push(
                          context,
                          GoalDetailScreen(deps: deps, id: g.id),
                        ),
                      ),
                  ],
                ),
              ],
              if (open.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  tr(
                    'Goal money stays in your account. It is only held back from what you can spend.',
                  ),
                  style: TextStyle(color: context.tokens.inkMuted),
                ),
              ],
            ],
          );
        },
      );

  Widget _card(BuildContext context, GoalView g, int i, List<GoalView> open) =>
      Panel(
        children: [
          ItemRow(
            title: g.name,
            subtitle: [
              trf('Priority {n}', {'n': i + 1}),
              g.account?.name ?? tr('Choose an account'),
            ].join(' · '),
            value: deps.money(g.holding),
            onTap: () => push(context, GoalDetailScreen(deps: deps, id: g.id)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (g.target.minor > 0) ...[
                  goalBar(context, g),
                  const SizedBox(height: 4),
                  Text(
                    trf('of {target}', {'target': deps.money(g.target)}),
                    style: TextStyle(color: context.tokens.inkMuted),
                  ),
                ],
                if (g.short.minor > 0)
                  Text(
                    trf('{money} short', {'money': deps.money(g.short)}),
                    style: TextStyle(color: context.tokens.warn),
                  ),
                if (_reorder)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        key: Key('up-${g.name}'),
                        tooltip: tr('Move up'),
                        onPressed: i == 0 ? null : () => _move(open, i, i - 1),
                        icon: const Icon(Icons.arrow_upward),
                      ),
                      IconButton(
                        key: Key('down-${g.name}'),
                        tooltip: tr('Move down'),
                        onPressed: i == open.length - 1
                            ? null
                            : () => _move(open, i, i + 1),
                        icon: const Icon(Icons.arrow_downward),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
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

  Deps get deps => widget.deps;

  Future<void> _move(GoalView g, {required bool use}) async {
    final messenger = ScaffoldMessenger.of(context);
    final typed = Money.tryParse(_amount.text);
    if (typed == null || typed.minor <= 0 || (use && typed > g.saved)) {
      return refuse(messenger, tr('Check the amount'));
    }
    if (!use) {
      if (g.account case final a?) {
        final free = await deps.ledger.freeIn(a.id);
        if (typed > free) {
          return refuse(
            messenger,
            trf('Only {money} is free in {account}', {
              'money': deps.money(free),
              'account': a.name,
            }),
          );
        }
      }
    }
    _amount.clear();
    await deps.ledger.addToGoal(g.id, use ? -typed : typed);
    if (!use && g.target.minor > 0 && g.saved + typed >= g.target) {
      await cues.rewardOnce(deps.ledger, 'goal.${g.id}', otherwise: Cue.saved);
    } else {
      cues.play(Cue.saved);
    }
  }

  Future<(GoalView?, List<AccountView>)> _load() async => (
    (await deps.ledger.goals()).where((g) => g.id == widget.id).firstOrNull,
    (await deps.ledger.accounts()).where(canHoldGoals).toList(),
  );

  @override
  Widget build(BuildContext context) => Watch<(GoalView?, List<AccountView>)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (g, accounts) = data;
      if (g == null) return const SubPage(title: '', children: []);
      return SubPage(
        title: g.name,
        actions: [
          if (!g.closed)
            IconButton(
              tooltip: tr('Edit'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => push(context, GoalForm(deps: deps, edit: g)),
            ),
        ],
        children: g.closed ? _closed(g) : _open(context, g, accounts),
      );
    },
  );

  List<Widget> _closed(GoalView g) => [
    Figure(
      caption: trf('Bought on {date}', {'date': shortDay(g.closedDay!)}),
      value: deps.money(g.bought),
      note: tr('Delete that expense to open the goal again.'),
      hero: true,
    ),
  ];

  List<Widget> _open(
    BuildContext context,
    GoalView g,
    List<AccountView> accounts,
  ) => [
    Figure(
      caption: tr('Holding now'),
      value: deps.money(g.holding),
      note: g.target.minor == 0
          ? g.account?.name
          : trf('{percent}% of {target}', {
              'percent': g.percent,
              'target': deps.money(g.target),
            }),
      hero: true,
    ),
    const SizedBox(height: 12),
    if (g.target.minor > 0) ...[
      goalBar(context, g),
      const SizedBox(height: 12),
    ],
    if (g.needsAccount) ...[
      Text(tr('Choose where this money sits')),
      const SizedBox(height: 8),
      Choices<String>(
        options: [for (final a in accounts) (a.id, a.name)],
        value: null,
        onChanged: (a) => deps.ledger.moveGoal(g.id, a),
      ),
      const SizedBox(height: 12),
    ],
    if (g.short.minor > 0) ...[
      Panel(
        color: context.tokens.tint,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            trf('You meant to hold {money}', {'money': deps.money(g.saved)}),
          ),
          Text(
            trf('{money} short', {'money': deps.money(g.short)}),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (g.account case final a?)
            Text(
              trf(
                '{account} went down, so this goal holds less. It refills when money returns.',
                {'account': a.name},
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
    ],
    if (g.paydays > 0 && g.target.minor > 0)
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
    if (g.account != null) ...[
      const SizedBox(height: 8),
      BigButton(
        tr('I bought it — close goal'),
        key: const Key('bought'),
        quiet: true,
        onPressed: () => push(context, BuyGoalForm(deps: deps, goal: g)),
      ),
    ],
    if (g.entries.isNotEmpty) ...[
      SectionLabel(tr('History')),
      Panel(
        children: [
          for (final (day, amount) in g.entries.take(12))
            ItemRow(title: shortDay(day), value: deps.money(amount)),
        ],
      ),
    ],
  ];
}
