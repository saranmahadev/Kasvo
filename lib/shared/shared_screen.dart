import 'package:material_ui/material_ui.dart';

import '../design/empty_screen.dart';

class SharedScreen extends StatelessWidget {
  const SharedScreen({super.key});

  @override
  Widget build(BuildContext context) => const EmptyScreen(
    key: Key('screen-shared'),
    title: 'Shared',
    message: 'Nobody owes anybody yet',
  );
}
