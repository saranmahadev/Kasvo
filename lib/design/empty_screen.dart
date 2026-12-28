import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A titled screen with nothing in it yet.
class EmptyScreen extends StatelessWidget {
  const EmptyScreen({super.key, required this.title, required this.message});

  final String title, message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        Expanded(
          child: Center(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tokens.inkMuted),
            ),
          ),
        ),
      ],
    ),
  );
}
