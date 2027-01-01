import '../feedback/cues.dart';

import 'dart:convert';

import '../l10n/tr.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/csv_transfer.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
import '../feedback/cue_widgets.dart';
import '../domain/csv.dart';
import '../domain/day.dart';

/// Choose a statement, say which column is what, import.
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  List<List<String>>? _table;
  Mapping _map = const Mapping();
  DateOrder _order = DateOrder.dayFirst;
  List<AccountView> _accounts = [];
  String? _account;
  Imported? _done;
  bool _before = true;
  Map<String, String> _since = {};

  Future<void> _choose() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await widget.deps.device.openFile();
      if (bytes == null) return;
      final table = fromHeader(
        parseCsv(utf8.decode(bytes, allowMalformed: true)),
      );
      if (table.length < 2) {
        return refuse(messenger, tr('The file has no rows'));
      }
      final accounts = await widget.deps.ledger.accounts();
      if (accounts.isEmpty) {
        return refuse(messenger, tr('Add an account first'));
      }
      final since = {
        for (final a in accounts)
          a.id: await accountSince(widget.deps.ledger, a.id),
      };
      if (!mounted) return;
      setState(() {
        _since = since;
        _table = table;
        _map = guessMapping(table.first, table.skip(1));
        _accounts = accounts;
        _account = accounts.first.id;
      });
    } catch (_) {
      refuse(messenger, tr('The file could not be read'));
    }
  }

  Future<void> _import(List<ImportRow> rows) async {
    final done = await importRows(
      widget.deps.ledger,
      rows,
      accountId: _account!,
      beforeBalance: _before,
    );
    if (mounted) setState(() => _done = done);
    cues.play(Cue.cleared);
  }

  @override
  Widget build(BuildContext context) {
    final table = _table;
    final done = _done;
    if (done != null) {
      return SubPage(
        title: tr('Import done'),
        footer: BigButton(tr('Done'), onPressed: () => Navigator.pop(context)),
        children: [
          Figure(
            caption: tr('From your statement'),
            value: trf('Imported {length}', {'length': done.ids.length}),
            note: trf('{duplicates} already recorded, skipped', {
              'duplicates': done.duplicates,
            }),
          ),
          const SizedBox(height: 12),
          BigButton(
            tr('Undo this import'),
            quiet: true,
            onPressed: () async {
              Navigator.pop(context);
              await undoImport(widget.deps.ledger, done);
              cues.play(Cue.undone);
            },
          ),
        ],
      );
    }
    if (table == null) {
      return SubPage(
        title: tr('Import CSV'),
        footer: BigButton(tr('Choose a file'), onPressed: _choose),
        children: [
          Text(
            tr(
              'Bring in a bank statement saved as CSV. Rows you already have are skipped, and you can undo the whole import.',
            ),
          ),
        ],
      );
    }
    final header = table.first;
    final parsed = _map.isComplete
        ? readRows(table.skip(1), _map, _order)
        : null;
    final count = parsed?.rows.length ?? 0;
    Widget column(String label, int? value, Mapping Function(int?) set) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: DropdownButtonFormField<int>(
            initialValue: value ?? -1,
            decoration: InputDecoration(labelText: label),
            items: [
              DropdownMenuItem(value: -1, child: Text(tr('None'))),
              for (final (i, name) in header.indexed)
                DropdownMenuItem(value: i, child: Text(name)),
            ],
            onChanged: (i) =>
                setState(() => _map = set(i == null || i < 0 ? null : i)),
          ),
        );
    final m = _map;
    return SubPage(
      title: tr('Match the columns'),
      footer: BigButton(
        trf(count == 1 ? tr('Import 1 row') : tr('Import {count} rows'), {
          'count': count,
        }),
        onPressed: count == 0 ? null : () => _import(parsed!.rows),
      ),
      children: [
        column(
          tr('Date'),
          m.date,
          (i) => Mapping(
            date: i,
            title: m.title,
            amount: m.amount,
            debit: m.debit,
            credit: m.credit,
            direction: m.direction,
          ),
        ),
        column(
          tr('Description'),
          m.title,
          (i) => Mapping(
            date: m.date,
            title: i,
            amount: m.amount,
            debit: m.debit,
            credit: m.credit,
            direction: m.direction,
          ),
        ),
        column(
          tr('Amount (minus is money out)'),
          m.amount,
          (i) => Mapping(
            date: m.date,
            title: m.title,
            amount: i,
            direction: m.direction,
          ),
        ),
        column(
          tr('Money out'),
          m.debit,
          (i) =>
              Mapping(date: m.date, title: m.title, debit: i, credit: m.credit),
        ),
        column(
          tr('Money in'),
          m.credit,
          (i) =>
              Mapping(date: m.date, title: m.title, debit: m.debit, credit: i),
        ),
        SectionLabel(tr('Dates like 03/04 are')),
        Choices<DateOrder>(
          options: [for (final o in DateOrder.values) (o, tr(o.label))],
          value: _order,
          onChanged: (o) => setState(() => _order = o),
        ),
        SectionLabel(tr('Into account')),
        Choices<String>(
          options: [for (final a in _accounts) (a.id, a.name)],
          value: _account,
          onChanged: (a) => setState(() => _account = a),
        ),
        if (parsed != null &&
            parsed.rows.any(
              (r) => dayOf(r.day).compareTo(_since[_account] ?? '') < 0,
            ))
          CueSwitch(
            title: Text(tr('My balance already includes the older rows')),
            subtitle: Text(tr('Today’s balance stays as you entered it.')),
            value: _before,
            onChanged: (v) => setState(() => _before = v),
          ),
        if (parsed != null) ...[
          SectionLabel(
            tr('First rows'),
            trailing: parsed.unreadable == 0
                ? null
                : trf('{unreadable} unreadable', {
                    'unreadable': parsed.unreadable,
                  }),
          ),
          Panel(
            children: [
              for (final r in parsed.rows.take(3))
                ItemRow(
                  title: r.title.isEmpty ? tr('(no description)') : r.title,
                  subtitle: shortDay(dayOf(r.day)),
                  value:
                      '${r.income ? '+' : '−'}${widget.deps.money(r.amount)}',
                ),
            ],
          ),
        ],
      ],
    );
  }
}
