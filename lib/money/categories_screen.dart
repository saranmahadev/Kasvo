import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/budgets.dart';
import '../data/ledger.dart';
import '../design/icons.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import '../domain/period.dart';

typedef Limits = Map<String, Money>;

/// Each category's monthly budget.
Future<Limits> monthlyLimits(Ledger ledger) async => {
  for (final b in await ledger.budgets())
    if (b.period == BudgetPeriod.month && b.categoryId != null)
      b.categoryId!: b.amount,
};

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(List<CategoryRow>, Limits)>(
    on: deps.ledger,
    load: () async =>
        (await deps.ledger.categories(), await monthlyLimits(deps.ledger)),
    builder: (context, data) => SubPage(
      title: 'Categories',
      footer: BigButton(
        'Add category',
        onPressed: () => push(context, CategoryForm(deps: deps)),
      ),
      children: [
        Panel(
          children: [
            for (final c in data.$1)
              ItemRow(
                title: c.name,
                icon: categoryIcon(c.icon),
                subtitle: data.$2[c.id] == null
                    ? null
                    : 'Budget ${deps.money(data.$2[c.id]!)} a month',
                onTap: () => push(
                  context,
                  CategoryForm(deps: deps, edit: c, limit: data.$2[c.id]),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class CategoryForm extends StatefulWidget {
  const CategoryForm({super.key, required this.deps, this.edit, this.limit});

  final Money? limit;

  final Deps deps;
  final CategoryRow? edit;

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late final edit = widget.edit;
  late final _name = TextEditingController(text: edit?.name);
  late String _icon = edit?.icon ?? 'home';
  late final _limit = TextEditingController(text: widget.limit?.plain ?? '');
  late bool _countsSafe = edit?.countsSafe ?? true;

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return say(ScaffoldMessenger.of(context), 'Enter a name');
    }
    final limit = Money.tryParse(_limit.text.isEmpty ? '0' : _limit.text);
    if (limit == null) {
      return say(ScaffoldMessenger.of(context), 'Check the limit');
    }
    final ledger = widget.deps.ledger;
    Navigator.of(context).pop();
    final id = edit?.id ?? await ledger.addCategory(name, icon: _icon);
    await ledger.updateCategory(
      id,
      name: name,
      icon: _icon,
      limit: limit,
      countsSafe: _countsSafe,
    );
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
      Field(
        label: 'Monthly budget (optional)',
        controller: _limit,
        number: true,
      ),
      SwitchListTile(
        title: const Text('Count in safe to spend'),
        value: _countsSafe,
        onChanged: (v) => setState(() => _countsSafe = v),
      ),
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
