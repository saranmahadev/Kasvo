import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/currencies.dart';
import '../data/ledger.dart';
import '../data/organise.dart';
import '../l10n/tr.dart';
import 'details_screen.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/keypad.dart';
import '../domain/money.dart';
import '../shared/split_screen.dart';
import 'txn_form.dart';

/// The fast path for an expense: keypad, category, account, save.
class QuickAdd extends StatefulWidget {
  const QuickAdd({super.key, required this.deps});

  final Deps deps;

  @override
  State<QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<QuickAdd> {
  String _keys = '';
  SplitResult? _split;
  Details _details = const Details();
  List<TemplateRow> _templates = [];
  List<RateView> _rates = [];
  final _charged = TextEditingController();

  /// A price's currency, when a home account pays it. '' is the home one.
  String _priced = '';
  final _title = TextEditingController();
  final _note = TextEditingController();
  String? _account, _category;
  late DateTime _at = widget.deps.ledger.clock();
  List<AccountView> _accounts = [];
  List<CategoryRow> _categories = [];
  List<Usual> _usuals = [];
  bool _loaded = false, _saving = false, _pickedCategory = false;

  Ledger get _ledger => widget.deps.ledger;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await _ledger.accounts();
    final categories = await _ledger.categories();
    final usuals = await _ledger.usuals();
    final last = await _ledger.lastAccountId();
    final templates = await _ledger.templates();
    final rates = await _ledger.rates();
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _categories = categories;
      _usuals = usuals;
      _templates = templates;
      _rates = rates;
      _account = last ?? accounts.firstOrNull?.id;
      _category = categories.firstOrNull?.id;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _charged.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _titleChanged(String text) async {
    if (_pickedCategory) return;
    final known = await _ledger.categoryFor(text);
    if (mounted && known != null) setState(() => _category = known);
  }

  void _use(Usual u) => setState(() {
    _keys = u.amount.plain;
    _title.text = u.title;
    if (_accounts.any((a) => a.id == u.accountId)) _account = u.accountId;
    _category = u.categoryId;
    _pickedCategory = true;
  });

  void _useTemplate(TemplateRow x) => setState(() {
    _keys = Money(x.amount).plain;
    _title.text = x.name;
    if (_accounts.any((a) => a.id == x.accountId)) _account = x.accountId;
    _category = x.categoryId;
    _pickedCategory = true;
    _details = Details(
      place: x.place,
      tags: x.tagIds.isEmpty ? const {} : x.tagIds.split(',').toSet(),
    );
  });

  Future<void> _openDetails() async {
    final result = await push<Details>(
      context,
      DetailsScreen(deps: widget.deps, initial: _details),
    );
    if (result != null && mounted) setState(() => _details = result);
  }

  Future<void> _pickDate() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(2000),
      lastDate: _ledger.clock(),
    );
    if (day == null) return;
    setState(
      () => _at = DateTime(day.year, day.month, day.day, _at.hour, _at.minute),
    );
  }

  /// The chosen account's currency, if it is not the book's own.
  String? get _foreign => _currencyOf(_account);

  String? _currencyOf(String? id) =>
      _accounts.where((a) => a.id == id).firstOrNull?.currency;

  String? get _code => _foreign ?? (_priced.isEmpty ? null : _priced);

  /// The typed amount in home money: the charge, or worked out from the rate.
  Money? _homeValue(Money amount) {
    final charged = Money.tryParse(_charged.text);
    if (charged != null && charged.minor > 0) return charged;
    final rate = _rates.where((r) => r.code == _code).firstOrNull;
    return rate == null ? null : convert(amount, rate.micros);
  }

  Future<void> _openSplit() async {
    final total = evaluate(_keys);
    if (total == null || total.minor == 0) {
      return refuse(ScaffoldMessenger.of(context), tr('Enter an amount first'));
    }
    final result = await push<SplitResult>(
      context,
      SplitScreen(deps: widget.deps, total: total, initial: _split),
    );
    if (result != null && mounted) {
      setState(() => _split = result.isShared ? result : null);
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final amount = evaluate(_keys);
    if (amount == null || amount.minor == 0) {
      return refuse(messenger, tr('Enter an amount'));
    }
    if (_account == null && _split?.paidBy == null) {
      return refuse(messenger, tr('Add an account first'));
    }
    final split = _split?.fit(amount);
    if (_split != null && split == null) {
      return refuse(messenger, tr('Set up the split again'));
    }
    final foreign = _foreign;
    final priced = foreign == null && _priced.isNotEmpty;
    final home = _code == null ? null : _homeValue(amount);
    if (_code != null && home == null) {
      return refuse(messenger, tr('Set a rate for this currency first'));
    }
    if (foreign != null && split != null) {
      return refuse(messenger, tr('Another currency cannot be split'));
    }
    if (_saving) return;
    _saving = true;
    final draft = TxnDraft.expense(
      priced ? home! : amount,
      _account ?? '',
      shares: split?.shares ?? const {},
      paidBy: split?.paidBy,
      myShare: split?.myShare,
      categoryId: _category,
      title: _title.text,
      note: _note.text,
      at: _at,
      tags: _details.tags.toList(),
      place: _details.place,
      homeAmount: foreign == null ? null : home,
      orig: priced ? (_priced, amount) : null,
    );
    final details = _details;
    final account = _account;
    final ledger = _ledger;
    Navigator.of(context).pop();
    final id = await ledger.addTxn(draft);
    cues.play(Cue.saved);
    if (details.receipt != null) await ledger.setReceipt(id, details.receipt);
    if (details.template && draft.paidBy == null && account != null) {
      await ledger.addTemplate(
        name: draft.title.trim().isEmpty ? tr('Template') : draft.title.trim(),
        amount: draft.amount,
        accountId: account,
        categoryId: draft.categoryId,
        place: details.place,
        tagIds: details.tags.toList(),
      );
    }
    say(
      messenger,
      trf('Saved {money}', {'money': widget.deps.money(amount, _code)}),
      undo: () => ledger.deleteTxn(id),
    );
  }

  /// The top category of the one chosen.
  String? get _group =>
      _categories.where((c) => c.id == _category).firstOrNull?.parentId ??
      _category;

  Widget _categoryChip(CategoryRow c) => ChoiceChip(
    avatar: Icon(categoryIcon(c.icon), size: 18),
    showCheckmark: false,
    label: Text(c.name),
    selected: c.id == _category,
    onSelected: (_) => setState(() {
      cues.play(Cue.tick);
      _category = c.id;
      _pickedCategory = true;
    }),
  );

  Future<void> _other(TxnKind kind) => Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => TxnForm(deps: widget.deps, kind: kind),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final total = evaluate(_keys);
    final sum = _keys.contains(RegExp(r'[+\-]'));
    // The keypad steps aside for the keyboard, and shrinks on short phones.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final short = MediaQuery.sizeOf(context).height < 720;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('New expense'))),
        backgroundColor: t.ground,
        actions: [
          // Capped like the bar's own title, so large text cannot overflow it.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Row(
              children: [
                TextButton(
                  onPressed: () => _other(TxnKind.income),
                  child: Text(tr('Income')),
                ),
                TextButton(
                  onPressed: () => _other(TxnKind.transfer),
                  child: Text(tr('Transfer')),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Readable(
        child: !_loaded
            ? const SizedBox.shrink()
            : SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          Center(
                            child: Text(
                              total == null || _keys.isEmpty
                                  ? widget.deps.money(evaluate('0')!, _code)
                                  : widget.deps.money(total, _code),
                              key: const Key('total'),
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (_code != null &&
                              total != null &&
                              _homeValue(total) != null)
                            Center(
                              child: Text(
                                '≈ ${widget.deps.money(_homeValue(total)!)}',
                                style: TextStyle(color: t.inkMuted),
                              ),
                            ),
                          if (_foreign == null && _rates.isNotEmpty)
                            Center(
                              child: Choices<String>(
                                options: [
                                  ('', widget.deps.currency),
                                  for (final r in _rates) (r.code, r.code),
                                ],
                                value: _priced,
                                onChanged: (c) => setState(() => _priced = c),
                              ),
                            ),
                          if (_code != null)
                            Field(
                              label: trf('Charged in {currency} (optional)', {
                                'currency': widget.deps.currency,
                              }),
                              controller: _charged,
                              number: true,
                              onChanged: (_) => setState(() {}),
                            ),
                          if (sum)
                            Center(
                              child: Text(
                                _keys,
                                style: TextStyle(color: t.inkMuted),
                              ),
                            ),
                          if (_usuals.isNotEmpty) ...[
                            SectionLabel(tr('Usuals')),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final u in _usuals)
                                  ActionChip(
                                    key: Key('usual-${u.title}'),
                                    label: Text(
                                      '${u.title} ${widget.deps.money(u.amount, _currencyOf(u.accountId))}',
                                    ),
                                    onPressed: () {
                                      cues.play(Cue.tick);
                                      _use(u);
                                    },
                                  ),
                              ],
                            ),
                          ],
                          if (_templates.isNotEmpty) ...[
                            SectionLabel(tr('Templates')),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final x in _templates.take(6))
                                  ActionChip(
                                    key: Key('template-${x.name}'),
                                    label: Text(x.name),
                                    onPressed: () {
                                      cues.play(Cue.tick);
                                      _useTemplate(x);
                                    },
                                  ),
                              ],
                            ),
                          ],
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _pickDate,
                              icon: const Icon(Icons.event, size: 18),
                              label: Text(
                                dayLabel(dayOf(_at), _ledger.clock()),
                              ),
                            ),
                          ),
                          SectionLabel(tr('Paid from')),
                          if (_split?.paidBy == null)
                            Choices<String>(
                              options: [
                                for (final a in _accounts) (a.id, a.name),
                              ],
                              value: _account,
                              onChanged: (a) => setState(() => _account = a),
                            ),
                          SectionLabel(tr('Category')),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final c in _categories)
                                if (c.parentId == null) _categoryChip(c),
                            ],
                          ),
                          if (_categories.any((c) => c.parentId == _group))
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final c in _categories)
                                  if (c.parentId == _group) _categoryChip(c),
                              ],
                            ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              key: const Key('split'),
                              onPressed: _openSplit,
                              icon: const Icon(Icons.group_outlined, size: 18),
                              label: Text(
                                _split == null ? tr('Split') : tr('Split: set'),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              key: const Key('details'),
                              onPressed: _openDetails,
                              icon: const Icon(Icons.sell_outlined, size: 18),
                              label: Text(
                                tr(
                                  _details.isEmpty
                                      ? tr('Tags, place or receipt')
                                      : tr('Details added'),
                                ),
                              ),
                            ),
                          ),
                          Field(
                            key: const Key('title'),
                            label: tr('Title (optional)'),
                            controller: _title,
                            onChanged: _titleChanged,
                          ),
                          Field(
                            label: tr('Note (optional)'),
                            controller: _note,
                          ),
                        ],
                      ),
                    ),
                    if (!typing)
                      Keypad(
                        height: short ? 40 : 48,
                        onKey: (k) {
                          // A message must not sit over Save.
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          setState(() => _keys = pressKey(_keys, k));
                        },
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: BigButton(
                        tr('Save'),
                        key: const Key('save'),
                        onPressed: _save,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onKey,
    this.sums = true,
    this.height = 48,
  });

  final double height;

  final ValueChanged<String> onKey;

  /// Whether `+` and `−` are offered.
  final bool sums;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3', if (sums) '+'],
      ['4', '5', '6', if (sums) '-'],
      ['7', '8', '9', '<'],
      ['.', '0', '00'],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final k in row)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: switch (k) {
                        '<' => tr('Delete'),
                        '-' => tr('Minus'),
                        '+' => tr('Plus'),
                        _ => k,
                      },
                      excludeSemantics: true,
                      child: InkWell(
                        key: Key('key-$k'),
                        enableFeedback: false,
                        onTap: () {
                          cues.play(Cue.tick);
                          for (final c in k == '00' ? ['0', '0'] : [k]) {
                            onKey(c);
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: height,
                          child: Center(
                            child: k == '<'
                                ? const Icon(Icons.backspace_outlined)
                                : Text(
                                    k == '-' ? '−' : k,
                                    style: const TextStyle(fontSize: 22),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
