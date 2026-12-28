import 'package:material_ui/material_ui.dart';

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
        title: 'Security',
        children: [
          const Text(
            'Your data is encrypted on this phone. Kasvo has no network '
            'permission.',
          ),
          const SectionLabel('App lock'),
          Panel(
            children: [
              ItemRow(
                title: pin ? 'Change PIN' : 'Set a PIN',
                icon: Icons.pin_outlined,
                onTap: () => _setPin(context),
              ),
              if (pin)
                ItemRow(
                  title: 'Remove PIN',
                  icon: Icons.lock_open,
                  onTap: () async {
                    await deps.lock.removePin();
                    deps.lockOn = false;
                    await deps.ledger.changed();
                  },
                ),
              if (pin && available)
                SwitchListTile(
                  title: const Text('Fingerprint or face'),
                  value: biometric,
                  onChanged: (on) => deps.ledger.setSetting(
                    'lock.biometric',
                    on ? 'yes' : 'no',
                  ),
                ),
            ],
          ),
          if (pin) ...[
            const SectionLabel('Lock again after'),
            Choices<String>(
              options: const [
                ('0', 'At once'),
                ('60', '1 minute'),
                ('300', '5 minutes'),
              ],
              value: after,
              onChanged: (v) => deps.ledger.setSetting('lock.after', v),
            ),
          ],
          const SectionLabel('Privacy'),
          Panel(
            children: [
              SwitchListTile(
                title: const Text('Block screenshots'),
                subtitle: const Text('Also blanks the app-switcher preview'),
                value: deps.secureScreen,
                onChanged: deps.setSecureScreen,
              ),
              SwitchListTile(
                title: const Text('Hide amounts'),
                subtitle: const Text('Shows dots in place of figures'),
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
