import 'package:material_ui/material_ui.dart';

import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'tokens.dart';

/// Loads with [load] and loads again whenever [on] changes, or [of] does: give
/// [of] whatever [load] reads that can change while the screen is open.
class Watch<T> extends StatefulWidget {
  const Watch({
    super.key,
    required this.on,
    required this.load,
    required this.builder,
    this.of,
  });

  final Object? of;
  final Listenable on;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Watch<T>> createState() => _WatchState<T>();
}

class _WatchState<T> extends State<Watch<T>> {
  T? _value;
  bool _loaded = false;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    widget.on.addListener(_reload);
    _reload();
  }

  @override
  void didUpdateWidget(Watch<T> old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) {
      old.on.removeListener(_reload);
      widget.on.addListener(_reload);
      _reload();
    } else if (old.of != widget.of) {
      _reload();
    }
  }

  @override
  void dispose() {
    widget.on.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final run = ++_run;
    final value = await widget.load();
    // A slower, older load never overwrites a newer one.
    if (!mounted || run != _run) return;
    setState(() {
      _value = value;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) =>
      _loaded ? widget.builder(context, _value as T) : const SizedBox.shrink();
}

/// A pushed screen: back button, title, scrolling body and pinned footer.
/// Keeps content at a comfortable width in the middle of a wide screen.
class Readable extends StatelessWidget {
  const Readable({super.key, required this.child, this.width = 640});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );
}

class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.footer,
  });

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      backgroundColor: context.tokens.ground,
      actions: actions,
    ),
    body: Readable(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: children,
        ),
      ),
    ),
    // Messages appear above the footer, so they never cover its button.
    // It rides above the keyboard.
    bottomNavigationBar: footer == null
        ? null
        : Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      child: footer,
                    ),
                  ),
                ),
              ),
            ),
          ),
  );
}

/// The heading of a tab.
class TabTitle extends StatelessWidget {
  const TabTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: context.tokens.inkMuted,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: style)),
          if (trailing != null)
            Flexible(
              child: Text(trailing!, style: style, textAlign: TextAlign.end),
            ),
        ],
      ),
    );
  }
}

/// A rounded surface holding rows or content.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.children,
    this.color,
    this.padding,
    this.hero = false,
  });

  final List<Widget> children;
  final Color? color;

  /// The deep green card that carries a main figure.
  final bool hero;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final body = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return Material(
      color: hero ? t.hero : color ?? t.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: hero
          ? Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [t.hero, t.heroEnd],
                ),
              ),
              child: body,
            )
          : body,
    );
  }
}

class ItemRow extends StatelessWidget {
  const ItemRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.value,
    this.valueColor,
    this.trailing,
    this.onTap,
    this.colour,
    this.leading,
  });

  /// Shown in place of the icon.
  final Widget? leading;

  /// A category colour for the icon.
  final int? colour;

  final String title;
  final String? subtitle, value;
  final IconData? icon;
  final Color? valueColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final end =
        trailing ??
        (value == null
            ? null
            : Text(
                value!,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? t.ink,
                ),
              ));
    return ListTile(
      onTap: onTap,
      minTileHeight: 56,
      leading: icon == null
          ? leading
          : CircleAvatar(
              backgroundColor: colour == null
                  ? t.tint
                  : t.categories[colour!].$2,
              child: Icon(
                icon,
                size: 20,
                color: colour == null ? t.ink : t.categories[colour!].$1,
              ),
            ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle == null || subtitle!.isEmpty
          ? null
          : Text(subtitle!, style: TextStyle(color: t.inkMuted)),
      trailing: end == null
          ? null
          // An amount or button never takes more than its share of the row,
          // however long it is or large the text.
          : ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.4,
              ),
              child: FittedBox(fit: BoxFit.scaleDown, child: end),
            ),
    );
  }
}

/// One choice among a few, as chips that wrap.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final (option, label) in options)
        ChoiceChip(
          key: Key('choice-$label'),
          label: Text(label),
          selected: option == value,
          onSelected: (_) {
            cues.play(Cue.tick);
            onChanged(option);
          },
        ),
    ],
  );
}

class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.label,
    required this.controller,
    this.number = false,
    this.obscure = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final bool number, obscure;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      onChanged: onChanged,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: context.tokens.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class BigButton extends StatelessWidget {
  const BigButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.quiet = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    const size = Size.fromHeight(52);
    final child = Text(label, textAlign: TextAlign.center);
    return quiet
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(minimumSize: size),
            child: child,
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(minimumSize: size),
            child: child,
          );
  }
}

/// A large figure with a caption, on the hero or a plain surface.
class Figure extends StatelessWidget {
  const Figure({
    super.key,
    required this.caption,
    required this.value,
    this.note,
    this.hero = false,
  });

  final String caption, value;
  final String? note;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ink = hero ? t.onHero : t.ink;
    return Panel(
      hero: hero,
      padding: const EdgeInsets.all(20),
      children: [
        Text(caption, style: TextStyle(color: ink)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
        ),
        if (note != null) Text(note!, style: TextStyle(color: ink)),
      ],
    );
  }
}

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

/// Asks before something that cannot easily be taken back.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Keep')),
          ),
          TextButton(
            key: const Key('confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

final _running = <String>{};
final _ran = <String, DateTime>{};

/// Runs [action] once for a double tap: a second call for [key] while it runs,
/// or within [settle] after, does nothing.
Future<void> once(
  String key,
  Future<void> Function() action, {
  Duration settle = Duration.zero,
}) async {
  final last = _ran[key];
  if (_running.contains(key) ||
      (last != null && DateTime.now().difference(last) < settle)) {
    return;
  }
  _running.add(key);
  try {
    await action();
  } finally {
    _running.remove(key);
    _ran[key] = DateTime.now();
  }
}

/// A short message with an optional Undo.
void say(
  ScaffoldMessengerState messenger,
  String message, {
  VoidCallback? undo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        duration: const Duration(seconds: 5),
        action: undo == null
            ? null
            : SnackBarAction(
                label: tr('Undo'),
                onPressed: () {
                  cues.play(Cue.undone);
                  undo();
                },
              ),
      ),
    );
}

/// Says why something cannot be done, and lets it be felt.
void refuse(ScaffoldMessengerState messenger, String message) {
  cues.play(Cue.refused);
  say(messenger, message);
}
