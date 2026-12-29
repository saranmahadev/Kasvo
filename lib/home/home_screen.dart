import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../daily/inbox_screen.dart';
import '../daily/review_screen.dart';
import '../data/books.dart';
import '../data/budgets.dart';
import '../data/insights.dart';
import '../data/ledger.dart';
import '../data/loans.dart';
import '../data/milestones.dart';
import '../data/plan.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../money/account_form.dart';
import '../entry/txn_form.dart';
import '../settings/settings_screen.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/season.dart' as season;
import '../l10n/tr.dart';
import '../money/goals_screen.dart';
import '../money/bills_screen.dart';
import '../money/budgets_screen.dart';
import '../money/loans_screen.dart';
import 'safe_screen.dart';

class HomeData {
  const HomeData({
    required this.plan,
    required this.today,
    required this.month,
    required this.owed,
    required this.due,
    required this.recent,
    required this.sample,
    required this.noMoney,
    required this.pending,
    required this.near,
    required this.loansDue,
    this.milestone,
    this.greeting,
  });

  final Milestone? milestone;
  final String? greeting;

  final List<LoanView> loansDue;

  final List<BudgetView> near;

  final int pending;

  final bool sample;

  final bool noMoney;

  final Plan plan;
  final Money today, month, owed;

  /// Bills due within a week, overdue ones included.
  final List<BillView> due;
  final List<TxnView> recent;

  static Future<Milestone?> _milestone(Ledger ledger) async {
    final m = await ledger.newMilestone();
    if (m != null &&
        const {'first', 'week', 'month', 'hundred'}.contains(m.id)) {
      await cues.rewardOnce(ledger, 'milestone.${m.id}');
    }
    return m;
  }

  static Future<HomeData> load(Deps deps) async {
    final ledger = deps.ledger;
    final now = ledger.clock();
    final (from, to) = monthRange(now);
    final soon = dayOf(DateTime(now.year, now.month, now.day + 7));
    return HomeData(
      plan: await ledger.plan(),
      today: await ledger.spent(ledger.today, ledger.today),
      month: await ledger.spent(from, to),
      owed: (await ledger.people()).fold<Money>(
        Money.zero,
        (s, p) => p.balance.isNegative ? s : s + p.balance,
      ),
      due: [
        for (final b in await ledger.bills())
          if (b.due.compareTo(soon) <= 0) b,
      ],
      recent: await ledger.txns(limit: 5),
      sample: await ledger.setting('sample') == 'yes',
      // Balances left blank and no income: there is nothing to divide yet.
      noMoney:
          (await ledger.accounts(loans: true))
              .every((a) => a.opening.minor == 0) &&
          (await ledger.txns(kind: TxnKind.income, limit: 1)).isEmpty,
      milestone: await _milestone(ledger),
      greeting: await deps.main.setting('seasonal') == 'off'
          ? null
          : season.greeting(now),
      pending: (await ledger.inbox()).count,
      loansDue: [
        for (final l in await ledger.loans())
          if (l.left.minor > 0 && l.nextDue.compareTo(soon) <= 0) l,
      ],
      near: [
        for (final b in await ledger.budgets())
          if (b.percent >= 80) b,
      ],
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.deps});

  final Deps deps;

  Future<void> _erase(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Erase the sample data?')),
        content: Text(tr('Everything in the app is removed.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Keep')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Erase')),
          ),
        ],
      ),
    );
    if (yes == true) await deps.erase();
  }

  @override
  Widget build(BuildContext context) => Watch<HomeData>(
    key: const Key('screen-home'),
    on: deps.ledger,
    load: () => HomeData.load(deps),
    builder: (context, data) {
      final now = deps.ledger.clock();
      final r = data.plan.result;
      final over = r.leftToday.isNegative;
      final rest = r.days - 1;
      // What each later day gets after today's overspend.
      final later = rest == 0 || r.free.isNegative
          ? Money.zero
          : Money(r.free.minor ~/ rest ~/ 100 * 100);
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (deps.bookId.isNotEmpty)
            FutureBuilder(
              future: deps.books(),
              builder: (context, books) => Text(
                books.data
                        ?.where((b) => b.id == deps.bookId)
                        .firstOrNull
                        ?.name ??
                    '',
                style: TextStyle(color: context.tokens.inkMuted),
              ),
            ),
          TabTitle(
            tr('Today'),
            trailing: IconButton(
              key: const Key('settings'),
              tooltip: tr('Settings'),
              onPressed: () => push(context, SettingsScreen(deps: deps)),
              icon: const Icon(Icons.settings_outlined),
            ),
          ),
          if (data.greeting != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.celebration_outlined, color: context.tokens.link),
                  const SizedBox(width: 8),
                  Text(tr(data.greeting!)),
                ],
              ),
            ),
          if (data.milestone case final m?) ...[
            Panel(
              color: context.tokens.tint,
              padding: const EdgeInsets.all(12),
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events, color: context.tokens.link),
                    const SizedBox(width: 8),
                    Expanded(child: Text(tr(m.title))),
                    TextButton(
                      key: const Key('milestone-ok'),
                      onPressed: () => deps.ledger.seeMilestone(m.id),
                      child: Text(tr('Nice')),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (data.sample) ...[
            Panel(
              color: context.tokens.tint,
              padding: const EdgeInsets.all(12),
              children: [
                Text(tr('You are looking at sample data.')),
                TextButton(
                  onPressed: () => _erase(context),
                  child: Text(tr('Erase and set up')),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (data.noMoney)
            Panel(
              key: const Key('add-money'),
              color: context.tokens.tint,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  tr('Add your money to see what you can spend today'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(tr('Enter your salary, or what your account holds now.')),
                const SizedBox(height: 12),
                BigButton(
                  tr('Add income'),
                  onPressed: () =>
                      push(context, TxnForm(deps: deps, kind: TxnKind.income)),
                ),
                TextButton(
                  onPressed: () => push(context, AccountForm(deps: deps)),
                  child: Text(tr('Add account')),
                ),
              ],
            ),
          if (data.noMoney) const SizedBox(height: 12),
          if (!data.noMoney)
            Figure(
              caption: over ? tr('Over today by') : tr('Left to spend today'),
              value: deps.money(over ? -r.leftToday : r.leftToday),
              note: r.free.isNegative
                  ? trf('Short by {money} before payday', {
                      'money': deps.money(-r.free),
                    })
                  : over
                  ? trf(
                      '{money} a day for the next {rest} days keeps you on track',
                      {'money': deps.money(later), 'rest': rest},
                    )
                  : trf('{money} a day until {dayOf}', {
                      'money': deps.money(r.daily),
                      'dayOf': shortDay(dayOf(data.plan.payday)),
                    }),
              hero: true,
            ),
          if (over && data.plan.setAside.minor > 0)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => push(context, GoalsScreen(deps: deps)),
                child: Text(tr('Use money from a goal')),
              ),
            ),
          if (!data.noMoney)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => push(context, SafeToSpendScreen(deps: deps)),
                child: Text(tr('See how')),
              ),
            ),
          Panel(
            children: [
              ItemRow(title: tr('Spent today'), value: deps.money(data.today)),
              ItemRow(
                title: trf('Spent in {month}', {
                  'month': tr(monthNames[now.month - 1]),
                }),
                value: deps.money(data.month),
              ),
              if (data.owed.minor > 0)
                ItemRow(title: tr('Owed to you'), value: deps.money(data.owed)),
            ],
          ),
          if (data.due.isNotEmpty) ...[
            SectionLabel(tr('Needs you')),
            Panel(
              children: [
                for (final b in data.due)
                  ItemRow(
                    title: '${b.name} · ${deps.money(b.amount)}',
                    subtitle: b.due.compareTo(deps.ledger.today) < 0
                        ? trf('Overdue since {shortDay}', {
                            'shortDay': shortDay(b.due),
                          })
                        : trf('Due {shortDay}', {'shortDay': shortDay(b.due)}),
                    trailing: FilledButton.tonal(
                      onPressed: () => quickPay(context, deps, b),
                      child: Text(doneWord(b.kind)),
                    ),
                  ),
              ],
            ),
          ],
          if (data.loansDue.isNotEmpty) ...[
            const SizedBox(height: 12),
            Panel(
              children: [for (final l in data.loansDue) LoanDueRow(deps, l)],
            ),
          ],
          if (data.near.isNotEmpty) ...[
            SectionLabel(tr('Budgets near the limit')),
            for (final b in data.near) BudgetMeter(deps, b),
          ],
          const SizedBox(height: 12),
          Panel(
            children: [
              if (data.pending > 0)
                ItemRow(
                  title: trf('To review ({pending})', {
                    'pending': data.pending,
                  }),
                  icon: Icons.inbox_outlined,
                  onTap: () => push(context, InboxScreen(deps: deps)),
                ),
              ItemRow(
                title: tr('Month review'),
                icon: Icons.insights_outlined,
                onTap: () => push(context, ReviewScreen(deps: deps)),
              ),
            ],
          ),
          SectionLabel(tr('Recent')),
          if (data.recent.isEmpty)
            Panel(
              padding: EdgeInsets.all(20),
              children: [
                Text(tr('No expenses yet')),
                Text(tr('Tap + and log the last thing you bought.')),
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
