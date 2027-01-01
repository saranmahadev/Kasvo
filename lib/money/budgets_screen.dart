import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/budgets.dart';
import '../data/ledger.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/period.dart';
import '../l10n/tr.dart';

/// One budget as a bar with what is left.
class BudgetMeter extends StatelessWidget {
  const BudgetMeter(this.deps, this.budget, {super.key});

  final Deps deps;
  final BudgetView budget;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final b = budget;
    final over = b.left.isNegative;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        children: [
          InkWell(
            onTap: () =>
                push(context, BudgetDetailScreen(deps: deps, id: b.id)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        trf('{spent} of {limit}', {
                          'spent': deps.money(b.spent),
                          'limit': deps.money(b.limit),
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (b.percent / 100).clamp(0, 1).toDouble(),
                    color: over ? t.warn : t.link,
                    backgroundColor: t.hairline,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    semanticsLabel: b.name,
                    semanticsValue: '${b.percent}%',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    trf(over ? tr('{amount} over') : tr('{amount} left'), {
                      'amount': deps.money(over ? -b.left : b.left),
                    }),
                    style: TextStyle(
                      fontSize: 12,
                      color: over ? t.warn : t.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<BudgetView>>(
    on: deps.ledger,
    load: deps.ledger.budgets,
    builder: (context, budgets) => SubPage(
      title: tr('Budgets'),
      footer: BigButton(
        tr('Add budget'),
        key: const Key('add-budget'),
        onPressed: () => push(context, BudgetForm(deps: deps)),
      ),
      children: [
        if (budgets.isEmpty)
          Text(tr('A budget watches what you spend over a week or a month.')),
        for (final b in budgets) BudgetMeter(deps, b),
      ],
    ),
  );
}

class BudgetDetailScreen extends StatelessWidget {
  const BudgetDetailScreen({super.key, required this.deps, required this.id});

  final Deps deps;
  final String id;

  @override
  Widget build(BuildContext context) => Watch<(BudgetView?, List<TxnView>)>(
    on: deps.ledger,
    load: () async {
      final b = (await deps.ledger.budgets())
          .where((b) => b.id == id)
          .firstOrNull;
      if (b?.keptFrom case final from?) {
        await cues.rewardOnce(deps.ledger, 'budget.$id.$from');
      }
      return (
        b,
        b == null
            ? <TxnView>[]
            : await deps.ledger.budgetEntries(b.categoryId, b.from, b.to),
      );
    },
    builder: (context, data) {
      final (b, entries) = data;
      if (b == null) return const SubPage(title: '', children: []);
      final largest = [...entries]
        ..sort((a, c) => c.spending.compareTo(a.spending));
      return SubPage(
        title: b.name,
        actions: [
          IconButton(
            tooltip: tr('Edit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => push(context, BudgetForm(deps: deps, edit: b)),
          ),
        ],
        children: [
          Figure(
            caption: tr(b.left.isNegative ? tr('Over by') : tr('Left')),
            value: deps.money(b.left.isNegative ? -b.left : b.left),
            note: '${shortDay(dayOf(b.from))} – ${shortDay(dayOf(b.to))}',
            hero: true,
          ),
          if (b.keptFrom != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(tr('The period before stayed within budget')),
            ),
          const SizedBox(height: 12),
          Panel(
            children: [
              ItemRow(
                title: tr('Planned by today'),
                value: deps.money(b.plannedByToday),
              ),
              ItemRow(title: tr('Actual by today'), value: deps.money(b.spent)),
              ItemRow(
                title: tr('For each day left'),
                value: deps.money(b.perDay),
              ),
            ],
          ),
          if (largest.isNotEmpty) ...[
            SectionLabel(tr('Largest')),
            Panel(
              children: [
                for (final t in largest.take(5))
                  TxnTile(deps, t, showDay: true),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class BudgetForm extends StatefulWidget {
  const BudgetForm({super.key, required this.deps, this.edit});

  final Deps deps;
  final BudgetView? edit;

  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<BudgetForm> {
  late final edit = widget.edit;
  late final _amount = TextEditingController(text: edit?.amount.plain);
  late BudgetPeriod _period = edit?.period ?? BudgetPeriod.month;
  late String _category = edit?.categoryId ?? '';
  late bool _carry = edit?.carry ?? false;
  late bool _alerts = edit?.alerts ?? true;
  late bool _onPayday = edit?.onPayday ?? false;
  late DateTime _from = edit?.from ?? widget.deps.ledger.clock();
  late DateTime _to =
      edit?.to ?? DateTime(_from.year, _from.month, _from.day + 6);
  List<CategoryRow> _categories = [];

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.categories().then((c) {
      if (mounted) setState(() => _categories = c);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pick(bool from) async {
    final year = widget.deps.ledger.clock().year;
    final day = await showDatePicker(
      context: context,
      initialDate: from ? _from : _to,
      firstDate: DateTime(year - 5),
      lastDate: DateTime(year + 5),
    );
    if (day == null) return;
    setState(() {
      from ? _from = day : _to = day;
      if (_to.isBefore(_from)) _to = _from;
    });
  }

  Future<void> _save() async {
    final amount = Money.tryParse(_amount.text);
    if (amount == null || amount.minor <= 0) {
      return refuse(ScaffoldMessenger.of(context), tr('Enter an amount'));
    }
    final deps = widget.deps;
    final category = _category.isEmpty ? null : _category;
    Navigator.of(context).pop();
    cues.play(Cue.saved);
    if (_alerts) await deps.device.requestNotifications();
    if (edit == null) {
      await deps.ledger.addBudget(
        amount: amount,
        period: _period,
        categoryId: category,
        from: _from,
        to: _to,
        carry: _carry,
        alerts: _alerts,
        onPayday: _onPayday,
      );
    } else {
      await deps.ledger.updateBudget(
        edit!.id,
        amount: amount,
        period: _period,
        categoryId: category,
        from: _from,
        to: _to,
        carry: _carry,
        alerts: _alerts,
        onPayday: _onPayday,
      );
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr(edit == null ? tr('New budget') : tr('Edit budget')),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(
        key: const Key('budget-amount'),
        label: tr('Limit'),
        controller: _amount,
        number: true,
      ),
      SectionLabel(tr('For')),
      Choices<String>(
        options: [
          ('', tr('Everything')),
          for (final c in _categories) (c.id, c.name),
        ],
        value: _category,
        onChanged: (c) => setState(() => _category = c),
      ),
      SectionLabel(tr('Repeats')),
      Choices<BudgetPeriod>(
        options: [for (final p in BudgetPeriod.values) (p, tr(p.label))],
        value: _period,
        onChanged: (p) => setState(() => _period = p),
      ),
      if (_period == BudgetPeriod.custom) ...[
        const SizedBox(height: 8),
        Panel(
          children: [
            ItemRow(
              title: tr('From'),
              value: shortDay(dayOf(_from)),
              onTap: () => _pick(true),
            ),
            ItemRow(
              title: tr('To'),
              value: shortDay(dayOf(_to)),
              onTap: () => _pick(false),
            ),
          ],
        ),
      ],
      const SizedBox(height: 8),
      if (_period != BudgetPeriod.custom)
        CueSwitch(
          title: Text(tr('Carry over what is left')),
          value: _carry,
          onChanged: (v) => setState(() => _carry = v),
        ),
      CueSwitch(
        title: Text(tr('Tell me at 80% and 100%')),
        subtitle: Text(tr('A notification with no amounts')),
        value: _alerts,
        onChanged: (v) => setState(() => _alerts = v),
      ),
      if (_period == BudgetPeriod.month)
        CueSwitch(
          title: Text(tr('Start on payday')),
          value: _onPayday,
          onChanged: (v) => setState(() => _onPayday = v),
        ),
      if (edit != null) ...[
        const SizedBox(height: 16),
        BigButton(
          tr('Remove budget'),
          quiet: true,
          onPressed: () async {
            Navigator.of(context)
              ..pop()
              ..pop();
            await widget.deps.ledger.removeBudget(edit!.id);
            cues.play(Cue.weighty);
          },
        ),
      ],
    ],
  );
}
