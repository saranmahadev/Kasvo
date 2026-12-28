import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/currencies.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../l10n/tr.dart';

class CurrenciesScreen extends StatefulWidget {
  const CurrenciesScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<CurrenciesScreen> createState() => _CurrenciesScreenState();
}

class _CurrenciesScreenState extends State<CurrenciesScreen> {
  final _rate = TextEditingController();
  String? _code;

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final micros = parseMicros(_rate.text);
    final code = _code;
    if (code == null || micros == null) {
      return refuse(
        ScaffoldMessenger.of(context),
        tr('Choose a currency and enter a rate'),
      );
    }
    _rate.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    await widget.deps.ledger.setRate(code, micros);
    cues.play(Cue.saved);
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return Watch<List<RateView>>(
      on: deps.ledger,
      load: deps.ledger.rates,
      builder: (context, rates) => SubPage(
        title: tr('Currencies'),
        children: [
          Panel(
            children: [
              ItemRow(title: tr('Home currency'), value: deps.currency),
            ],
          ),
          if (rates.isNotEmpty) ...[
            SectionLabel(tr('Rates you set')),
            Panel(
              children: [
                for (final r in rates)
                  ItemRow(
                    title: '1 ${r.code} = ${r.text} ${deps.currency}',
                    subtitle: trf(
                      r.isOld(deps.ledger.clock())
                          ? tr('Typed {date}, over 30 days old')
                          : tr('Typed {date}'),
                      {'date': shortDay(r.day)},
                    ),
                    valueColor: context.tokens.warn,
                    onTap: () => setState(() {
                      _code = r.code;
                      _rate.text = r.text;
                    }),
                  ),
              ],
            ),
          ],
          SectionLabel(tr('Add or change a rate')),
          Choices<String>(
            options: [
              for (final c in currencyCodes)
                if (c != deps.currency) (c, c),
            ],
            value: _code,
            onChanged: (c) => setState(() => _code = c),
          ),
          Field(
            key: const Key('rate'),
            label: trf('One unit is worth, in {currency}', {
              'currency': deps.currency,
            }),
            controller: _rate,
            number: true,
          ),
          const SizedBox(height: 8),
          BigButton(tr('Save rate'), onPressed: _save),
          const SizedBox(height: 12),
          Text(
            tr(
              'Kasvo has no internet, so rates come from you. Each entry keeps '
              'the value of its day.',
            ),
          ),
        ],
      ),
    );
  }
}
