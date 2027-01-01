import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../feedback/cue_widgets.dart';
import '../l10n/tr.dart';
import '../app/deps.dart';
import '../design/widgets.dart';
import '../lock/pin_pad.dart';

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key, required this.deps});

  final Deps deps;

  Future<(bool, bool, bool, String)> _load() async => (
    await deps.lock.enabled(),
    await deps.device.biometricsAvailable(),
    await deps.ledger.setting('lock.biometric') == 'yes',
    await deps.ledger.setting('lock.after') ?? '60',
  );

  Future<void> _setPin(BuildContext context) => push(
    context,
    SubPage(
      title: 'PIN',
      children: [
        Builder(
          builder: (context) => NewPin(
            onDone: (pin) async {
              Navigator.of(context).pop();
              await deps.lock.setPin(pin);
              cues.play(Cue.saved);
              deps.lockOn = true;
              await deps.ledger.changed();
            },
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Watch<(bool, bool, bool, String)>(
    on: deps.ledger,
    load: _load,
    builder: (context, data) {
      final (pin, available, biometric, after) = data;
      return SubPage(
        title: tr('Security'),
        children: [
          Text(
            tr(
              'Your data is encrypted on this phone. Kasvo has no network permission.',
            ),
          ),
          SectionLabel(tr('App lock')),
          Panel(
            children: [
              ItemRow(
                title: pin ? tr('Change PIN') : tr('Set a PIN'),
                icon: Icons.pin_outlined,
                onTap: () => _setPin(context),
              ),
              if (pin)
                ItemRow(
                  title: tr('Remove PIN'),
                  icon: Icons.lock_open,
                  onTap: () async {
                    await deps.lock.removePin();
                    cues.play(Cue.weighty);
                    deps.lockOn = false;
                    await deps.ledger.changed();
                  },
                ),
              if (pin && available)
                CueSwitch(
                  title: Text(tr('Fingerprint or face')),
                  value: biometric,
                  onChanged: (on) => deps.ledger.setSetting(
                    'lock.biometric',
                    on ? 'yes' : 'no',
                  ),
                ),
            ],
          ),
          if (pin) ...[
            SectionLabel(tr('Lock again after')),
            Choices<String>(
              options: [
                ('0', tr('At once')),
                ('60', tr('1 minute')),
                ('300', tr('5 minutes')),
              ],
              value: after,
              onChanged: deps.setLockAfter,
            ),
          ],
          SectionLabel(tr('Privacy')),
          Panel(
            children: [
              CueSwitch(
                title: Text(tr('Block screenshots')),
                subtitle: Text(tr('Also blanks the app-switcher preview')),
                value: deps.secureScreen,
                onChanged: deps.setSecureScreen,
              ),
              CueSwitch(
                title: Text(tr('Hide amounts')),
                subtitle: Text(tr('Shows dots in place of figures')),
                value: deps.hideAmounts,
                onChanged: deps.setHideAmounts,
              ),
            ],
          ),
        ],
      );
    },
  );
}
