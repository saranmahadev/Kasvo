import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../app/deps.dart';
import '../data/pdf_report.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';
import 'period_picker.dart';

class PdfScreen extends StatefulWidget {
  const PdfScreen({super.key, required this.deps, required this.period});

  final Deps deps;
  final ReportPeriod period;

  @override
  State<PdfScreen> createState() => _PdfScreenState();
}

class _PdfScreenState extends State<PdfScreen> {
  bool _entries = false, _receipts = false, _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final deps = widget.deps;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await deps.device.renderPdf(
        await pdfBlocks(
          deps.ledger,
          from: widget.period.fromDay,
          to: widget.period.toDay,
          money: deps.money,
          entries: _entries,
          receipts: _receipts,
        ),
      );
      if (bytes != null &&
          await deps.device.saveFile(
            'kasvo-${widget.period.fileName}.pdf',
            bytes,
          )) {
        cues.play(Cue.saved);
        say(messenger, tr('Report saved'));
      }
    } on Exception catch (_) {
      refuse(messenger, tr('The report could not be made'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('PDF report'),
    footer: BigButton(
      tr('Save PDF'),
      key: const Key('save-pdf'),
      onPressed: _busy ? null : _save,
    ),
    children: [
      Panel(
        children: [ItemRow(title: tr('Period'), value: widget.period.label)],
      ),
      CueSwitch(
        title: Text(tr('Include every entry')),
        value: _entries,
        onChanged: (v) => setState(() => _entries = v),
      ),
      CueSwitch(
        title: Text(tr('Include receipt photos')),
        value: _receipts,
        onChanged: (v) => setState(() => _receipts = v),
      ),
      const SizedBox(height: 8),
      Text(tr('A PDF is not encrypted. Anyone with the file can read it.')),
      if (widget.deps.hideAmounts) ...[
        const SizedBox(height: 8),
        Text(tr('Amounts are hidden now, so the report hides them too.')),
      ],
    ],
  );
}
