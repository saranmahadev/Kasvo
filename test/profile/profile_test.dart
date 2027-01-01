import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/profile/background.dart';
import 'package:kasvo/profile/profile_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

/// A 1 by 1 PNG.
final pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
  'hgGAWjR9awAAAABJRU5ErkJggg==',
);

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

/// The share of pixels behind the card's words that the ink reads on.
Future<double> readable(Background b) async {
  const size = Size(340, 200);
  final recorder = ui.PictureRecorder();
  BackgroundPainter(b).paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(340, 200);
  final bytes = (await image.toByteData())!;
  var good = 0, all = 0;
  // Name, line under it and figures sit in the lower left.
  for (var y = 110; y < 188; y += 2) {
    for (var x = 16; x < 170; x += 2) {
      final i = (y * 340 + x) * 4;
      final c = Color.fromARGB(
        255,
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
      all++;
      if (_contrast(b.ink, c) >= 3) good++;
    }
  }
  return good / all;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PROF-2 36 backgrounds draw and read', () async {
    final all = await loadBackgrounds();
    expect(all, hasLength(36));
    expect({for (final b in all) b.id}, hasLength(36));
    final groups = {for (final b in all) b.group};
    expect(groups, hasLength(6));
    for (final g in groups) {
      expect(all.where((b) => b.group == g), hasLength(6), reason: g);
    }
    for (final b in all) {
      expect(await readable(b), greaterThan(0.93), reason: b.name);
    }
  });

  testWidgets('PROF-1 name, picture and greeting', (t) async {
    final h = Harness();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('profile')));
    await tapAndSettle(t, find.byKey(const Key('edit-profile')));
    await t.enterText(find.byKey(const Key('name')), 'Saran');
    await tapAndSettle(t, find.byKey(const Key('avatar-3')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(
      find.descendant(
        of: find.byType(ProfileCard),
        matching: find.text('Saran'),
      ),
      findsOneWidget,
    );
    expect(await h.ledger.setting('profile.avatar'), '3');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Hi, Saran'), findsOneWidget);
    await h.db.close();
  });

  testWidgets('PROF-3 background and photo are kept and backed up', (t) async {
    final h = Harness();
    h.device.photo = Uint8List.fromList(pixel);
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('profile')));
    await tapAndSettle(t, find.byKey(const Key('edit-profile')));
    await tapAndSettle(t, find.text('Choose from gallery'));
    await tapAndSettle(t, find.byKey(const Key('save')));
    await tapAndSettle(t, find.byKey(const Key('edit-profile')));
    await tapAndSettle(t, find.text('Card background'));
    await t.scrollUntilVisible(
      find.byKey(const Key('background-piggy')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapAndSettle(t, find.byKey(const Key('background-piggy')));
    expect(await h.ledger.setting('profile.background'), 'piggy');
    expect(await h.ledger.setting('profile.photo'), base64Encode(pixel));

    final file = await t.runAsync(
      () => makeBackup(h.ledger, 'a passphrase', rounds: 10),
    );
    final other = Harness();
    await t.runAsync(() => restoreBackup(other.ledger, file!, 'a passphrase'));
    expect(await other.ledger.setting('profile.background'), 'piggy');
    expect(await other.ledger.setting('profile.photo'), base64Encode(pixel));
    await h.db.close();
    await other.db.close();
  });

  testWidgets('PROF-4 PROF-5 every setting is on the profile', (t) async {
    final h = Harness();
    final bank = await h.ledger.addAccount(
      name: 'Old',
      type: AccountType.bank,
      opening: Money.zero,
    );
    await h.ledger.hideAccount(bank);
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    expect(find.byKey(const Key('manage')), findsNothing);
    await tapAndSettle(t, find.byKey(const Key('tab-home')));
    await tapAndSettle(t, find.byKey(const Key('profile')));
    for (final title in [
      'Payday',
      'Recurring bills',
      'Categories',
      'Hidden accounts',
      'Appearance',
      'Reminders',
      'Widgets and greetings',
      'Sound and touch',
      'Security',
      'Import CSV',
      'Export and backup',
    ]) {
      await t.scrollUntilVisible(find.text(title), 120);
      await tapAndSettle(t, find.text(title));
      expect(find.byType(BackButton), findsOneWidget, reason: title);
      await t.pageBack();
      await t.pumpAndSettle();
    }
    await t.scrollUntilVisible(find.text('Currency'), -200);
    expect(find.text('Language'), findsOneWidget);
    await h.db.close();
  });
}
