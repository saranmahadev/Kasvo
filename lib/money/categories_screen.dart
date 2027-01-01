import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/budgets.dart';
import '../data/ledger.dart';
import '../data/organise.dart';
import '../l10n/tr.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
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

/// Each category followed by what is under it.
List<CategoryRow> _inOrder(List<CategoryRow> all) => [
  for (final c in all)
    if (c.parentId == null) ...[c, ...all.where((x) => x.parentId == c.id)],
];

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(List<CategoryRow>, Limits)>(
    on: deps.ledger,
    load: () async =>
        (await deps.ledger.categories(), await monthlyLimits(deps.ledger)),
    builder: (context, data) => SubPage(
      title: tr('Categories'),
      footer: BigButton(
        tr('Add category'),
        onPressed: () => push(context, CategoryForm(deps: deps)),
      ),
      children: [
        Panel(
          children: [
            for (final c in _inOrder(data.$1))
              ItemRow(
                title: c.parentId == null ? c.name : '↳ ${c.name}',
                icon: categoryIcon(c.icon),
                colour: c.color,
                subtitle: data.$2[c.id] == null
                    ? null
                    : trf('Budget {money} a month', {
                        'money': deps.money(data.$2[c.id]!),
                      }),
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
  late String _parent = edit?.parentId ?? '';

  /// Null lets a new category take the least used.
  late int? _colour = edit?.color;
  List<CategoryRow> _all = [];

  @override
  void initState() {
    super.initState();
    widget.deps.ledger.categories().then((c) {
      if (mounted) setState(() => _all = c);
    });
  }

  bool get _canSitUnder =>
      edit == null ||
      (edit!.icon != Ledger.otherIcon &&
          !_all.any((c) => c.parentId == edit!.id));

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return refuse(ScaffoldMessenger.of(context), tr('Enter a name'));
    }
    final limit = Money.tryParse(_limit.text.isEmpty ? '0' : _limit.text);
    if (limit == null) {
      return refuse(ScaffoldMessenger.of(context), tr('Check the limit'));
    }
    final ledger = widget.deps.ledger;
    final parent = _parent.isEmpty ? null : _parent;
    final canSit = _canSitUnder;
    Navigator.of(context).pop();
    final id = edit?.id ?? await ledger.addCategory(name, icon: _icon);
    cues.play(Cue.saved);
    if (canSit) await ledger.setParent(id, parent);
    await ledger.updateCategory(
      id,
      name: name,
      icon: _icon,
      limit: limit,
      countsSafe: _countsSafe,
      color: _colour,
    );
  }

  Future<void> _remove() async {
    final ledger = widget.deps.ledger;
    final navigator = Navigator.of(context);
    final other = (await ledger.categories()).firstWhere(
      (c) => c.icon == Ledger.otherIcon,
    );
    if (!mounted) return;
    final yes = await confirm(
      context,
      title: tr('Remove this category?'),
      body: trf('Its records and bills move to {name}.', {'name': other.name}),
      action: tr('Remove'),
    );
    if (!yes) return;
    navigator.pop();
    await ledger.removeCategory(edit!.id, moveTo: other.id);
    cues.play(Cue.weighty);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: edit == null ? tr('New category') : tr('Edit category'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
      Field(label: tr('Name'), controller: _name),
      Field(
        label: tr('Monthly budget (optional)'),
        controller: _limit,
        number: true,
      ),
      if (_canSitUnder) ...[
        SectionLabel(tr('Under')),
        Choices<String>(
          options: [
            ('', tr('None')),
            for (final c in _all)
              if (c.parentId == null &&
                  c.id != edit?.id &&
                  c.icon != Ledger.otherIcon)
                (c.id, '${c.name} ›'),
          ],
          value: _parent,
          onChanged: (p) => setState(() => _parent = p),
        ),
      ],
      CueSwitch(
        title: Text(tr('Count in safe to spend')),
        value: _countsSafe,
        onChanged: (v) => setState(() => _countsSafe = v),
      ),
      SectionLabel(tr('Colour')),
      Wrap(
        children: [
          for (final (i, (mark, tile)) in context.tokens.categories.indexed)
            IconButton(
              key: Key('colour-$i'),
              tooltip: trf('Colour {n}', {'n': '${i + 1}'}),
              isSelected: i == _colour,
              onPressed: () => setState(() => _colour = i),
              icon: CircleAvatar(
                radius: 16,
                backgroundColor: tile,
                child: Icon(
                  i == _colour ? Icons.check : Icons.circle,
                  size: 16,
                  color: mark,
                ),
              ),
            ),
        ],
      ),
      SectionLabel(tr('Icon')),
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
        BigButton(
          tr('Delete and move to Other'),
          quiet: true,
          onPressed: _remove,
        ),
      ],
    ],
  );
}
