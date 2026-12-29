import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('PERF-2 a redraw does not read again', (t) async {
    final data = ChangeNotifier();
    var reads = 0;
    Widget screen(String asked, String drawn) => Directionality(
      textDirection: TextDirection.ltr,
      child: Watch<int>(
        on: data,
        of: asked,
        load: () async => ++reads,
        builder: (_, n) => Text('$drawn $n'),
      ),
    );
    await t.pumpWidget(screen('jan', 'a'));
    await t.pumpAndSettle();
    await t.pumpWidget(screen('jan', 'b'));
    await t.pumpAndSettle();
    expect(find.text('b 1'), findsOneWidget);
    await t.pumpWidget(screen('feb', 'b'));
    await t.pumpAndSettle();
    expect(reads, 2);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    data.notifyListeners();
    await t.pumpAndSettle();
    expect(reads, 3);
  });
}
