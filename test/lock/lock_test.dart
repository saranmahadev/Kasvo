import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/lock/lock_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  test('SEC-1 SEC-2 the PIN is hashed and wrong tries wait', () async {
    final h = Harness();
    final lock = h.deps.lock;
    expect(await lock.enabled(), isFalse);
    await lock.setPin('482913');
    expect(await h.ledger.setting('lock.pin'), isNot(contains('482913')));
    expect(await lock.check('482913'), isTrue);
    for (var i = 0; i < 5; i++) {
      expect(await lock.check('000000'), isFalse);
    }
    expect(await lock.waitSeconds(), 30);
    expect(await lock.check('482913'), isFalse, reason: 'still waiting');
    h.now = h.now.add(const Duration(seconds: 31));
    expect(await lock.check('000000'), isFalse);
    expect(await lock.waitSeconds(), 60);
    h.now = h.now.add(const Duration(seconds: 61));
    expect(await lock.check('482913'), isTrue);
    expect(await lock.waitSeconds(), 0);
    await lock.removePin();
    expect(await lock.enabled(), isFalse);
    await h.db.close();
  });

  void away(WidgetTester t) {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  }

  void back(WidgetTester t) {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }

  testWidgets('SEC-3 locked at start and after time away', (t) async {
    final h = Harness();
    await h.deps.lock.setPin('111111');
    await h.ledger.setSetting('lock.after', '60');
    await h.start(t);
    expect(find.text('Welcome back'), findsOneWidget);
    await typeKeys(t, '222222');
    expect(find.text('Wrong PIN'), findsOneWidget);
    await typeKeys(t, '111111');
    expect(find.text('Welcome back'), findsNothing);
    away(t);
    h.now = h.now.add(const Duration(seconds: 30));
    back(t);
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsNothing);
    away(t);
    h.now = h.now.add(const Duration(seconds: 61));
    back(t);
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('SEC-4 fingerprint unlocks when turned on', (t) async {
    final h = Harness()..device.biometrics = true;
    await h.deps.lock.setPin('111111');
    await h.ledger.setSetting('lock.biometric', 'yes');
    await h.start(t);
    expect(h.device.asked, 1);
    expect(find.text('Welcome back'), findsNothing);
  });

  testWidgets('SEC-5 SEC-6 block screenshots and hide amounts', (t) async {
    final h = Harness();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    await tapAndSettle(t, find.text('Security'));
    await tapAndSettle(t, find.text('Block screenshots'));
    expect(h.device.secure, isTrue);
    await tapAndSettle(t, find.text('Hide amounts'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('₹••••'), findsWidgets);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
  });

  test('SEC-2 the wait grows from 30 seconds', () {
    expect([4, 5, 6, 7].map(LockService.waitAfter), [0, 30, 60, 120]);
  });
}
