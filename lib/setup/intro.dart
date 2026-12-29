import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

class Intro extends StatefulWidget {
  const Intro({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  static final _pages = [
    (
      Icons.group_outlined,
      tr('Count your share, not the whole bill'),
      tr('Splits, refunds and repayments stay out of your spending.'),
    ),
    (
      Icons.today_outlined,
      tr('One number for today'),
      tr(
        'Bills and savings are held back first. The rest is split until payday.',
      ),
    ),
    (
      Icons.lock_outline,
      tr('Your money stays on your phone'),
      tr(
        'No account, ads or tracking, and Kasvo never asks for network access.',
      ),
    ),
  ];
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, title, body) = _pages[_page];
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: Readable(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: widget.onDone,
                    child: Text(tr('Skip intro')),
                  ),
                ),
                const Spacer(),
                Icon(icon, size: 88, color: t.link),
                const SizedBox(height: 24),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(body, textAlign: TextAlign.center),
                const Spacer(),
                Text(
                  trf('{page} of 3', {'page': _page + 1}),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                BigButton(
                  last ? tr('Set up Kasvo') : tr('Next'),
                  onPressed: last
                      ? widget.onDone
                      : () => setState(() => _page++),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
