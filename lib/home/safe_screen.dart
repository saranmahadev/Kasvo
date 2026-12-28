import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/plan.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';

/// Why today's amount is what it is, and what a purchase would do to it.
class SafeToSpendScreen extends StatefulWidget {
  const SafeToSpendScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<SafeToSpendScreen> createState() => _SafeToSpendScreenState();
}

class _SafeToSpendScreenState extends State<SafeToSpendScreen> {
  final _cost = TextEditingController();

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  String? _verdict(Plan p) {
    final cost = Money.tryParse(_cost.text);
    if (cost == null || cost.minor == 0) return null;
    final money = widget.deps.money;
    final r = p.result;
    if (cost.minor > r.free.minor) {
      return trf('That is {money} more than you have free before payday.', {
        'money': money(cost - r.free),
      });
    }
    final pool = (r.free - cost).minor + p.spentToday.minor;
    final daily = Money(pool ~/ r.days ~/ 100 * 100);
    return trf('It fits. You would have {money} a day until payday.', {
      'money': money(daily),
    });
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return Watch<Plan>(
      on: deps.ledger,
      load: deps.ledger.plan,
      builder: (context, p) {
        String less(Money m) => '−${deps.money(m)}';
        final verdict = _verdict(p);
        return SubPage(
          title: tr('Safe to spend'),
          children: [
            Figure(
              caption: tr('Each day until payday'),
              value: deps.money(p.result.daily),
              note: trf('{days} days, until {dayOf}', {
                'days': p.result.days,
                'dayOf': shortDay(dayOf(p.payday)),
              }),
              hero: true,
            ),
            const SizedBox(height: 12),
            Panel(
              children: [
                ItemRow(
                  title: tr('In spendable accounts'),
                  value: deps.money(p.spendable),
                ),
                ItemRow(title: tr('Bills before payday'), value: less(p.bills)),
                ItemRow(title: tr('Card dues'), value: less(p.cardDue)),
                ItemRow(title: tr('You owe people'), value: less(p.youOwe)),
                ItemRow(title: tr('Set aside'), value: less(p.setAside)),
                ItemRow(
                  title: tr('Free until payday'),
                  value: deps.money(p.result.free),
                ),
                ItemRow(
                  title: tr('Spent today'),
                  value: deps.money(p.spentToday),
                ),
                ItemRow(
                  title: tr('Left today'),
                  value: deps.money(p.result.leftToday),
                ),
              ],
            ),
            SectionLabel(tr('Can I afford it?')),
            Field(
              key: const Key('afford'),
              label: tr('Price'),
              controller: _cost,
              number: true,
              onChanged: (_) => setState(() {}),
            ),
            if (verdict != null)
              Padding(padding: const EdgeInsets.all(8), child: Text(verdict)),
            const SizedBox(height: 16),
            BigButton(
              tr('Payday and set-asides'),
              quiet: true,
              onPressed: () => push(context, PaydayScreen(deps: deps)),
            ),
          ],
        );
      },
    );
  }
}

class PaydayScreen extends StatelessWidget {
  const PaydayScreen({super.key, required this.deps});

  final Deps deps;

  Future<void> _pickDate(
    BuildContext context,
    Cycle cycle,
    DateTime anchor,
  ) async {
    final now = deps.ledger.clock();
    final day = await showDatePicker(
      context: context,
      initialDate: anchor,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (day != null) await deps.ledger.setPayday(cycle, day);
  }

  @override
  Widget build(BuildContext context) =>
      Watch<((Cycle, DateTime), List<SetAsideRow>)>(
        on: deps.ledger,
        load: () async =>
            (await deps.ledger.payday(), await deps.ledger.setAsides()),
        builder: (context, data) {
          final ((cycle, anchor), asides) = data;
          return SubPage(
            title: tr('Payday and set-asides'),
            children: [
              SectionLabel(tr('How often are you paid?')),
              Choices<Cycle>(
                options: [for (final c in Cycle.values) (c, tr(c.label))],
                value: cycle,
                onChanged: (c) => deps.ledger.setPayday(c, anchor),
              ),
              if (cycle != Cycle.irregular)
                Panel(
                  children: [
                    ItemRow(
                      title: tr('A payday'),
                      value: shortDay(dayOf(anchor)),
                      onTap: () => _pickDate(context, cycle, anchor),
                    ),
                  ],
                ),
              SectionLabel(tr('Set aside (tap to release)')),
              if (asides.isNotEmpty)
                Panel(
                  children: [
                    for (final a in asides)
                      ItemRow(
                        title: a.name,
                        value: deps.money(Money(a.amount)),
                        onTap: () async {
                          final yes = await confirm(
                            context,
                            title: trf('Release {name}?', {'name': a.name}),
                            body: tr(
                              'This money goes back into your daily number.',
                            ),
                            action: tr('Release'),
                          );
                          if (yes) await deps.ledger.removeSetAside(a.id);
                        },
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              BigButton(
                tr('Set money aside'),
                quiet: true,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _SetAsideDialog(deps),
                ),
              ),
            ],
          );
        },
      );
}

class _SetAsideDialog extends StatefulWidget {
  const _SetAsideDialog(this.deps);

  final Deps deps;

  @override
  State<_SetAsideDialog> createState() => _SetAsideDialogState();
}

class _SetAsideDialogState extends State<_SetAsideDialog> {
  final _name = TextEditingController();
  final _amount = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = Money.tryParse(_amount.text);
    if (_name.text.trim().isEmpty || amount == null || amount.minor <= 0) {
      return;
    }
    Navigator.pop(context);
    await widget.deps.ledger.addSetAside(_name.text.trim(), amount);
    cues.play(Cue.saved);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Set money aside')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Field(label: tr('For'), controller: _name),
        Field(label: tr('Amount'), controller: _amount, number: true),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Cancel')),
      ),
      TextButton(onPressed: _save, child: Text(tr('Save'))),
    ],
  );
}
