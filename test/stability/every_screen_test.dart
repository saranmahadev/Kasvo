// Every screen, empty and filled, on a small phone: nothing overflows or
// throws, in either language and theme, with large text.
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/awards/award_screen.dart';
import 'package:kasvo/awards/awards_screen.dart';
import 'package:kasvo/awards/shelf_screen.dart';
import 'package:kasvo/domain/awards.dart';
import 'package:kasvo/habit/streak_screen.dart';
import 'package:kasvo/activity/activity_screen.dart';
import 'package:kasvo/app/deps.dart';
import 'package:kasvo/daily/inbox_screen.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/entry/quick_add.dart';
import 'package:kasvo/entry/txn_form.dart';
import 'package:kasvo/home/home_screen.dart';
import 'package:kasvo/home/safe_screen.dart';
import 'package:kasvo/money/account_form.dart';
import 'package:kasvo/money/bills_screen.dart';
import 'package:kasvo/money/budgets_screen.dart';
import 'package:kasvo/money/categories_screen.dart';
import 'package:kasvo/money/goal_form.dart';
import 'package:kasvo/money/goals_screen.dart';
import 'package:kasvo/money/loans_screen.dart';
import 'package:kasvo/money/money_screen.dart';
import 'package:kasvo/money/worth_screen.dart';
import 'package:kasvo/reports/pdf_screen.dart';
import 'package:kasvo/reports/period_picker.dart';
import 'package:kasvo/data/reports.dart';
import 'package:kasvo/reports/calendar_screen.dart';
import 'package:kasvo/reports/group_screen.dart';
import 'package:kasvo/reports/reports_screen.dart';
import 'package:kasvo/reports/trends_screen.dart';
import 'package:kasvo/settings/export_screen.dart';
import 'package:kasvo/settings/extras_screen.dart';
import 'package:kasvo/settings/feedback_screen.dart';
import 'package:kasvo/settings/import_screen.dart';
import 'package:kasvo/settings/reminders_screen.dart';
import 'package:kasvo/settings/security_screen.dart';
import 'package:kasvo/profile/backgrounds_screen.dart';
import 'package:kasvo/profile/edit_profile.dart';
import 'package:kasvo/profile/profile_screen.dart';
import 'package:kasvo/data/profile.dart';
import 'package:kasvo/setup/sample.dart';
import 'package:kasvo/shared/shared_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

final screens = <String, Widget Function(Deps)>{
  'home': (d) => Scaffold(body: HomeScreen(deps: d)),
  'activity': (d) => Scaffold(body: ActivityScreen(deps: d)),
  'shared': (d) => Scaffold(body: SharedScreen(deps: d)),
  'money': (d) => Scaffold(body: MoneyScreen(deps: d)),
  'quick add': (d) => QuickAdd(deps: d),
  'income': (d) => TxnForm(deps: d, kind: TxnKind.income),
  'transfer': (d) => TxnForm(deps: d, kind: TxnKind.transfer),
  'safe to spend': (d) => SafeToSpendScreen(deps: d),
  'payday': (d) => PaydayScreen(deps: d),
  'inbox': (d) => InboxScreen(deps: d),
  'account form': (d) => AccountForm(deps: d),
  'hidden accounts': (d) => HiddenAccountsScreen(deps: d),
  'bills': (d) => BillsScreen(deps: d),
  'bill form': (d) => BillForm(deps: d),
  'budgets': (d) => BudgetsScreen(deps: d),
  'budget form': (d) => BudgetForm(deps: d),
  'categories': (d) => CategoriesScreen(deps: d),
  'goals': (d) => GoalsScreen(deps: d),
  'goal form': (d) => GoalForm(deps: d),
  'loans': (d) => LoansScreen(deps: d),
  'loan form': (d) => LoanForm(deps: d),
  'net worth': (d) => NetWorthScreen(deps: d),
  'reports': (d) => ReportsScreen(deps: d),
  'calendar': (d) => CalendarScreen(deps: d),
  'trends': (d) => TrendsScreen(deps: d),
  'streak': (d) => StreakScreen(deps: d),
  'awards': (d) => AwardsScreen(deps: d),
  'award': (d) => AwardScreen(deps: d, award: awards.first, day: '2026-01-12'),
  'year shelf': (d) => ShelfScreen(deps: d),
  'category page': (d) => GroupScreen(
    deps: d,
    by: GroupBy.category,
    name: 'Food',
    period: ReportPeriod.of(Span.month, d.ledger.clock()),
  ),
  'pdf': (d) =>
      PdfScreen(deps: d, period: ReportPeriod.of(Span.month, testNow)),
  'profile': (d) => ProfileScreen(deps: d),
  'edit profile': (d) => EditProfileScreen(deps: d, me: const Profile()),
  'backgrounds': (d) => BackgroundsScreen(deps: d),
  'export': (d) => ExportScreen(deps: d),
  'extras': (d) => ExtrasScreen(deps: d),
  'feedback': (d) => FeedbackScreen(deps: d),
  'import': (d) => ImportScreen(deps: d),
  'reminders': (d) => RemindersScreen(deps: d),
  'security': (d) => SecurityScreen(deps: d),
};

void main() {
  for (final (language, theme, scale, filled) in [
    ('en', ThemeMode.light, 1.0, false),
    ('en', ThemeMode.dark, 1.6, true),
    ('ta', ThemeMode.light, 1.0, true),
    ('ta', ThemeMode.dark, 1.6, false),
  ]) {
    testWidgets(
      'every screen: $language ${theme.name} ×$scale ${filled ? 'full' : 'empty'}',
      (t) async {
        final h = Harness();
        await h.ledger.seedDefaults();
        if (filled) {
          await loadSample(h.ledger);
          final bank = (await h.ledger.accounts()).first.id;
          await h.ledger.addTxn(
            TxnDraft.expense(
              const Money(99999999999),
              bank,
              title: 'A very long title that someone typed without thinking',
            ),
          );
        }
        await h.start(t);
        await h.deps.setLanguage(language);
        await h.deps.setThemeMode(theme);
        t.view.physicalSize = const Size(1080, 1920);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpAndSettle();
        final broken = <String>[];
        final report = FlutterError.onError;
        String at = '';
        FlutterError.onError = (e) =>
            broken.add('$at: ${e.exceptionAsString().split('\n').first}');
        for (final MapEntry(key: name, value: build) in screens.entries) {
          at = name;
          final navigator = t.state<NavigatorState>(
            find.byType(Navigator).first,
          );
          navigator.push(MaterialPageRoute(builder: (_) => build(h.deps)));
          await t.pumpAndSettle();
          // To the bottom, so lists build everything.
          for (var i = 0; i < 6; i++) {
            final lists = find.byType(Scrollable).hitTestable();
            if (lists.evaluate().isEmpty) break;
            await t.drag(
              lists.first,
              const Offset(0, -500),
              warnIfMissed: false,
            );
            await t.pumpAndSettle();
          }
          navigator.pop();
          await t.pumpAndSettle();
        }
        FlutterError.onError = report;
        expect(broken.toSet(), isEmpty);
        await h.deps.setLanguage('en');
        await t.pumpAndSettle();
      },
    );
  }
}
