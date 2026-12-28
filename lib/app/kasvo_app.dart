import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../data/budgets.dart';
import '../data/cards.dart';
import '../data/insights.dart';
import '../data/ledger.dart';
import '../data/widget_snapshot.dart';
import '../design/theme.dart';
import '../design/widgets.dart';
import '../lock/lock_screen.dart';
import '../setup/onboarding.dart';
import '../shell/app_shell.dart';
import 'deps.dart';

class KasvoApp extends StatefulWidget {
  const KasvoApp({super.key, required this.deps});

  final Deps deps;

  @override
  State<KasvoApp> createState() => _KasvoAppState();
}

class _KasvoAppState extends State<KasvoApp> {
  late bool _locked = widget.deps.lockOn;
  late final AppLifecycleListener _lifecycle;
  DateTime? _leftAt;
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  Deps get deps => widget.deps;
  late Ledger _watched = deps.ledger;

  void _switched() {
    _watched.removeListener(_remind);
    _watched = deps.ledger..addListener(_remind);
    _remind();
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _changed);
    _watched.addListener(_remind);
    deps.book.addListener(_switched);
    deps.languageCode.addListener(_switched);
    _remind();
  }

  Future<void> _working = Future.value();

  /// One at a time, so no alert is told twice.
  void _remind() => _working = _working.then((_) => _tell());

  Future<void> _tell() async {
    try {
      await deps.ledger.postInterest();
      await deps.device.updateWidgets(await widgetSnapshot(deps));
      await deps.device.scheduleReminders(await deps.ledger.reminders());
      for (final a in await deps.ledger.takeBudgetAlerts()) {
        await deps.device.notify(a.id, a.title, a.body);
      }
    } on Exception catch (_) {
      // A reminder that cannot be set must not stop the app.
    }
  }

  void _changed(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _leftAt = deps.ledger.clock();
    } else if (state == AppLifecycleState.resumed && _leftAt != null) {
      final away = deps.ledger.clock().difference(_leftAt!).inSeconds;
      _leftAt = null;
      // Decided without waiting, so nothing is seen before the lock.
      if (deps.lockOn && away >= deps.lockAfter) {
        _messenger.currentState?.removeCurrentSnackBar();
        setState(() => _locked = true);
      }
    }
  }

  @override
  void dispose() {
    _watched.removeListener(_remind);
    deps.book.removeListener(_switched);
    deps.languageCode.removeListener(_switched);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: deps.themeMode,
    builder: (context, mode, _) => _app(mode),
  );

  Widget _app(ThemeMode mode) => MaterialApp(
    // Another book starts from its own Home.
    key: ValueKey('book-${deps.bookId}-${deps.languageCode.value}'),
    locale: Locale(deps.languageCode.value),
    supportedLocales: const [Locale('en'), Locale('ta')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    title: tr('Kasvo'),
    scaffoldMessengerKey: _messenger,
    debugShowCheckedModeBanner: false,
    theme: kasvoTheme(Brightness.light),
    darkTheme: kasvoTheme(Brightness.dark),
    themeMode: mode,
    // Kept alive underneath, so unlocking returns to the same screen.
    builder: (context, child) => Stack(
      children: [
        Offstage(offstage: _locked, child: child),
        if (_locked)
          LockScreen(
            deps: deps,
            onUnlocked: () => setState(() => _locked = false),
          ),
      ],
    ),
    home: Watch<bool>(
      on: deps.ledger,
      load: () async => await deps.ledger.setting('setup.done') == 'yes',
      builder: (context, done) =>
          done ? AppShell(deps: deps) : Onboarding(deps: deps),
    ),
  );
}
