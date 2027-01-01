import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/app/licences.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  Future<Harness> open(WidgetTester t) async {
    final h = Harness();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('profile')));
    return h;
  }

  testWidgets('STORE-2 the policy opens in the browser', (t) async {
    final h = await open(t);
    await tapAndSettle(t, find.text('Privacy policy'));
    expect(h.device.policies, 1);
    expect(find.textContaining('kasvo.saranmahadev.in'), findsNothing);
  });

  testWidgets('STORE-2 without a browser the address is shown', (t) async {
    final h = await open(t);
    h.device.browser = false;
    await tapAndSettle(t, find.text('Privacy policy'));
    expect(
      find.text('Read it at kasvo.saranmahadev.in/privacy.html'),
      findsOneWidget,
    );
  });

  testWidgets('STORE-5 licences open from Profile', (t) async {
    await open(t);
    await tapAndSettle(t, find.text('Open-source licences'));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  test('STORE-5 the typeface has its licence', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    registerAppLicences();
    final all = await LicenseRegistry.licenses.toList();
    final inter = all.firstWhere((l) => l.packages.contains('Inter'));
    expect(
      inter.paragraphs.map((p) => p.text).join(' '),
      contains('SIL Open Font License'),
    );
  });
}
