import 'package:material_ui/material_ui.dart';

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
          const TabTitle('Shared'),
          Figure(
            caption: 'Owed to you',
            value: deps.money(owedToYou),
            note: 'You owe ${deps.money(youOwe)}',
          ),
          const SectionLabel('People'),
          if (people.isEmpty)
            const Text('Nobody owes anybody yet. Split an expense to start.')
          else
            Panel(
              children: [
                for (final p in people)
                  ItemRow(
                    title: p.name,
                    subtitle: p.balance.minor == 0
                        ? 'Settled up'
                        : p.balance.isNegative
                        ? 'You owe'
                        : 'Owes you',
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
            'Add person',
            quiet: true,
            onPressed: () => askPerson(context, deps),
          ),
        ],
      );
    },
  );
}
