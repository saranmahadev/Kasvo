import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/icons.dart';
import '../design/widgets.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<List<CategoryRow>>(
    on: deps.ledger,
    load: deps.ledger.categories,
    builder: (context, categories) => SubPage(
      title: 'Categories',
      footer: BigButton(
        'Add category',
        onPressed: () => push(context, CategoryForm(deps: deps)),
      ),
      children: [
        Panel(
          children: [
            for (final c in categories)
              ItemRow(
                title: c.name,
                icon: categoryIcon(c.icon),
                onTap: () => push(context, CategoryForm(deps: deps, edit: c)),
              ),
          ],
        ),
      ],
    ),
  );
}

class CategoryForm extends StatefulWidget {
  const CategoryForm({super.key, required this.deps, this.edit});

  final Deps deps;
  final CategoryRow? edit;

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late final edit = widget.edit;
  late final _name = TextEditingController(text: edit?.name);
  late String _icon = edit?.icon ?? 'home';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return say(ScaffoldMessenger.of(context), 'Enter a name');
    }
    Navigator.of(context).pop();
    if (edit == null) {
      await widget.deps.ledger.addCategory(name, icon: _icon);
    } else {
      await widget.deps.ledger.updateCategory(
        edit!.id,
        name: name,
        icon: _icon,
      );
    }
  }

  Future<void> _remove() async {
    final ledger = widget.deps.ledger;
    final navigator = Navigator.of(context);
    final other = (await ledger.categories()).firstWhere(
      (c) => c.icon == Ledger.otherIcon,
    );
    navigator.pop();
    await ledger.removeCategory(edit!.id, moveTo: other.id);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: edit == null ? 'New category' : 'Edit category',
    footer: BigButton('Save', key: const Key('save'), onPressed: _save),
    children: [
      Field(label: 'Name', controller: _name),
      const SectionLabel('Icon'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(:key, :value) in categoryIcons.entries)
            IconButton.outlined(
              tooltip: key,
              isSelected: key == _icon,
              onPressed: () => setState(() => _icon = key),
              icon: Icon(value),
            ),
        ],
      ),
      if (edit != null && edit!.icon != Ledger.otherIcon) ...[
        const SizedBox(height: 24),
        BigButton('Delete and move to Other', quiet: true, onPressed: _remove),
      ],
    ],
  );
}
