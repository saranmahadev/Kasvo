import '../domain/day.dart';
import 'budgets.dart';
import 'ledger.dart';
import 'wealth.dart';

class Milestone {
  const Milestone(this.id, this.title, this.hint, this.done);

  final String id, title, hint;
  final bool done;
}

extension Milestones on Ledger {
  /// The longest run of days that each have an entry.
  Future<int> _longestRun() async {
    final rows = await db
        .customSelect(
          'SELECT DISTINCT local_day FROM txn WHERE deleted_at IS NULL '
          'ORDER BY local_day',
        )
        .get();
    var best = 0, run = 0;
    DateTime? last;
    for (final r in rows) {
      final d = parseDay(r.read<String>('local_day'));
      run = last != null && DateTime(last.year, last.month, last.day + 1) == d
          ? run + 1
          : 1;
      last = d;
      if (run > best) best = run;
    }
    return best;
  }

  /// Worked out from what is stored; habits only, never amounts spent.
  Future<List<Milestone>> milestones() async {
    final run = await _longestRun();
    final count =
        (await db
                .customSelect(
                  'SELECT COUNT(*) AS n FROM txn WHERE deleted_at IS NULL',
                )
                .getSingle())
            .read<int>('n');
    return [
      Milestone('first', 'First entry', 'Record one thing', count > 0),
      Milestone('week', 'A week of notes', 'Entries 7 days running', run >= 7),
      Milestone(
        'month',
        'A month of notes',
        'Entries 30 days running',
        run >= 30,
      ),
      Milestone('hundred', 'A hundred entries', 'Keep going', count >= 100),
      Milestone(
        'plan',
        'A plan for money',
        'Set a budget',
        (await budgets()).isNotEmpty,
      ),
      Milestone(
        'goal',
        'Goal reached',
        'Fill a savings goal',
        // A converted set-aside was never saved up for.
        (await goals()).any(
          (g) => !g.id.startsWith('aside-') && g.saved.compareTo(g.target) >= 0,
        ),
      ),
      Milestone(
        'safe',
        'Safely backed up',
        'Save a backup file',
        await setting('backup.last') != null,
      ),
    ];
  }

  /// The first milestone reached and not yet shown.
  Future<Milestone?> newMilestone() async {
    if (await setting('milestones') == 'off') return null;
    final seen = (await setting('milestones.seen') ?? '').split(',').toSet();
    for (final m in await milestones()) {
      if (m.done && !seen.contains(m.id)) return m;
    }
    return null;
  }

  Future<void> seeMilestone(String id) async {
    final seen = await setting('milestones.seen') ?? '';
    await setSetting('milestones.seen', seen.isEmpty ? id : '$seen,$id');
    await changed();
  }
}
