import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../shell/app_shell.dart';
import 'deps.dart';

class KasvoApp extends StatelessWidget {
  const KasvoApp({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kasvo',
    debugShowCheckedModeBanner: false,
    theme: kasvoTheme(Brightness.light),
    darkTheme: kasvoTheme(Brightness.dark),
    home: AppShell(deps: deps),
  );
}
