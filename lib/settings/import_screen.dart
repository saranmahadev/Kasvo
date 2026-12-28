import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/csv_transfer.dart';
import '../data/ledger.dart';
import '../design/widgets.dart';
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

  Future<void> _choose() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await widget.deps.device.openFile();
      if (bytes == null) return;
      final table = parseCsv(utf8.decode(bytes, allowMalformed: true));
      if (table.length < 2) return say(messenger, 'The file has no rows');
      final accounts = await widget.deps.ledger.accounts();
      if (accounts.isEmpty) return say(messenger, 'Add an account first');
      if (!mounted) return;
      setState(() {
        _table = table;
        _map = guessMapping(table.first);
        _accounts = accounts;
        _account = accounts.first.id;
      });
    } catch (_) {
      say(messenger, 'The file could not be read');
    }
  }

  Future<void> _import(List<ImportRow> rows) async {
    final done = await importRows(
      widget.deps.ledger,
      rows,
      accountId: _account!,
    );
    if (mounted) setState(() => _done = done);
  }

  @override
  Widget build(BuildContext context) {
    final table = _table;
    final done = _done;
    if (done != null) {
      return SubPage(
        title: 'Import done',
        footer: BigButton('Done', onPressed: () => Navigator.pop(context)),
        children: [
          Figure(
            caption: 'From your statement',
            value: 'Imported ${done.ids.length}',
            note: '${done.duplicates} already recorded, skipped',
          ),
          const SizedBox(height: 12),
          BigButton(
            'Undo this import',
            quiet: true,
            onPressed: () async {
              Navigator.pop(context);
              await undoImport(widget.deps.ledger, done);
            },
          ),
        ],
      );
    }
    if (table == null) {
      return SubPage(
        title: 'Import CSV',
        footer: BigButton('Choose a file', onPressed: _choose),
        children: const [
          Text(
            'Bring in a bank statement saved as CSV. Rows you already have are '
            'skipped, and you can undo the whole import.',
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
              const DropdownMenuItem(value: -1, child: Text('None')),
              for (final (i, name) in header.indexed)
                DropdownMenuItem(value: i, child: Text(name)),
            ],
            onChanged: (i) =>
                setState(() => _map = set(i == null || i < 0 ? null : i)),
          ),
        );
    final m = _map;
    return SubPage(
      title: 'Match the columns',
      footer: BigButton(
        'Import $count ${count == 1 ? 'row' : 'rows'}',
        onPressed: count == 0 ? null : () => _import(parsed!.rows),
      ),
      children: [
        column(
          'Date',
          m.date,
          (i) => Mapping(
            date: i,
            title: m.title,
            amount: m.amount,
            debit: m.debit,
            credit: m.credit,
          ),
        ),
        column(
          'Description',
          m.title,
          (i) => Mapping(
            date: m.date,
            title: i,
            amount: m.amount,
            debit: m.debit,
            credit: m.credit,
          ),
        ),
        column(
          'Amount (minus is money out)',
          m.amount,
          (i) => Mapping(date: m.date, title: m.title, amount: i),
        ),
        column(
          'Money out',
          m.debit,
          (i) =>
              Mapping(date: m.date, title: m.title, debit: i, credit: m.credit),
        ),
        column(
          'Money in',
          m.credit,
          (i) =>
              Mapping(date: m.date, title: m.title, debit: m.debit, credit: i),
        ),
        const SectionLabel('Dates like 03/04 are'),
        Choices<DateOrder>(
          options: [for (final o in DateOrder.values) (o, o.label)],
          value: _order,
          onChanged: (o) => setState(() => _order = o),
        ),
        const SectionLabel('Into account'),
        Choices<String>(
          options: [for (final a in _accounts) (a.id, a.name)],
          value: _account,
          onChanged: (a) => setState(() => _account = a),
        ),
        if (parsed != null) ...[
          SectionLabel(
            'First rows',
            trailing: parsed.unreadable == 0
                ? null
                : '${parsed.unreadable} unreadable',
          ),
          Panel(
            children: [
              for (final r in parsed.rows.take(3))
                ItemRow(
                  title: r.title.isEmpty ? '(no description)' : r.title,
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
