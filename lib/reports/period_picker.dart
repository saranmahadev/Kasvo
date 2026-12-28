import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../design/widgets.dart';
import '../domain/day.dart';
import '../l10n/tr.dart';

enum Span {
  month('Month'),
  quarter('Quarter'),
  year('Year'),
  custom('Dates');

  const Span(this.label);
  final String label;
}

/// The days a report covers.
class ReportPeriod {
  const ReportPeriod(this.span, this.from, this.to);

  factory ReportPeriod.of(Span span, DateTime day) => switch (span) {
    Span.quarter => ReportPeriod(
      span,
      DateTime(day.year, (day.month - 1) ~/ 3 * 3 + 1),
      DateTime(day.year, (day.month - 1) ~/ 3 * 3 + 4, 0),
    ),
    Span.year => ReportPeriod(
      span,
      DateTime(day.year),
      DateTime(day.year, 12, 31),
    ),
    _ => ReportPeriod(
      span,
      DateTime(day.year, day.month),
      DateTime(day.year, day.month + 1, 0),
    ),
  };

  final Span span;
  final DateTime from, to;

  String get fromDay => dayOf(from);
  String get toDay => dayOf(to);

  ReportPeriod get before => switch (span) {
    Span.custom => ReportPeriod(
      span,
      DateTime(
        from.year,
        from.month,
        from.day -
            DateTime.utc(
              to.year,
              to.month,
              to.day,
            ).difference(DateTime.utc(from.year, from.month, from.day)).inDays -
            1,
      ),
      DateTime(from.year, from.month, from.day - 1),
    ),
    _ => ReportPeriod.of(span, DateTime(from.year, from.month, from.day - 1)),
  };

  ReportPeriod get after =>
      ReportPeriod.of(span, DateTime(to.year, to.month, to.day + 1));

  String get label => switch (span) {
    Span.month => monthLabel(from),
    Span.quarter => 'Q${(from.month - 1) ~/ 3 + 1} ${from.year}',
    Span.year => '${from.year}',
    Span.custom => '${shortDay(fromDay)} – ${shortDay(toDay)}',
  };

  String get fileName => switch (span) {
    Span.month => fromDay.substring(0, 7),
    Span.custom => '$fromDay-$toDay',
    _ => label.replaceAll(' ', '-'),
  };
}

class PeriodPicker extends StatelessWidget {
  const PeriodPicker({
    super.key,
    required this.value,
    required this.now,
    required this.onChanged,
  });

  final ReportPeriod value;
  final DateTime now;
  final ValueChanged<ReportPeriod> onChanged;

  Future<void> _span(BuildContext context, Span span) async {
    if (span != Span.custom) return onChanged(ReportPeriod.of(span, now));
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 1),
      initialDateRange: DateTimeRange(start: value.from, end: value.to),
    );
    if (range != null) {
      onChanged(ReportPeriod(span, range.start, range.end));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Choices<Span>(
        options: [for (final s in Span.values) (s, tr(s.label))],
        value: value.span,
        onChanged: (s) => _span(context, s),
      ),
      Row(
        children: [
          IconButton(
            tooltip: tr('Earlier'),
            onPressed: value.span == Span.custom
                ? null
                : () {
                    cues.play(Cue.tick);
                    onChanged(value.before);
                  },
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              value.label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: tr('Later'),
            onPressed: value.span == Span.custom
                ? null
                : () {
                    cues.play(Cue.tick);
                    onChanged(value.after);
                  },
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    ],
  );
}
