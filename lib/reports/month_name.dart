import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import '../l10n/tr.dart';

/// The short name of a month, as charts label it.
String shortMonth(DateTime d) =>
    tr(monthNames[d.month - 1]).characters.take(3).string;
