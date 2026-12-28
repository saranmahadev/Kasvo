import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/loans.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'instalment_form.dart' show parseRate;

/// The bigger cue when nothing is left to repay.
Future<void> _paid(Deps deps, String id, Cue otherwise) async {
  final open = (await deps.ledger.loans()).any(
    (l) => l.id == id && l.left.minor > 0,
  );
  if (open) return cues.play(otherwise);
  await cues.rewardOnce(deps.ledger, 'loan.$id', otherwise: otherwise);
}

Future<void> _pay(BuildContext context, Deps deps, LoanView loan) {
  final messenger = ScaffoldMessenger.of(context);
  return once('loan.${loan.id}', () async {
    final done = await deps.ledger.payLoan(loan.id);
    await _paid(deps, loan.id, Cue.cleared);
    say(
      messenger,
      '${loan.name} · ${tr('Paid')}',
      undo: () => deps.ledger.undoLoanPayment(done),
    );
  }, settle: const Duration(milliseconds: 600));
}

/// An instalment due soon, with its Paid button.
class LoanDueRow extends StatelessWidget {
  const LoanDueRow(this.deps, this.loan, {super.key});

  final Deps deps;
  final LoanView loan;

  @override
  Widget build(BuildContext context) => ItemRow(
    title: '${loan.name} · ${deps.money(loan.emi)}',
    subtitle: trf('Due {date}', {'date': shortDay(loan.nextDue)}),
    trailing: FilledButton.tonal(
      onPressed: () => _pay(context, deps, loan),
      child: Text(tr('Paid')),
    ),
  );
}

class LoansScreen extends StatelessWidget {
  const LoansScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<LoanView>>(
    on: deps.ledger,
    load: deps.ledger.loans,
    builder: (context, loans) => SubPage(
      title: tr('Loans'),
      footer: BigButton(
        tr('Add loan'),
        key: const Key('add-loan'),
        onPressed: () => push(context, LoanForm(deps: deps)),
      ),
      children: [
        if (loans.isEmpty)
          Text(tr('Add a loan to see its schedule and what is left.'))
        else ...[
          Figure(
            caption: tr('Still to repay'),
            value: deps.money(loans.fold(Money.zero, (s, l) => s + l.left)),
            hero: true,
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              for (final l in loans)
                ItemRow(
                  title: l.name,
                  subtitle: l.left.minor == 0
                      ? tr('Paid off')
                      : trf('{paid} of {months} paid · next {date}', {
                          'paid': l.paidCount,
                          'months': l.months,
                          'date': shortDay(l.nextDue),
                        }),
                  value: deps.money(l.left),
                  onTap: () =>
                      push(context, LoanDetailScreen(deps: deps, id: l.id)),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

class LoanDetailScreen extends StatefulWidget {
  const LoanDetailScreen({super.key, required this.deps, required this.id});

  final Deps deps;
  final String id;

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  final _extra = TextEditingController();

  @override
  void dispose() {
    _extra.dispose();
    super.dispose();
  }

  Future<void> _payExtra(LoanView loan) async {
    final amount = Money.tryParse(_extra.text);
    if (amount == null || amount.minor <= 0 || amount.minor > loan.left.minor) {
      return refuse(ScaffoldMessenger.of(context), tr('Check the amount'));
    }
    _extra.clear();
    await widget.deps.ledger.payLoanExtra(loan.id, amount);
    await _paid(widget.deps, loan.id, Cue.saved);
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return Watch<LoanView?>(
      on: deps.ledger,
      load: () async => (await deps.ledger.loans())
          .where((l) => l.id == widget.id)
          .firstOrNull,
      builder: (context, l) {
        if (l == null) return const SubPage(title: '', children: []);
        final interest = l.interestToCome;
        return SubPage(
          title: l.name,
          actions: [
            IconButton(
              tooltip: tr('Remove loan'),
              icon: const Icon(Icons.visibility_off_outlined),
              onPressed: () async {
                Navigator.of(context).pop();
                await deps.ledger.hideAccount(l.id);
                cues.play(Cue.weighty);
              },
            ),
          ],
          footer: l.schedule.isEmpty
              ? null
              : BigButton(
                  trf('Pay {amount} now', {'amount': deps.money(l.emi)}),
                  onPressed: () => _pay(context, deps, l),
                ),
          children: [
            Figure(
              caption: tr('Still to repay'),
              value: deps.money(l.left),
              note: l.schedule.isEmpty
                  ? tr('Paid off')
                  : trf('Ends {date}', {
                      'date': monthLabel(l.schedule.last.due),
                    }),
              hero: true,
            ),
            const SizedBox(height: 12),
            Panel(
              children: [
                ItemRow(
                  title: tr('Principal repaid'),
                  value: deps.money(l.repaid),
                ),
                ItemRow(
                  title: tr('Interest still to pay'),
                  value: deps.money(interest),
                ),
              ],
            ),
            if (l.left.minor > 0) ...[
              Field(
                label: tr('Extra payment'),
                controller: _extra,
                number: true,
              ),
              const SizedBox(height: 8),
              BigButton(
                tr('Record extra payment'),
                quiet: true,
                onPressed: () => _payExtra(l),
              ),
              SectionLabel(tr('Schedule')),
              Panel(
                children: [
                  for (final i in l.schedule.take(12))
                    ItemRow(
                      title: '${shortDay(dayOf(i.due))} ${i.due.year}',
                      subtitle: trf('Principal {p} · interest {i}', {
                        'p': deps.money(Money(i.principal)),
                        'i': deps.money(Money(i.interest)),
                      }),
                      value: deps.money(Money(i.principal + i.interest)),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class LoanForm extends StatefulWidget {
  const LoanForm({super.key, required this.deps});

  final Deps deps;

  @override
  State<LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends State<LoanForm> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _months = TextEditingController();
  late DateTime _first = widget.deps.ledger.clock();
  List<AccountView> _accounts = [];
  String? _from;

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.accounts(homeOnly: true).then((a) {
      if (mounted) {
        setState(() {
          _accounts = a;
          _from = a.firstOrNull?.id;
        });
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _rate, _months]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final year = widget.deps.ledger.clock().year;
    final day = await showDatePicker(
      context: context,
      initialDate: _first,
      firstDate: DateTime(year - 40),
      lastDate: DateTime(year + 2),
    );
    if (day != null) setState(() => _first = day);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final amount = Money.tryParse(_amount.text);
    final rate = parseRate(_rate.text);
    final months = int.tryParse(_months.text);
    if (name.isEmpty ||
        amount == null ||
        amount.minor <= 0 ||
        rate == null ||
        months == null ||
        months < 1 ||
        months > 600) {
      return refuse(
        ScaffoldMessenger.of(context),
        tr('Enter a name, amount, rate and months'),
      );
    }
    Navigator.of(context).pop();
    await widget.deps.ledger.addLoan(
      name: name,
      principal: amount,
      rateBp: rate,
      months: months,
      firstDue: _first,
      payFrom: _from,
    );
    cues.play(Cue.saved);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('New loan'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(label: tr('Name'), controller: _name),
      Field(label: tr('Amount borrowed'), controller: _amount, number: true),
      Field(label: tr('Yearly interest %'), controller: _rate, number: true),
      Field(label: tr('Months'), controller: _months, number: true),
      const SizedBox(height: 12),
      Panel(
        children: [
          ItemRow(
            title: tr('First instalment'),
            value: '${shortDay(dayOf(_first))} ${_first.year}',
            onTap: _pick,
          ),
        ],
      ),
      SectionLabel(tr('Paid from')),
      Choices<String>(
        options: [for (final a in _accounts) (a.id, a.name)],
        value: _from,
        onChanged: (a) => setState(() => _from = a),
      ),
    ],
  );
}
