import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../l10n/tr.dart';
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
        // Not part of it: nothing of this is yours.
        _ when !_includeMe => Money.zero,
        _ => splitEqually(total, {...others, payer}.length + 1).last,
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
      return refuse(
        ScaffoldMessenger.of(context),
        trf('The split does not fit {money}', {
          'money': widget.deps.money(widget.total),
        }),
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
      label: _mode == _Mode.weights
          ? trf('{label}: parts', {'label': label})
          : trf('{label}: amount', {'label': label}),
      controller: _input(id),
      number: true,
      onChanged: (_) => setState(() {}),
    );
    return SubPage(
      title: trf('Split {money}', {'money': deps.money(widget.total)}),
      footer: BigButton(
        mine == null
            ? tr('Done')
            : trf('Done · your share {money}', {'money': deps.money(mine)}),
        key: const Key('split-done'),
        onPressed: _done,
      ),
      children: [
        SectionLabel(tr('With')),
        Wrap(
          spacing: 8,
          children: [
            for (final p in _people)
              FilterChip(
                key: Key('with-${p.name}'),
                label: Text(p.name),
                selected: _with.contains(p.id),
                onSelected: (on) {
                  cues.play(Cue.tick);
                  setState(() => on ? _with.add(p.id) : _with.remove(p.id));
                },
              ),
            ActionChip(label: Text(tr('+ Person')), onPressed: _add),
          ],
        ),
        SectionLabel(tr('Paid by')),
        Choices<String>(
          options: [('', tr('You')), for (final p in _people) (p.id, p.name)],
          value: _paidBy ?? '',
          onChanged: (id) => setState(() {
            _paidBy = id.isEmpty ? null : id;
            if (_paidBy != null && _mode == _Mode.weights) _mode = _Mode.equal;
          }),
        ),
        SectionLabel(tr('How')),
        Choices<_Mode>(
          options: [
            (_Mode.equal, tr('Equally')),
            (_Mode.amounts, tr('By amount')),
            if (_paidBy == null) (_Mode.weights, tr('By parts')),
          ],
          value: _mode,
          onChanged: (m) => setState(() => _mode = m),
        ),
        if (_mode == _Mode.equal)
          CueSwitch(
            title: Text(tr('I am part of it')),
            subtitle: Text(tr('Turn off if someone repays all of it')),
            value: _includeMe,
            onChanged: (v) => setState(() => _includeMe = v),
          ),
        if (_mode == _Mode.amounts && _paidBy != null) box('', tr('You')),
        if (_mode != _Mode.equal && _paidBy == null) ...[
          if (_mode == _Mode.weights) box('', tr('You')),
          for (final p in _people)
            if (_with.contains(p.id)) box(p.id, p.name),
        ],
      ],
    );
  }
}
