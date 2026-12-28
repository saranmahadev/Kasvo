import 'package:material_ui/material_ui.dart';

import '../design/empty_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const EmptyScreen(
    key: Key('screen-home'),
    title: 'Today',
    message: 'No expenses yet',
  );
}
