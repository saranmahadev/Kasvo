import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/setup/sample.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import 'shots.dart';

void main() {
  for (final mode in ['light', 'dark']) {
    testWidgets('look $mode', (t) async {
      await fonts();
      final h = Harness();
      await h.ledger.seedDefaults();
      await loadSample(h.ledger);
      await h.ledger.setSetting('theme', mode);
      await h.start(t);
      await shot(t, 'home-$mode');
      await tapAndSettle(t, find.byKey(const Key('tab-activity')));
      await shot(t, 'activity-$mode');
      await tapAndSettle(t, find.byKey(const Key('tab-money')));
      await shot(t, 'money-$mode');
      await h.db.close();
    });
  }
}
