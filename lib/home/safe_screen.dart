import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/awards.dart';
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
  bool _checked = false;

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
                ItemRow(title: tr('Held for goals'), value: less(p.goalsHeld)),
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
              onChanged: (price) {
                // One check for each visit that asks.
                if (!_checked && Money.tryParse(price) != null) {
                  _checked = true;
                  widget.deps.ledger.bump('count.afford');
                }
                setState(() {});
              },
            ),
            if (verdict != null)
              Padding(padding: const EdgeInsets.all(8), child: Text(verdict)),
            const SizedBox(height: 16),
            BigButton(
              tr('Payday'),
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
  Widget build(BuildContext context) => Watch<(Cycle, DateTime)>(
    on: deps.ledger,
    load: deps.ledger.payday,
    builder: (context, data) {
      final (cycle, anchor) = data;
      return SubPage(
        title: tr('Payday'),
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
        ],
      );
    },
  );
}
