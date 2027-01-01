import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../design/logo.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import 'deps.dart';
import 'kasvo_app.dart';

/// The loading screen while the encrypted data is opened.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key, required this.open});

  final Future<Deps> Function() open;

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  Deps? _deps;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final deps = await widget.open();
      if (mounted) setState(() => _deps = deps);
    } catch (_) {
      // The message stays generic: an error can carry file paths.
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = _deps;
    if (deps != null) return KasvoApp(deps: deps);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: kasvoTheme(Brightness.light),
      darkTheme: kasvoTheme(Brightness.dark),
      home: Builder(
        builder: (context) {
          final t = context.tokens;
          return Scaffold(
            backgroundColor: t.hero,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Logo(size: 112),
                    const SizedBox(height: 18),
                    Text(
                      tr('Kasvo'),
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        color: t.onHero,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _failed
                          ? tr('Kasvo could not open your data')
                          : tr('Unlocking your data…'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: t.onHero),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
