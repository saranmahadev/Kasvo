import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import '../domain/split.dart';
import 'person_screen.dart';

class SplitResult {
  const SplitResult({this.shares = const {}, this.paidBy, this.myShare});

  static SplitResult? of(TxnView t) => t.isShared
      ? SplitResult(
          shares: t.shares,
          paidBy: t.paidBy,
          myShare: t.paidBy == null ? null : t.share,
        )
      : null;

  final Map<String, Money> shares;
  final String? paidBy;
  final Money? myShare;

  bool get isShared => paidBy != null || shares.isNotEmpty;

  /// This split if it still fits [total], else null.
  SplitResult? fit(Money total) {
    final used = paidBy != null
        ? myShare!.minor
        : shares.values.fold(0, (a, b) => a + b.minor);
    return used <= total.minor ? this : null;
  }
}

enum _Mode { equal, amounts, weights }

class SplitScreen extends StatefulWidget {
  const SplitScreen({
    super.key,
    required this.deps,
    required this.total,
    this.initial,
  });

  final Deps deps;
  final Money total;
  final SplitResult? initial;

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  List<PersonView> _people = [];
  late final _with = <String>{...?widget.initial?.shares.keys};
  late String? _paidBy = widget.initial?.paidBy;
  late _Mode _mode = widget.initial?.shares.isNotEmpty == true
      ? _Mode.amounts
      : _Mode.equal;
  bool _includeMe = true;

  /// Typed amounts or weights by person id; '' is you.
  final _inputs = <String, TextEditingController>{};

  TextEditingController _input(String id) => _inputs.putIfAbsent(
    id,
    () => TextEditingController(text: widget.initial?.shares[id]?.plain ?? ''),
  );

  @override
  void initState() {
    super.initState();
    if (_paidBy != null) {
      _mode = _Mode.amounts;
      _input('').text = widget.initial!.myShare!.plain;
    }
    _load();
  }

  Future<void> _load() async {
    final people = await widget.deps.ledger.people();
    if (mounted) setState(() => _people = people);
  }

  @override
  void dispose() {
    for (final c in _inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _add() async {
    final id = await askPerson(context, widget.deps);
    if (id == null) return;
    _with.add(id);
    await _load();
  }

  /// The result, or null if the typed numbers do not add up.
  SplitResult? _result() {
    final total = widget.total;
    final others = _with.toList();
    final payer = _paidBy;
    if (payer != null) {
      final mine = switch (_mode) {
        _Mode.amounts => Money.tryParse(_input('').text),
        _ => splitEqually(
          total,
          {...others, payer}.length + (_includeMe ? 1 : 0),
        ).last,
      };
      if (mine == null || mine.minor > total.minor) return null;
      return SplitResult(paidBy: payer, myShare: mine);
    }
    if (others.isEmpty) return const SplitResult();
    final shares = <String, Money>{};
    switch (_mode) {
      case _Mode.equal:
        final parts = splitEqually(total, others.length + (_includeMe ? 1 : 0));
        // The leftover paise stay with the first of you.
        for (final (i, id) in others.indexed) {
          shares[id] = parts[i + (_includeMe ? 1 : 0)];
        }
      case _Mode.amounts:
        for (final id in others) {
          final amount = Money.tryParse(_input(id).text);
          if (amount == null) return null;
          shares[id] = amount;
        }
      case _Mode.weights:
        final weights = [
          for (final id in ['', ...others])
            int.tryParse(_input(id).text.isEmpty ? '1' : _input(id).text),
        ];
        if (weights.contains(null) || weights.every((w) => w == 0)) return null;
        final parts = splitByWeights(total, weights.cast<int>());
        for (final (i, id) in others.indexed) {
          shares[id] = parts[i + 1];
        }
    }
    final used = shares.values.fold(0, (a, b) => a + b.minor);
    return used > total.minor ? null : SplitResult(shares: shares);
  }

  void _done() {
    final result = _result();
    if (result == null) {
      return say(
        ScaffoldMessenger.of(context),
        'The split does not fit ${widget.deps.money(widget.total)}',
      );
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    final preview = _result();
    final mine = preview == null
        ? null
        : preview.myShare ??
              Money(
                widget.total.minor -
                    preview.shares.values.fold(0, (a, b) => a + b.minor),
              );
    Widget box(String id, String label) => Field(
      key: Key('split-input-$label'),
      label: _mode == _Mode.weights ? '$label: parts' : '$label: amount',
      controller: _input(id),
      number: true,
      onChanged: (_) => setState(() {}),
    );
    return SubPage(
      title: 'Split ${deps.money(widget.total)}',
      footer: BigButton(
        mine == null ? 'Done' : 'Done · your share ${deps.money(mine)}',
        key: const Key('split-done'),
        onPressed: _done,
      ),
      children: [
        const SectionLabel('With'),
        Wrap(
          spacing: 8,
          children: [
            for (final p in _people)
              FilterChip(
                key: Key('with-${p.name}'),
                label: Text(p.name),
                selected: _with.contains(p.id),
                onSelected: (on) =>
                    setState(() => on ? _with.add(p.id) : _with.remove(p.id)),
              ),
            ActionChip(label: const Text('+ Person'), onPressed: _add),
          ],
        ),
        const SectionLabel('Paid by'),
        Choices<String>(
          options: [('', 'You'), for (final p in _people) (p.id, p.name)],
          value: _paidBy ?? '',
          onChanged: (id) => setState(() {
            _paidBy = id.isEmpty ? null : id;
            if (_paidBy != null && _mode == _Mode.weights) _mode = _Mode.equal;
          }),
        ),
        const SectionLabel('How'),
        Choices<_Mode>(
          options: [
            (_Mode.equal, 'Equally'),
            (_Mode.amounts, 'By amount'),
            if (_paidBy == null) (_Mode.weights, 'By parts'),
          ],
          value: _mode,
          onChanged: (m) => setState(() => _mode = m),
        ),
        if (_mode == _Mode.equal)
          SwitchListTile(
            title: const Text('I am part of it'),
            subtitle: const Text('Turn off if someone repays all of it'),
            value: _includeMe,
            onChanged: (v) => setState(() => _includeMe = v),
          ),
        if (_mode == _Mode.amounts && _paidBy != null) box('', 'You'),
        if (_mode != _Mode.equal && _paidBy == null) ...[
          if (_mode == _Mode.weights) box('', 'You'),
          for (final p in _people)
            if (_with.contains(p.id)) box(p.id, p.name),
        ],
      ],
    );
  }
}
