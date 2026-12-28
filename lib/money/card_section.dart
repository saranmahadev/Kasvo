import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/cards.dart';
import '../data/ledger.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'instalment_form.dart';

/// What a card's account screen adds: the statement, limit and plans.
class CardSection extends StatelessWidget {
  const CardSection({super.key, required this.deps, required this.account});

  final Deps deps;
  final AccountView account;

  @override
  Widget build(BuildContext context) => Watch<CardStatus>(
    on: deps.ledger,
    load: () => deps.ledger.cardStatus(account.id),
    builder: (context, c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Figure(
          caption: tr(
            c.statementDay == null ? tr('You owe') : tr('Statement due'),
          ),
          value: deps.money(c.due),
          note: c.dueDay == null
              ? null
              : trf('By {date}', {'date': shortDay(dayOf(c.dueDay!))}),
          hero: true,
        ),
        if (c.due.minor > 0) ...[
          const SizedBox(height: 8),
          BigButton(
            tr('Pay statement'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) =>
                  _PaySheet(deps: deps, card: account.id, due: c.due),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (c.limit != null) ...[
          LinearProgressIndicator(
            value: (c.used.minor / c.limit!.minor).clamp(0, 1).toDouble(),
            color: context.tokens.link,
            backgroundColor: context.tokens.hairline,
            minHeight: 8,
            semanticsLabel: tr('Limit used'),
          ),
          const SizedBox(height: 8),
        ],
        Panel(
          children: [
            ItemRow(title: tr('Owed in all'), value: deps.money(c.used)),
            if (c.available != null)
              ItemRow(title: tr('Available'), value: deps.money(c.available!)),
            if (c.statementDay != null)
              ItemRow(
                title: tr('Spent since statement'),
                value: deps.money(c.spentSince),
              ),
          ],
        ),
        SectionLabel(tr('Instalment plans')),
        if (c.plans.isNotEmpty)
          Panel(
            children: [
              for (final p in c.plans)
                ItemRow(
                  title: p.name,
                  subtitle: trf('{billed} of {months} billed · {each} each', {
                    'billed': p.billed,
                    'months': p.months,
                    'each': deps.money(p.monthly),
                  }),
                  value: deps.money(p.unbilled),
                  onTap: () => _remove(context, p),
                ),
            ],
          ),
        const SizedBox(height: 8),
        BigButton(
          tr('Spread a purchase'),
          quiet: true,
          onPressed: () =>
              push(context, InstalmentForm(deps: deps, cardId: account.id)),
        ),
      ],
    ),
  );

  Future<void> _remove(BuildContext context, PlanView p) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(trf('Remove the plan for {name}?', {'name': p.name})),
        content: Text(tr('The purchase stays. All of it becomes due.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Keep')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Remove')),
          ),
        ],
      ),
    );
    if (yes == true) {
      cues.play(Cue.weighty);
      await deps.ledger.removeInstalment(p.id);
    }
  }
}

class _PaySheet extends StatefulWidget {
  const _PaySheet({required this.deps, required this.card, required this.due});

  final Deps deps;
  final String card;
  final Money due;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  late final _amount = TextEditingController(text: widget.due.plain);
  List<AccountView> _accounts = [];
  String? _from;

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.accounts(homeOnly: true).then((all) {
      if (!mounted) return;
      setState(() {
        _accounts = [
          for (final a in all)
            if (a.type != AccountType.card) a,
        ];
        _from = _accounts.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final amount = Money.tryParse(_amount.text);
    final from = _from;
    if (amount == null || amount.minor <= 0 || from == null) return;
    Navigator.of(context).pop();
    await widget.deps.ledger.payCard(widget.card, from, amount);
    cues.play(Cue.cleared);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(label: tr('Amount'), controller: _amount, number: true),
        SectionLabel(tr('Paid from')),
        Choices<String>(
          options: [for (final a in _accounts) (a.id, a.name)],
          value: _from,
          onChanged: (a) => setState(() => _from = a),
        ),
        const SizedBox(height: 12),
        BigButton(tr('Pay'), key: const Key('pay-confirm'), onPressed: _pay),
      ],
    ),
  );
}
