import 'package:material_ui/material_ui.dart';

import '../design/empty_screen.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) => const EmptyScreen(
    key: Key('screen-activity'),
    title: 'Activity',
    message: 'Your entries will show here',
  );
}
