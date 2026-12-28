import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/money.dart';

class HomeData {
  const HomeData(this.today, this.month, this.owed, this.recent);

  final Money today, month, owed;
  final List<TxnView> recent;

  static Future<HomeData> load(Deps deps) async {
    final ledger = deps.ledger;
    final (from, to) = monthRange(ledger.clock());
    return HomeData(
      await ledger.spent(ledger.today, ledger.today),
      await ledger.spent(from, to),
      (await ledger.people()).fold<Money>(
        Money.zero,
        (s, p) => p.balance.isNegative ? s : s + p.balance,
      ),
      await ledger.txns(limit: 5),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<HomeData>(
    key: const Key('screen-home'),
    on: deps.ledger,
    load: () => HomeData.load(deps),
    builder: (context, data) {
      final now = deps.ledger.clock();
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const TabTitle('Today'),
          Figure(
            caption: 'Spent today',
            value: deps.money(data.today),
            note: '${deps.money(data.month)} in ${monthNames[now.month - 1]}',
            hero: true,
          ),
          if (data.owed.minor > 0) ...[
            const SizedBox(height: 12),
            Panel(
              children: [
                ItemRow(title: 'Owed to you', value: deps.money(data.owed)),
              ],
            ),
          ],
          const SectionLabel('Recent'),
          if (data.recent.isEmpty)
            const Panel(
              padding: EdgeInsets.all(20),
              children: [
                Text('No expenses yet'),
                Text('Tap + and log the last thing you bought.'),
              ],
            )
          else
            Panel(
              children: [
                for (final t in data.recent) TxnTile(deps, t, showDay: true),
              ],
            ),
        ],
      );
    },
  );
}
