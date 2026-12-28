import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/books.dart';
import '../data/currencies.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';
import 'export_screen.dart';

class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key, required this.deps});

  final Deps deps;

  Future<void> _remove(BuildContext context, Book b) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(trf('Delete the book {name}?', {'name': b.name})),
        content: Text(tr('Everything in it is removed for good.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Keep')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Remove')),
          ),
        ],
      ),
    );
    if (yes == true) {
      cues.play(Cue.weighty);
      await deps.removeBook(b.id);
    }
  }

  @override
  Widget build(BuildContext context) => Watch<List<Book>>(
    on: deps.main,
    load: deps.books,
    builder: (context, books) => SubPage(
      title: tr('Books'),
      footer: BigButton(
        tr('New book'),
        key: const Key('add-book'),
        onPressed: () => push(context, NewBookScreen(deps: deps)),
      ),
      children: [
        Text(
          tr(
            'Each book has its own accounts, budgets and currency. Nothing '
            'crosses between them.',
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          children: [
            for (final b in books)
              ItemRow(
                title: b.id.isEmpty ? tr('Personal') : b.name,
                subtitle: b.id == deps.bookId ? tr('Open now') : null,
                icon: Icons.book_outlined,
                trailing: b.id.isEmpty || b.id == deps.bookId
                    ? null
                    : IconButton(
                        tooltip: tr('Remove'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _remove(context, b),
                      ),
                onTap: () async {
                  if (b.id == deps.bookId) return;
                  await deps.switchBook(b.id);
                },
              ),
          ],
        ),
        if (books.length > 1) ...[
          SectionLabel(tr('Back up all books')),
          BackupForm(
            deps: deps,
            button: tr('Save one file'),
            all: true,
            onSaved: () {},
          ),
        ],
      ],
    ),
  );
}

class NewBookScreen extends StatefulWidget {
  const NewBookScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<NewBookScreen> createState() => _NewBookScreenState();
}

class _NewBookScreenState extends State<NewBookScreen> {
  final _name = TextEditingController();
  late String _currency = widget.deps.currency;
  bool _copy = true;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      return refuse(ScaffoldMessenger.of(context), tr('Enter a name'));
    }
    final name = _name.text;
    Navigator.of(context).pop();
    cues.play(Cue.saved);
    await widget.deps.createBook(
      name,
      currency: _currency,
      copyCategories: _copy,
    );
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('New book'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(key: const Key('book-name'), label: tr('Name'), controller: _name),
      SectionLabel(tr('Home currency')),
      Choices<String>(
        options: [for (final c in currencyCodes) (c, c)],
        value: _currency,
        onChanged: (c) => setState(() => _currency = c),
      ),
      CueSwitch(
        title: Text(tr('Copy my categories')),
        value: _copy,
        onChanged: (v) => setState(() => _copy = v),
      ),
    ],
  );
}
