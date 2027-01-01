import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  testWidgets('FND-8 switches between the four tabs', (t) async {
    await Harness().start(t);
    expect(find.byKey(const Key('screen-home')), findsOneWidget);
    for (final tab in ['activity', 'shared', 'money', 'home']) {
      await tapAndSettle(t, find.byKey(Key('tab-$tab')));
      expect(find.byKey(Key('screen-$tab')), findsOneWidget);
    }
  });

  testWidgets('FND-8 has an add button of at least 48 dp', (t) async {
    await Harness().start(t);
    final add = find.byKey(const Key('add'));
    expect(t.getSize(add).shortestSide, greaterThanOrEqualTo(48));
  });
}
