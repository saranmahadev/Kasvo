import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:kasvo/feedback/cues.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_device.dart';
import '../support/harness.dart';

Future<Harness> set(WidgetTester t) async {
  final h = Harness();
  await h.ledger.seedDefaults();
  await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(1000000),
  );
  await h.start(t);
  return h;
}

void main() {
  test('CUE-2 sounds never overlap', () {
    final device = FakeDevice();
    var now = DateTime(2026);
    final c = Cues()..attach(device, () => now);
    c.play(Cue.saved);
    c.play(Cue.saved);
    c.play(Cue.reward);
    c.play(Cue.cleared);
    now = now.add(const Duration(seconds: 1));
    c.play(Cue.saved);
    c.play(Cue.tick);
    expect(
      [for (final (_, sound, _) in device.felt) sound],
      [true, false, true, false, true, false],
    );
  });

  testWidgets('CUE-1 browsing is silent', (t) async {
    final h = await set(t);
    for (final tab in ['activity', 'shared', 'money', 'home']) {
      await tapAndSettle(t, find.byKey(Key('tab-$tab')));
    }
    await tapAndSettle(t, find.byKey(const Key('settings')));
    expect(h.device.felt, isEmpty);
  });

  testWidgets('CUE-1 logging, refusing and undoing', (t) async {
    final h = await set(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(h.device.cueNames, [Cue.refused]);
    h.device.felt.clear();
    await typeKeys(t, '12');
    expect(h.device.cueNames, [Cue.tick, Cue.tick]);
    h.device.felt.clear();
    // The refusal's message sits over Save until it leaves.
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('save')));
    // The first entry is also the first milestone, which replaces nothing.
    expect(h.device.cueNames, [Cue.saved, Cue.reward]);
    h.device.felt.clear();
    await tapAndSettle(t, find.text('Undo'));
    expect(h.device.cueNames, [Cue.undone]);
  });

  testWidgets('CUE-1 paying, deleting, and a reward only once', (t) async {
    final h = await set(t);
    final bank = (await h.ledger.accounts()).first.id;
    await h.ledger.addBill(
      name: 'Rent',
      amount: const Money(100000),
      frequency: Frequency.monthly,
      due: h.ledger.clock(),
      accountId: bank,
    );
    await t.pumpAndSettle();
    h.device.felt.clear();
    await tapAndSettle(t, find.text('Paid').first);
    expect(h.device.cueNames, contains(Cue.cleared));

    h.device.felt.clear();
    await cues.rewardOnce(h.ledger, 'goal.x', otherwise: Cue.saved);
    await cues.rewardOnce(h.ledger, 'goal.x', otherwise: Cue.saved);
    expect(h.device.cueNames, [Cue.reward, Cue.saved]);
  });

  testWidgets('CUE-3 each can be turned off', (t) async {
    final h = await set(t);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    await t.scrollUntilVisible(
      find.text('Sound and touch'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(t, find.text('Sound and touch'));
    await tapAndSettle(t, find.text('Sounds'));
    h.device.felt.clear();
    await tapAndSettle(t, find.text('Record saved'));
    expect(h.device.felt, [(Cue.saved, false, true)]);
    await tapAndSettle(t, find.text('Haptics'));
    h.device.felt.clear();
    await tapAndSettle(t, find.text('Record saved'));
    expect(h.device.felt, isEmpty);
  });
}
