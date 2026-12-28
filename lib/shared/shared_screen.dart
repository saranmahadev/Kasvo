import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import 'person_screen.dart';

class SharedScreen extends StatelessWidget {
  const SharedScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<PersonView>>(
    key: const Key('screen-shared'),
    on: deps.ledger,
    load: deps.ledger.people,
    builder: (context, people) {
      var owedToYou = Money.zero, youOwe = Money.zero;
      for (final p in people) {
        if (p.balance.isNegative) {
          youOwe += -p.balance;
        } else {
          owedToYou += p.balance;
        }
      }
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TabTitle(tr('Shared')),
          Figure(
            caption: tr('Owed to you'),
            value: deps.money(owedToYou),
            note: trf('You owe {money}', {'money': deps.money(youOwe)}),
          ),
          SectionLabel(tr('People')),
          if (people.isEmpty)
            Text(tr('Nobody owes anybody yet. Split an expense to start.'))
          else
            Panel(
              children: [
                for (final p in people)
                  ItemRow(
                    title: p.name,
                    subtitle: p.balance.minor == 0
                        ? tr('Settled up')
                        : p.balance.isNegative
                        ? tr('You owe')
                        : tr('Owes you'),
                    icon: Icons.person_outline,
                    value: deps.money(
                      p.balance.isNegative ? -p.balance : p.balance,
                    ),
                    onTap: () =>
                        push(context, PersonScreen(deps: deps, id: p.id)),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          BigButton(
            tr('Add person'),
            quiet: true,
            onPressed: () => askPerson(context, deps),
          ),
        ],
      );
    },
  );
}
