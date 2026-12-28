import 'package:material_ui/material_ui.dart';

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
      return 'That is ${money(cost - r.free)} more than you have free before '
          'payday.';
    }
    final pool = (r.free - cost).minor + p.spentToday.minor;
    final daily = Money(pool ~/ r.days ~/ 100 * 100);
    return 'It fits. You would have ${money(daily)} a day until payday.';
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
          title: 'Safe to spend',
          children: [
            Figure(
              caption: 'Each day until payday',
              value: deps.money(p.result.daily),
              note: '${p.result.days} days, until ${shortDay(dayOf(p.payday))}',
              hero: true,
            ),
            const SizedBox(height: 12),
            Panel(
              children: [
                ItemRow(
                  title: 'In spendable accounts',
                  value: deps.money(p.spendable),
                ),
                ItemRow(title: 'Bills before payday', value: less(p.bills)),
                ItemRow(title: 'Card dues', value: less(p.cardDue)),
                ItemRow(title: 'You owe people', value: less(p.youOwe)),
                ItemRow(title: 'Set aside', value: less(p.setAside)),
                ItemRow(
                  title: 'Free until payday',
                  value: deps.money(p.result.free),
                ),
                ItemRow(title: 'Spent today', value: deps.money(p.spentToday)),
                ItemRow(
                  title: 'Left today',
                  value: deps.money(p.result.leftToday),
                ),
              ],
            ),
            const SectionLabel('Can I afford it?'),
            Field(
              key: const Key('afford'),
              label: 'Price',
              controller: _cost,
              number: true,
              onChanged: (_) => setState(() {}),
            ),
            if (verdict != null)
              Padding(padding: const EdgeInsets.all(8), child: Text(verdict)),
            const SizedBox(height: 16),
            BigButton(
              'Payday and set-asides',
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
            title: 'Payday and set-asides',
            children: [
              const SectionLabel('How often are you paid?'),
              Choices<Cycle>(
                options: [for (final c in Cycle.values) (c, c.label)],
                value: cycle,
                onChanged: (c) => deps.ledger.setPayday(c, anchor),
              ),
              if (cycle != Cycle.irregular)
                Panel(
                  children: [
                    ItemRow(
                      title: 'A payday',
                      value: shortDay(dayOf(anchor)),
                      onTap: () => _pickDate(context, cycle, anchor),
                    ),
                  ],
                ),
              const SectionLabel('Set aside (tap to release)'),
              if (asides.isNotEmpty)
                Panel(
                  children: [
                    for (final a in asides)
                      ItemRow(
                        title: a.name,
                        value: deps.money(Money(a.amount)),
                        onTap: () => deps.ledger.removeSetAside(a.id),
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              BigButton(
                'Set money aside',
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
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Set money aside'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Field(label: 'For', controller: _name),
        Field(label: 'Amount', controller: _amount, number: true),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
