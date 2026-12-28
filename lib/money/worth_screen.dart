import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../data/wealth.dart';
import '../design/charts.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'instalment_form.dart' show parseRate;

class NetWorthScreen extends StatelessWidget {
  const NetWorthScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<NetWorth>(
    on: deps.ledger,
    load: deps.ledger.netWorth,
    builder: (context, n) {
      Widget line(String name, Money amount, {bool owed = false}) =>
          ItemRow(title: tr(name), value: deps.money(owed ? -amount : amount));
      return SubPage(
        title: tr('Net worth'),
        children: [
          Figure(caption: tr('Today'), value: deps.money(n.total), hero: true),
          const SizedBox(height: 12),
          if (!deps.hideAmounts)
            Panel(
              padding: const EdgeInsets.all(16),
              children: [
                BarChart(
                  values: [for (final (_, m) in n.history) m.minor],
                  labels: [
                    for (final (d, _) in n.history)
                      tr(monthNames[d.month - 1]).characters.take(3).string,
                  ],
                  semantics: [
                    for (final (d, m) in n.history)
                      '${tr(monthNames[d.month - 1])}: ${deps.money(m)}',
                  ].join(', '),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Panel(
            children: [
              line(tr('Bank and cash'), n.cash),
              if (n.deposits.minor != 0) line(tr('Deposits'), n.deposits),
              if (n.assets.minor != 0) line(tr('Other assets'), n.assets),
              if (n.owedToYou.minor != 0) line(tr('Owed to you'), n.owedToYou),
              if (n.youOwe.minor != 0)
                line(tr('You owe'), n.youOwe, owed: true),
              if (n.cards.minor != 0) line(tr('Cards'), n.cards, owed: true),
              if (n.loans.minor != 0) line(tr('Loans'), n.loans, owed: true),
            ],
          ),
        ],
      );
    },
  );
}

class AssetsScreen extends StatelessWidget {
  const AssetsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<AssetView>>(
    on: deps.ledger,
    load: deps.ledger.assets,
    builder: (context, assets) => SubPage(
      title: tr('Deposits and assets'),
      footer: BigButton(
        tr('Add'),
        key: const Key('add-asset'),
        onPressed: () => push(context, AssetForm(deps: deps)),
      ),
      children: [
        if (assets.isEmpty)
          Text(tr('Add fixed deposits, gold, property or vehicles.')),
        if (assets.isNotEmpty)
          Panel(
            children: [
              for (final a in assets)
                ItemRow(
                  title: a.name,
                  subtitle: a.kind == AssetKind.deposit
                      ? trf('{rate}% since {date}', {
                          'rate': Money(a.rateBp).plain,
                          'date':
                              '${shortDay(a.start!)} ${a.start!.substring(0, 4)}',
                        })
                      : a.counted
                      ? trf('Valued {date}', {'date': shortDay(a.valuedDay)})
                      : tr('Not counted in net worth'),
                  value: deps.money(a.value),
                  onTap: () => push(context, AssetForm(deps: deps, edit: a)),
                ),
            ],
          ),
      ],
    ),
  );
}

class AssetForm extends StatefulWidget {
  const AssetForm({super.key, required this.deps, this.edit});

  final Deps deps;
  final AssetView? edit;

  @override
  State<AssetForm> createState() => _AssetFormState();
}

class _AssetFormState extends State<AssetForm> {
  late final edit = widget.edit;
  late AssetKind _kind = edit?.kind ?? AssetKind.deposit;
  late final _name = TextEditingController(text: edit?.name);
  late final _value = TextEditingController(text: edit?.typed.plain);
  late final _rate = TextEditingController(
    text: edit == null ? '' : Money(edit!.rateBp).plain,
  );
  late DateTime _start = edit?.start == null
      ? widget.deps.ledger.clock()
      : parseDay(edit!.start!);
  late DateTime? _maturity = edit?.maturity == null
      ? null
      : parseDay(edit!.maturity!);
  late bool _counted = edit?.counted ?? true;
  List<AccountView> _accounts = [];

  /// '' means the money did not come from an account in Kasvo.
  String _from = '';

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.accounts(homeOnly: true).then((a) {
      if (mounted) {
        setState(
          () => _accounts = [
            for (final x in a)
              if (x.type != AccountType.card) x,
          ],
        );
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool start}) async {
    final now = widget.deps.ledger.clock();
    final day = await showDatePicker(
      context: context,
      initialDate: start
          ? _start
          : _maturity ?? DateTime(_start.year + 1, _start.month, _start.day),
      firstDate: DateTime(now.year - 30),
      lastDate: DateTime(now.year + 30),
    );
    if (day != null) setState(() => start ? _start = day : _maturity = day);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final value = Money.tryParse(_value.text);
    final rate = parseRate(_rate.text);
    if (name.isEmpty || value == null || value.minor <= 0 || rate == null) {
      return refuse(
        ScaffoldMessenger.of(context),
        tr('Enter a name and an amount'),
      );
    }
    Navigator.of(context).pop();
    await widget.deps.ledger.addAsset(
      id: edit?.id,
      name: name,
      kind: _kind,
      value: value,
      rateBp: _kind == AssetKind.deposit ? rate : 0,
      start: _start,
      maturity: _kind == AssetKind.deposit ? _maturity : null,
      counted: _counted,
      from: edit == null && _from.isNotEmpty ? _from : null,
    );
    cues.play(Cue.saved);
  }

  Future<void> _close() async {
    final ledger = widget.deps.ledger;
    final into = (await ledger.accounts(homeOnly: true)).firstOrNull?.id;
    if (into == null || !mounted) return;
    Navigator.of(context).pop();
    await ledger.closeDeposit(edit!.id, into: into);
    cues.play(Cue.cleared);
  }

  @override
  Widget build(BuildContext context) {
    final deposit = _kind == AssetKind.deposit;
    return SubPage(
      title: tr(edit == null ? tr('New asset') : tr('Edit asset')),
      footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
      children: [
        Choices<AssetKind>(
          options: [for (final k in AssetKind.values) (k, tr(k.label))],
          value: _kind,
          onChanged: (k) => setState(() => _kind = k),
        ),
        Field(label: tr('Name'), controller: _name),
        Field(
          label: tr(deposit ? tr('Amount deposited') : tr('What it is worth')),
          controller: _value,
          number: true,
        ),
        if (deposit) ...[
          Field(
            label: tr('Yearly interest %'),
            controller: _rate,
            number: true,
          ),
          const SizedBox(height: 12),
          Panel(
            children: [
              ItemRow(
                title: tr('Opened'),
                value: '${shortDay(dayOf(_start))} ${_start.year}',
                onTap: () => _pick(start: true),
              ),
              ItemRow(
                title: tr('Matures (optional)'),
                value: _maturity == null
                    ? tr('No date')
                    : '${shortDay(dayOf(_maturity!))} ${_maturity!.year}',
                onTap: () => _pick(start: false),
              ),
            ],
          ),
        ],
        CueSwitch(
          title: Text(tr('Count in net worth')),
          value: _counted,
          onChanged: (v) => setState(() => _counted = v),
        ),
        if (edit == null) ...[
          SectionLabel(tr('Take the money from')),
          Choices<String>(
            options: [
              ('', tr('None')),
              for (final a in _accounts) (a.id, a.name),
            ],
            value: _from,
            onChanged: (a) => setState(() => _from = a),
          ),
        ] else ...[
          const SizedBox(height: 16),
          if (edit!.kind == AssetKind.deposit)
            BigButton(tr('Close into account'), quiet: true, onPressed: _close),
          const SizedBox(height: 8),
          BigButton(
            tr('Remove'),
            quiet: true,
            onPressed: () async {
              Navigator.of(context).pop();
              await widget.deps.ledger.removeAsset(edit!.id);
              cues.play(Cue.weighty);
            },
          ),
        ],
      ],
    );
  }
}
