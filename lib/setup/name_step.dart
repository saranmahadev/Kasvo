import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/profile.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';
import '../profile/edit_profile.dart';
import 'steps.dart';

/// Who is this for? Both the name and the picture can wait.
class NameStep extends StatefulWidget {
  const NameStep({super.key, required this.deps, required this.onNext});

  final Deps deps;
  final VoidCallback onNext;

  @override
  State<NameStep> createState() => _NameStepState();
}

class _NameStepState extends State<NameStep> {
  final _name = TextEditingController();
  int? _avatar;
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    // Coming back to this step shows what was given.
    widget.deps.ledger.profile().then((me) {
      if (!mounted) return;
      setState(() {
        _name.text = me.name;
        _avatar = me.avatar;
        _photo = me.photo;
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    await widget.deps.ledger.setProfile(
      name: _name.text,
      avatar: _avatar,
      photo: _photo,
    );
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) => SetupStep(
    number: 1,
    title: tr('What should we call you?'),
    why: tr('It is only used to greet you, and stays on this phone.'),
    onContinue: _continue,
    onSkip: widget.onNext,
    children: [
      Field(
        key: const Key('name'),
        label: tr('Your name'),
        controller: _name,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      PictureChoice(
        deps: widget.deps,
        name: _name.text,
        avatar: _avatar,
        photo: _photo,
        onChanged: (avatar, photo) => setState(() {
          _avatar = avatar;
          _photo = photo;
        }),
      ),
    ],
  );
}
