import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/app/kasvo_app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('FND-8 switches between the four tabs', (t) async {
    await t.pumpWidget(const KasvoApp());
    expect(find.byKey(const Key('screen-home')), findsOneWidget);
    for (final tab in ['activity', 'shared', 'money', 'home']) {
      await t.tap(find.byKey(Key('tab-$tab')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(Key('screen-$tab')), findsOneWidget);
    }
  });

  testWidgets('FND-8 has an add button of at least 48 dp', (t) async {
    await t.pumpWidget(const KasvoApp());
    final add = find.byKey(const Key('add'));
    expect(t.getSize(add).shortestSide, greaterThanOrEqualTo(48));
    await t.tap(add);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('next phase'), findsOneWidget);
  });
}
