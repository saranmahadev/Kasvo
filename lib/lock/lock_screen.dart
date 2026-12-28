import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../app/deps.dart';
import '../design/widgets.dart';
import 'pin_pad.dart';

/// Covers the whole app, so it uses no dialogs or routes.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.deps, required this.onUnlocked});

  final Deps deps;
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _message;
  bool _biometric = false, _forgot = false;

  @override
  void initState() {
    super.initState();
    _offerBiometric();
  }

  Future<void> _offerBiometric() async {
    final on =
        await widget.deps.ledger.setting('lock.biometric') == 'yes' &&
        await widget.deps.device.biometricsAvailable();
    if (!mounted || !on) return;
    setState(() => _biometric = true);
    await _useBiometric();
  }

  Future<void> _useBiometric() async {
    final ok = await widget.deps.device.authenticate(tr('Unlock Kasvo'));
    if (ok && mounted) widget.onUnlocked();
  }

  Future<void> _try(String pin) async {
    final ok = await widget.deps.lock.check(pin);
    final wait = await widget.deps.lock.waitSeconds();
    if (!mounted) return;
    if (ok) return widget.onUnlocked();
    cues.play(Cue.refused);
    setState(
      () => _message = wait > 0
          ? trf('Try again in {wait} seconds', {'wait': wait})
          : tr('Wrong PIN'),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Readable(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: _forgot
                ? Column(
                    children: [
                      Text(
                        tr(
                          'The PIN cannot be recovered. You can erase everything on this phone and set Kasvo up again, or restore a backup afterwards.',
                        ),
                      ),
                      const SizedBox(height: 16),
                      BigButton(
                        tr('Erase everything'),
                        quiet: true,
                        onPressed: () async {
                          cues.play(Cue.weighty);
                          await widget.deps.erase();
                          widget.onUnlocked();
                        },
                      ),
                      const SizedBox(height: 8),
                      BigButton(
                        tr('Back'),
                        onPressed: () => setState(() => _forgot = false),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Text(
                        tr('Welcome back'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(tr('Enter your PIN to unlock')),
                      const SizedBox(height: 16),
                      PinPad(onComplete: _try, message: _message),
                      if (_biometric)
                        TextButton.icon(
                          onPressed: _useBiometric,
                          icon: const Icon(Icons.fingerprint),
                          label: Text(tr('Use fingerprint')),
                        ),
                      TextButton(
                        onPressed: () => setState(() => _forgot = true),
                        child: Text(tr('Forgot PIN?')),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}
