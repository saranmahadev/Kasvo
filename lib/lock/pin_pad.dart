import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../design/tokens.dart';

/// Six digits; [onComplete] gets them and the pad clears.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.onComplete, this.message});

  final ValueChanged<String> onComplete;
  final String? message;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';

  void _press(String k) {
    cues.play(Cue.tick);
    setState(() {
      if (k == '<') {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_pin.length < 6) {
        _pin += k;
      }
    });
    if (_pin.length == 6) {
      final pin = _pin;
      setState(() => _pin = '');
      widget.onComplete(pin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: trf('{length} of 6 digits entered', {'length': _pin.length}),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  margin: const EdgeInsets.all(6),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? t.ink : Colors.transparent,
                    border: Border.all(color: t.ink),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 32,
          child: Text(widget.message ?? '', style: TextStyle(color: t.warn)),
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '<'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final k in row)
                SizedBox(
                  width: 88,
                  height: 60,
                  child: k.isEmpty
                      ? null
                      : InkWell(
                          key: Key('key-$k'),
                          onTap: () => _press(k),
                          customBorder: const CircleBorder(),
                          child: Center(
                            child: k == '<'
                                ? Icon(
                                    Icons.backspace_outlined,
                                    semanticLabel: tr('Delete'),
                                  )
                                : Text(k, style: const TextStyle(fontSize: 24)),
                          ),
                        ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Asks twice and returns the PIN once both match.
class NewPin extends StatefulWidget {
  const NewPin({super.key, required this.onDone});

  final ValueChanged<String> onDone;

  @override
  State<NewPin> createState() => _NewPinState();
}

class _NewPinState extends State<NewPin> {
  String? _first, _message;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        _first == null ? tr('Create a 6-digit PIN') : tr('Enter it again'),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      PinPad(
        message: _message,
        onComplete: (pin) {
          if (_first == pin) return widget.onDone(pin);
          if (_first != null) cues.play(Cue.refused);
          setState(() {
            _message = _first == null ? null : tr('They did not match');
            _first = _first == null ? pin : null;
          });
        },
      ),
    ],
  );
}
