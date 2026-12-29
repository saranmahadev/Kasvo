import '../feedback/cues.dart';
import '../settings/habits_choices.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/plan.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../lock/pin_pad.dart';
import '../settings/export_screen.dart';
import 'last_steps.dart';
import 'name_step.dart';
import 'welcome.dart';
import 'steps.dart';
import 'sample.dart';

/// Intro and guided setup. The step is stored, so it resumes.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.deps});

  final Deps deps;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  String? _step;

  Deps get deps => widget.deps;

  @override
  void initState() {
    super.initState();
    deps.ledger.setting('setup.step').then((s) {
      if (mounted) setState(() => _step = s ?? 'intro');
    });
  }

  Future<void> _go(String step) async {
    await deps.ledger.setSetting('setup.step', step);
    if (mounted) setState(() => _step = step);
  }

  Future<void> _sample() async {
    await loadSample(deps.ledger);
    await deps.ledger.setSetting('setup.done', 'yes');
  }

  static const _before = {
    'name': 'start',
    'currency': 'name',
    'accounts': 'currency',
    'bills': 'accounts',
    'pin': 'bills',
    'habits': 'pin',
    'backup': 'habits',
    'ready': 'backup',
  };

  @override
  Widget build(BuildContext context) {
    final before = _before[_step];
    return PopScope(
      canPop: before == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && before != null) _go(before);
      },
      child: SetupBack(
        onBack: before == null ? null : () => _go(before),
        child: _page(),
      ),
    );
  }

  Widget _page() => switch (_step) {
    null => const Scaffold(),
    'intro' => Intro(onDone: () => _go('start')),
    'start' => Welcome(
      languages: LanguageChoices(deps: deps),
      onNew: () => _go('name'),
      onSample: _sample,
      onBack: () => push(context, RestoreScreen(deps: deps)),
    ),
    'name' => NameStep(deps: deps, onNext: () => _go('currency')),
    'currency' => CurrencyStep(deps: deps, onNext: () => _go('accounts')),
    'accounts' => AccountsStep(deps: deps, onNext: () => _go('bills')),
    'bills' => BillsStep(deps: deps, onNext: () => _go('pin')),
    'pin' => SetupStep(
      number: 5,
      title: tr('Protect Kasvo'),
      why: tr('The PIN locks the app. Your data is already encrypted.'),
      onSkip: () => _go('habits'),
      children: [
        NewPin(
          onDone: (pin) async {
            await deps.lock.setPin(pin);
            cues.play(Cue.saved);
            deps.lockOn = true;
            await _go('habits');
          },
        ),
      ],
    ),
    'habits' => HabitsStep(deps: deps, onNext: () => _go('backup')),
    'backup' => BackupStep(deps: deps, onNext: () => _go('ready')),
    _ => ReadyStep(deps: deps),
  };
}

class ReadyStep extends StatelessWidget {
  const ReadyStep({super.key, required this.deps});

  final Deps deps;

  Future<(Plan, List<AccountView>, List<BillView>)> _load() async => (
    await deps.ledger.plan(),
    await deps.ledger.accounts(),
    await deps.ledger.bills(),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.tokens.ground,
    body: SafeArea(
      child: Watch<(Plan, List<AccountView>, List<BillView>)>(
        on: deps.ledger,
        load: _load,
        builder: (context, data) {
          final (plan, accounts, bills) = data;
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TabTitle(tr('You’re ready')),
                Figure(
                  caption: tr('Safe to spend each day'),
                  value: deps.money(plan.result.daily),
                  note: trf('{days} days until payday', {
                    'days': plan.result.days,
                  }),
                  hero: true,
                ),
                const SizedBox(height: 16),
                Text(
                  accounts.length == 1
                      ? tr('1 account added')
                      : trf('{length} accounts added', {
                          'length': accounts.length,
                        }),
                ),
                Text(
                  bills.length == 1
                      ? tr('1 bill scheduled')
                      : trf('{length} bills scheduled', {
                          'length': bills.length,
                        }),
                ),
                const Spacer(),
                BigButton(
                  tr('Go to Home'),
                  onPressed: () {
                    cues.play(Cue.reward);
                    // Awards earned from here on are celebrated.
                    deps.ledger.db.putSetting('awards.started', 'yes');
                    deps.ledger.setSetting('setup.done', 'yes');
                  },
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
