import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../activity/activity_screen.dart';
import '../app/deps.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../entry/quick_add.dart';
import '../home/home_screen.dart';
import '../money/money_screen.dart';
import '../shared/shared_screen.dart';

/// Home, Activity, add, Shared, Money, as in the design boards.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.deps});

  final Deps deps;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _launched);
    _launched();
  }

  /// Opens quick entry if a shortcut, widget or tile asked for it.
  Future<void> _launched() async {
    final action = await widget.deps.device.takeLaunchAction();
    if (mounted && action == 'add') _add();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  late final _screens = [
    HomeScreen(deps: widget.deps),
    ActivityScreen(deps: widget.deps),
    SharedScreen(deps: widget.deps),
    MoneyScreen(deps: widget.deps),
  ];

  void _add() => push(context, QuickAdd(deps: widget.deps));

  /// A side rail, and on the widest screens activity beside Home.
  Widget _wide(BuildContext context, double width) {
    final t = context.tokens;
    NavigationRailDestination to(String id, String label, IconData icon) =>
        NavigationRailDestination(
          icon: Icon(icon, key: Key('tab-$id')),
          label: Text(label),
        );
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            // Scrolls on a phone held sideways, where height is short.
            LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: NavigationRail(
                      backgroundColor: t.surface,
                      labelType: NavigationRailLabelType.all,
                      indicatorColor: t.tint,
                      leading: IconButton.filled(
                        key: const Key('add'),
                        tooltip: tr('Add expense'),
                        onPressed: _add,
                        icon: const Icon(Icons.add, size: 28),
                      ),
                      selectedIndex: _tab,
                      onDestinationSelected: (i) => setState(() => _tab = i),
                      destinations: [
                        to('home', tr('Home'), Icons.home_outlined),
                        to(
                          'activity',
                          tr('Activity'),
                          Icons.format_list_bulleted,
                        ),
                        to('shared', tr('Shared'), Icons.group_outlined),
                        to(
                          'money',
                          tr('Money'),
                          Icons.account_balance_wallet_outlined,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: Readable(child: _screens[_tab])),
            if (_tab == 0 && width >= 1100)
              SizedBox(width: 420, child: ActivityScreen(deps: widget.deps)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget item(int i, String id, String label, IconData icon) => Expanded(
      child: Semantics(
        selected: _tab == i,
        button: true,
        child: InkWell(
          key: Key('tab-$id'),
          onTap: () => setState(() => _tab = i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 28,
                decoration: BoxDecoration(
                  color: _tab == i ? t.tint : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 22, color: t.ink),
              ),
              // Shrinks rather than losing letters.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      color: _tab == i ? t.ink : t.inkMuted,
                      fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final width = MediaQuery.sizeOf(context).width;
    if (width >= 720) return _wide(context, width);

    return Scaffold(
      body: SafeArea(child: _screens[_tab]),
      bottomNavigationBar: Material(
        color: t.surface,
        child: SafeArea(
          child: SizedBox(
            height: 84,
            child: Row(
              children: [
                item(0, 'home', tr('Home'), Icons.home_outlined),
                item(1, 'activity', tr('Activity'), Icons.format_list_bulleted),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: SizedBox.square(
                    dimension: 60,
                    child: IconButton.filled(
                      key: const Key('add'),
                      tooltip: tr('Add expense'),
                      onPressed: _add,
                      icon: const Icon(Icons.add, size: 28),
                    ),
                  ),
                ),
                item(2, 'shared', tr('Shared'), Icons.group_outlined),
                item(
                  3,
                  'money',
                  tr('Money'),
                  Icons.account_balance_wallet_outlined,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
