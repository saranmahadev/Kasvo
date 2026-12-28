import 'package:material_ui/material_ui.dart';

import '../design/empty_screen.dart';

class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key});

  @override
  Widget build(BuildContext context) => const EmptyScreen(
    key: Key('screen-money'),
    title: 'Money',
    message: 'No accounts yet',
  );
}
