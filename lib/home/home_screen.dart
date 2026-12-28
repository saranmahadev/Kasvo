import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../design/widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => ListView(
    key: const Key('screen-home'),
    padding: const EdgeInsets.all(20),
    children: const [TabTitle('Today'), Text('No expenses yet')],
  );
}
