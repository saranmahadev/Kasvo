import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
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
  static final _pages = [
    (
      Icons.group_outlined,
      tr('Count your share, not the whole bill'),
      tr('Splits, refunds and repayments stay out of your spending.'),
    ),
    (
      Icons.today_outlined,
      tr('One number for today'),
      tr(
        'Bills and savings are held back first. The rest is split until payday.',
      ),
    ),
    (
      Icons.lock_outline,
      tr('Your money stays on your phone'),
      tr(
        'No account, ads or tracking, and Kasvo never asks for network access.',
      ),
    ),
  ];
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, title, body) = _pages[_page];
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: Readable(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: widget.onDone,
                    child: Text(tr('Skip intro')),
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
                Text(
                  trf('{page} of 3', {'page': _page + 1}),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                BigButton(
                  last ? tr('Set up Kasvo') : tr('Next'),
                  onPressed: last
                      ? widget.onDone
                      : () => setState(() => _page++),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SetupStart extends StatelessWidget {
  const SetupStart({
    super.key,
    required this.languages,
    required this.onSetUp,
    required this.onSample,
    required this.onRestore,
  });

  final Widget languages;
  final VoidCallback onSetUp, onSample, onRestore;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Readable(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TabTitle(tr('How do you want to start?')),
            Text(
              tr(
                'Setup takes about two minutes. Every step can be changed later.',
              ),
            ),
            const SizedBox(height: 16),
            Panel(
              children: [
                ItemRow(
                  title: tr('Set up my money'),
                  subtitle: tr('Seven short steps'),
                  icon: Icons.tune,
                  onTap: onSetUp,
                ),
                ItemRow(
                  title: tr('Restore a backup'),
                  subtitle: tr('I have used Kasvo before'),
                  icon: Icons.restore,
                  onTap: onRestore,
                ),
                ItemRow(
                  title: tr('Explore with sample data'),
                  subtitle: tr('Look around first, erase any time'),
                  icon: Icons.visibility_outlined,
                  onTap: onSample,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(tr('Nothing you enter leaves this phone.')),
            const SizedBox(height: 16),
            languages,
          ],
        ),
      ),
    ),
  );
}

/// How a step goes back to the one before it.
class SetupBack extends InheritedWidget {
  const SetupBack({super.key, required this.onBack, required super.child});

  final VoidCallback? onBack;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SetupBack>()?.onBack;

  @override
  bool updateShouldNotify(SetupBack old) => true;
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
    body: Readable(
      child: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: number / 7),
            if (SetupBack.of(context) case final back?)
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  key: const Key('setup-back'),
                  tooltip: tr('Back'),
                  onPressed: back,
                  icon: const Icon(Icons.arrow_back),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(trf('{number} of 7', {'number': number})),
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
                    BigButton(tr('Continue'), onPressed: onContinue),
                  if (onSkip != null)
                    TextButton(
                      onPressed: onSkip,
                      child: Text(tr('Skip for now')),
                    ),
                ],
              ),
            ),
          ],
        ),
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

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    if (await widget.deps.ledger.setting('payday.anchor') == null) return;
    final (cycle, anchor) = await widget.deps.ledger.payday();
    if (!mounted) return;
    setState(() {
      _cycle = cycle;
      _payday = anchor;
    });
  }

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
    cues.play(Cue.saved);
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 1,
    title: tr('When does money come in?'),
    why: tr('This sets the cycle behind your daily safe-to-spend number.'),
    onContinue: _continue,
    children: [
      SectionLabel(tr('Currency')),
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
      SectionLabel(tr('I get paid')),
      Choices<Cycle>(
        options: [for (final c in Cycle.values) (c, tr(c.label))],
        value: _cycle,
        onChanged: (c) => setState(() => _cycle = c),
      ),
      if (_cycle != Cycle.irregular)
        Panel(
          children: [
            ItemRow(
              title: tr('Next payday'),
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
  static final _kinds = [
    (tr('Bank'), AccountType.bank),
    (tr('Cash'), AccountType.cash),
    (tr('Savings'), AccountType.savings),
    (tr('Credit card'), AccountType.card),
  ];

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.accounts().then((accounts) {
      if (!mounted) return;
      for (final (name, type) in _kinds) {
        final a = accounts.where((a) => a.type == type && a.name == name);
        if (a.isNotEmpty) {
          input(name).text = Money(a.first.opening.minor.abs()).plain;
        }
      }
    });
  }

  Future<void> _continue() => once('setup.accounts', () async {
    final messenger = ScaffoldMessenger.of(context);
    final filled = <(String, AccountType, Money)>[];
    for (final (name, type) in _kinds) {
      final text = input(name).text.trim();
      if (text.isEmpty) continue;
      final value = Money.tryParse(text);
      if (value == null) {
        return refuse(
          messenger,
          trf('Check the amount for {name}', {'name': name}),
        );
      }
      filled.add((name, type, value));
    }
    if (filled.isEmpty) {
      return refuse(messenger, tr('Fill at least one balance. Zero is fine.'));
    }
    final had = await widget.deps.ledger.accounts();
    for (final (name, type, opening) in filled) {
      final old = had.where((a) => a.type == type && a.name == name);
      if (old.isEmpty) {
        await widget.deps.ledger.addAccount(
          name: name,
          type: type,
          opening: opening,
        );
      } else {
        await widget.deps.ledger.updateAccount(old.first.id, opening: opening);
      }
    }
    cues.play(Cue.saved);
    widget.onNext();
  });

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 2,
    title: tr('Where is your money now?'),
    why: tr('A rough balance is fine. Leave blank what you do not have.'),
    onContinue: _continue,
    children: [
      for (final (name, type) in _kinds)
        Field(
          key: Key('balance-$name'),
          label: switch (type) {
            AccountType.card => trf('{name}: amount you owe', {'name': name}),
            AccountType.savings => trf('{name}: kept aside', {'name': name}),
            _ => trf('{name}: balance', {'name': name}),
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
  static final _names = [
    tr('Rent'),
    tr('Internet'),
    tr('Phone'),
    tr('Electricity'),
    tr('Music'),
  ];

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

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.bills().then((bills) {
      if (!mounted) return;
      for (final b in bills.where((b) => _names.contains(b.name))) {
        input(b.name).text = b.amount.plain;
        input('day ${b.name}').text = '${b.dayOfMonth}';
      }
    });
  }

  Future<void> _continue() => once('setup.bills', () async {
    final messenger = ScaffoldMessenger.of(context);
    final filled = <(String, Money, int)>[];
    for (final name in _names) {
      final text = input(name).text.trim();
      if (text.isEmpty) continue;
      final value = Money.tryParse(text);
      if (value == null) {
        return refuse(
          messenger,
          trf('Check the amount for {name}', {'name': name}),
        );
      }
      if (value.minor == 0) continue;
      final day = int.tryParse(input('day $name').text.trim());
      if (day == null || day < 1 || day > 31) {
        return refuse(
          messenger,
          trf('Which day of the month is {name} due?', {'name': name}),
        );
      }
      filled.add((name, value, day));
    }
    final ledger = widget.deps.ledger;
    final account = (await ledger.accounts()).firstOrNull?.id;
    final category = (await ledger.categories())
        .where((c) => c.icon == 'bills')
        .firstOrNull
        ?.id;
    final had = await ledger.bills();
    for (final (name, value, day) in filled) {
      for (final old in had.where((b) => b.name == name)) {
        await ledger.removeBill(old.id);
      }
      await ledger.addBill(
        name: name,
        amount: value,
        frequency: Frequency.monthly,
        due: _next(day),
        accountId: account,
        categoryId: category,
      );
    }
    cues.play(Cue.saved);
    widget.onNext();
  });

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 3,
    title: tr('Which bills repeat?'),
    why: tr('They are held back so you never spend rent by accident.'),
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
                label: trf('{name} a month', {'name': name}),
                controller: input(name),
                number: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Field(
                key: Key('day-$name'),
                label: tr('Day'),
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
    widget.deps.ledger.setAsides().then((asides) {
      final mine = asides.where((a) => a.name == tr('Kept aside'));
      if (mounted && mine.isNotEmpty) {
        setState(() => input('aside').text = Money(mine.first.amount).plain);
      }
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
      title: tr('Put something aside?'),
      why: tr('Kasvo keeps this out of your daily number.'),
      onContinue: () => once('setup.aside', () async {
        final text = input('aside').text.trim();
        final typed = Money.tryParse(text);
        if (text.isNotEmpty && typed == null) {
          return refuse(ScaffoldMessenger.of(context), tr('Check the amount'));
        }
        final ledger = widget.deps.ledger;
        for (final old in await ledger.setAsides()) {
          if (old.name == tr('Kept aside')) {
            await ledger.removeSetAside(old.id);
          }
        }
        if (typed != null && typed.minor > 0) {
          await ledger.addSetAside(tr('Kept aside'), typed);
        }
        cues.play(Cue.saved);
        widget.onNext();
      }),
      onSkip: widget.onNext,
      children: [
        Field(
          key: const Key('set-aside'),
          label: tr('Amount'),
          controller: input('aside'),
          number: true,
          onChanged: (_) => setState(() {}),
        ),
        if (plan != null) ...[
          const SizedBox(height: 16),
          Text(
            trf('Daily number without this: {daily}', {
              'daily': widget.deps.money(_daily(plan, Money.zero)),
            }),
          ),
          Text(
            trf('With it set aside: {daily}', {
              'daily': widget.deps.money(_daily(plan, value)),
            }),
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
