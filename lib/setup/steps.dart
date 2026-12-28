import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/plan.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';

class Intro extends StatefulWidget {
  const Intro({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  static const _pages = [
    (
      Icons.group_outlined,
      'Count your share, not the whole bill',
      'Splits, refunds and repayments stay out of your spending.',
    ),
    (
      Icons.today_outlined,
      'One number for today',
      'Bills and savings are held back first. The rest is split until payday.',
    ),
    (
      Icons.lock_outline,
      'Your money stays on your phone',
      'No account, ads or tracking, and Kasvo never asks for network access.',
    ),
  ];
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, title, body) = _pages[_page];
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onDone,
                  child: const Text('Skip intro'),
                ),
              ),
              const Spacer(),
              Icon(icon, size: 88, color: t.link),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(body, textAlign: TextAlign.center),
              const Spacer(),
              Text('${_page + 1} of 3', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              BigButton(
                last ? 'Set up Kasvo' : 'Next',
                onPressed: last ? widget.onDone : () => setState(() => _page++),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SetupStart extends StatelessWidget {
  const SetupStart({
    super.key,
    required this.onSetUp,
    required this.onSample,
    required this.onRestore,
  });

  final VoidCallback onSetUp, onSample, onRestore;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const TabTitle('How do you want to start?'),
          const Text(
            'Setup takes about two minutes. Every step can be changed later.',
          ),
          const SizedBox(height: 16),
          Panel(
            children: [
              ItemRow(
                title: 'Set up my money',
                subtitle: 'Five short steps',
                icon: Icons.tune,
                onTap: onSetUp,
              ),
              ItemRow(
                title: 'Restore a backup',
                subtitle: 'I have used Kasvo before',
                icon: Icons.restore,
                onTap: onRestore,
              ),
              ItemRow(
                title: 'Explore with sample data',
                subtitle: 'Look around first, erase any time',
                icon: Icons.visibility_outlined,
                onTap: onSample,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Nothing you enter leaves this phone.'),
        ],
      ),
    ),
  );
}

/// The shape of every setup step.
class SetupStep extends StatelessWidget {
  const SetupStep({
    super.key,
    required this.number,
    required this.title,
    required this.why,
    required this.children,
    this.onContinue,
    this.onSkip,
  });

  final int number;
  final String title, why;
  final List<Widget> children;
  final VoidCallback? onContinue, onSkip;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          LinearProgressIndicator(value: number / 5),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('$number of 5'),
                TabTitle(title),
                Text(why),
                ...children,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (onContinue != null)
                  BigButton('Continue', onPressed: onContinue),
                if (onSkip != null)
                  TextButton(
                    onPressed: onSkip,
                    child: const Text('Skip for now'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class CurrencyStep extends StatefulWidget {
  const CurrencyStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<CurrencyStep> createState() => _CurrencyStepState();
}

class _CurrencyStepState extends State<CurrencyStep> {
  late String _currency = widget.deps.currency;
  Cycle _cycle = Cycle.monthly;
  late DateTime _payday = () {
    final now = widget.deps.ledger.clock();
    return DateTime(now.year, now.month + 1);
  }();

  Future<void> _pick() async {
    final now = widget.deps.ledger.clock();
    final day = await showDatePicker(
      context: context,
      initialDate: _payday,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (day != null) setState(() => _payday = day);
  }

  Future<void> _continue() async {
    await widget.deps.setCurrency(_currency);
    await widget.deps.ledger.setPayday(_cycle, _payday);
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 1,
    title: 'When does money come in?',
    why: 'This sets the cycle behind your daily safe-to-spend number.',
    onContinue: _continue,
    children: [
      const SectionLabel('Currency'),
      Choices<String>(
        options: const [
          ('INR', 'INR'),
          ('USD', 'USD'),
          ('EUR', 'EUR'),
          ('GBP', 'GBP'),
        ],
        value: _currency,
        onChanged: (c) => setState(() => _currency = c),
      ),
      const SectionLabel('I get paid'),
      Choices<Cycle>(
        options: [for (final c in Cycle.values) (c, c.label)],
        value: _cycle,
        onChanged: (c) => setState(() => _cycle = c),
      ),
      if (_cycle != Cycle.irregular)
        Panel(
          children: [
            ItemRow(
              title: 'Next payday',
              value: shortDay(dayOf(_payday)),
              onTap: _pick,
            ),
          ],
        ),
    ],
  );
}

/// Controllers by name, disposed with the step.
mixin _Inputs<T extends StatefulWidget> on State<T> {
  final _inputs = <String, TextEditingController>{};

  TextEditingController input(String id) =>
      _inputs.putIfAbsent(id, TextEditingController.new);

  /// The amount typed under [id], or null if blank or unreadable.
  Money? amount(String id) {
    final m = Money.tryParse(input(id).text);
    return m == null || m.minor <= 0 ? null : m;
  }

  @override
  void dispose() {
    for (final c in _inputs.values) {
      c.dispose();
    }
    super.dispose();
  }
}

class AccountsStep extends StatefulWidget {
  const AccountsStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<AccountsStep> createState() => _AccountsStepState();
}

class _AccountsStepState extends State<AccountsStep> with _Inputs {
  static const _kinds = [
    ('Bank', AccountType.bank),
    ('Cash', AccountType.cash),
    ('Savings', AccountType.savings),
    ('Credit card', AccountType.card),
  ];

  Future<void> _continue() async {
    final filled = [
      for (final (name, type) in _kinds)
        if (Money.tryParse(input(name).text) != null)
          (name, type, Money.tryParse(input(name).text)!),
    ];
    if (filled.isEmpty) {
      return say(
        ScaffoldMessenger.of(context),
        'Fill at least one balance. Zero is fine.',
      );
    }
    for (final (name, type, opening) in filled) {
      await widget.deps.ledger.addAccount(
        name: name,
        type: type,
        opening: opening,
      );
    }
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 2,
    title: 'Where is your money now?',
    why: 'A rough balance is fine. Leave blank what you do not have.',
    onContinue: _continue,
    children: [
      for (final (name, type) in _kinds)
        Field(
          key: Key('balance-$name'),
          label: switch (type) {
            AccountType.card => '$name: amount you owe',
            AccountType.savings => '$name: kept aside',
            _ => '$name: balance',
          },
          controller: input(name),
          number: true,
        ),
    ],
  );
}

class BillsStep extends StatefulWidget {
  const BillsStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<BillsStep> createState() => _BillsStepState();
}

class _BillsStepState extends State<BillsStep> with _Inputs {
  static const _names = ['Rent', 'Internet', 'Phone', 'Electricity', 'Music'];

  /// The next date falling on [day] of a month, today included.
  DateTime _next(int day) {
    final now = widget.deps.ledger.clock();
    DateTime on(int month) {
      final last = DateTime(now.year, month + 1, 0).day;
      return DateTime(now.year, month, day < last ? day : last);
    }

    final here = on(now.month);
    return here.isBefore(DateTime(now.year, now.month, now.day))
        ? on(now.month + 1)
        : here;
  }

  Future<void> _continue() async {
    final ledger = widget.deps.ledger;
    final account = (await ledger.accounts()).firstOrNull?.id;
    final category = (await ledger.categories())
        .where((c) => c.icon == 'bills')
        .firstOrNull
        ?.id;
    for (final name in _names) {
      final value = amount(name);
      if (value == null) continue;
      final day = int.tryParse(input('day $name').text) ?? 1;
      await ledger.addBill(
        name: name,
        amount: value,
        frequency: Frequency.monthly,
        due: _next(day.clamp(1, 31)),
        accountId: account,
        categoryId: category,
      );
    }
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 3,
    title: 'Which bills repeat?',
    why: 'They are held back so you never spend rent by accident.',
    onContinue: _continue,
    onSkip: widget.onNext,
    children: [
      for (final name in _names)
        Row(
          children: [
            Expanded(
              flex: 3,
              child: Field(
                key: Key('bill-$name'),
                label: '$name a month',
                controller: input(name),
                number: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Field(
                label: 'Day',
                controller: input('day $name'),
                number: true,
              ),
            ),
          ],
        ),
    ],
  );
}

class AsideStep extends StatefulWidget {
  const AsideStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<AsideStep> createState() => _AsideStepState();
}

class _AsideStepState extends State<AsideStep> with _Inputs {
  Plan? _plan;

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.plan().then((p) {
      if (mounted) setState(() => _plan = p);
    });
  }

  Money _daily(Plan p, Money aside) {
    final pool = (p.result.free - aside).minor + p.spentToday.minor;
    return Money(pool < 0 ? 0 : pool ~/ p.result.days ~/ 100 * 100);
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final value = amount('aside') ?? Money.zero;
    return SetupStep(
      number: 4,
      title: 'Put something aside?',
      why: 'Kasvo keeps this out of your daily number.',
      onContinue: () async {
        final typed = amount('aside');
        if (typed != null) {
          await widget.deps.ledger.addSetAside('Savings goal', typed);
        }
        widget.onNext();
      },
      onSkip: widget.onNext,
      children: [
        Field(
          key: const Key('set-aside'),
          label: 'Amount',
          controller: input('aside'),
          number: true,
          onChanged: (_) => setState(() {}),
        ),
        if (plan != null) ...[
          const SizedBox(height: 16),
          Text(
            'Daily number without this: '
            '${widget.deps.money(_daily(plan, Money.zero))}',
          ),
          Text(
            'With it set aside: ${widget.deps.money(_daily(plan, value))}',
            style: TextStyle(
              color: context.tokens.link,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}
