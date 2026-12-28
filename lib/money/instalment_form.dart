import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/cards.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/loan.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';

/// A yearly rate typed as `9.5`, in hundredths of a percent.
int? parseRate(String text) =>
    text.trim().isEmpty ? 0 : Money.tryParse(text)?.minor;

class InstalmentForm extends StatefulWidget {
  const InstalmentForm({super.key, required this.deps, required this.cardId});

  final Deps deps;
  final String cardId;

  @override
  State<InstalmentForm> createState() => _InstalmentFormState();
}

class _InstalmentFormState extends State<InstalmentForm> {
  final _months = TextEditingController(text: '12');
  final _rate = TextEditingController(text: '0');
  final _fee = TextEditingController();
  List<TxnView> _purchases = [];
  TxnView? _purchase;

  @override
  void initState() {
    super.initState();
    widget.deps.ledger
        .txns(accountId: widget.cardId, kind: TxnKind.expense, limit: 15)
        .then((t) {
          if (mounted) setState(() => _purchases = t);
        });
  }

  @override
  void dispose() {
    _months.dispose();
    _rate.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final months = int.tryParse(_months.text);
    final rate = parseRate(_rate.text);
    final fee = Money.tryParse(_fee.text.isEmpty ? '0' : _fee.text);
    final t = _purchase;
    if (t == null ||
        months == null ||
        months < 2 ||
        months > 120 ||
        rate == null ||
        fee == null) {
      return refuse(
        ScaffoldMessenger.of(context),
        tr('Choose a purchase and between 2 and 120 months'),
      );
    }
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    final day = (await ledger.cardStatus(widget.cardId)).statementDay?.day;
    await ledger.addInstalment(
      widget.cardId,
      txnId: t.id,
      name: t.label,
      total: t.amount,
      months: months,
      rateBp: rate,
      fee: fee,
      // The first part is on the statement after the purchase.
      firstStatement: firstOnAfter(parseDay(t.day), day ?? t.at.day),
    );
    cues.play(Cue.saved);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Instalment plan'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      SectionLabel(tr('Purchase')),
      if (_purchases.isEmpty) Text(tr('Nothing has been bought on this card.')),
      Panel(
        children: [
          for (final t in _purchases)
            ItemRow(
              title: t.label,
              subtitle: shortDay(t.day),
              value: widget.deps.money(t.amount),
              icon: t.id == _purchase?.id ? Icons.check : null,
              onTap: () => setState(() => _purchase = t),
            ),
        ],
      ),
      Field(label: tr('Months'), controller: _months, number: true),
      Field(
        label: tr('Yearly interest % (0 for no-cost)'),
        controller: _rate,
        number: true,
      ),
      Field(
        label: tr('Processing fee (optional)'),
        controller: _fee,
        number: true,
      ),
    ],
  );
}
