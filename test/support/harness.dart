import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/app/deps.dart';
import 'package:kasvo/app/kasvo_app.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_device.dart';

/// Monday, 12 January 2026, as on the design boards.
final testNow = DateTime(2026, 1, 12, 14, 30);

class Harness {
  Harness({DateTime? now}) : now = now ?? testNow {
    var n = 0;
    db = AppDatabase(NativeDatabase.memory());
    ledger = Ledger(db, clock: () => this.now, newId: () => 'id${n++}');
    deps = Deps(
      ledger: ledger,
      device: device,
      pinRounds: 10,
      openBook: (id) async =>
          _books[id] ??= AppDatabase(NativeDatabase.memory()),
      deleteBook: (id) async => _books.remove(id),
    );
  }

  DateTime now;
  final _books = <String, AppDatabase>{};
  final device = FakeDevice();
  late final AppDatabase db;
  late final Ledger ledger;
  late final Deps deps;

  Future<void> start(WidgetTester tester, {bool setUp = true}) async {
    // A tap that misses fails the test instead of passing quietly.
    WidgetController.hitTestWarningShouldBeFatal = true;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await ledger.seedDefaults();
    if (setUp) await ledger.setSetting('setup.done', 'yes');
    await deps.load();
    await tester.pumpWidget(KasvoApp(deps: deps));
    await tester.pumpAndSettle();
  }
}

Future<void> typeKeys(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    await tapAndSettle(tester, find.byKey(Key('key-$k')));
  }
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  // The scroll has to be laid out before the tap can land.
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
