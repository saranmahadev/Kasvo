import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/profile.dart';
import '../design/widgets.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'avatar.dart';
import 'backgrounds_screen.dart';

/// Name, picture and card background.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.deps, required this.me});

  final Deps deps;
  final Profile me;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final _name = TextEditingController(text: widget.me.name);
  late int? _avatar = widget.me.avatar;
  late Uint8List? _photo = widget.me.photo;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    await widget.deps.ledger.setProfile(
      name: _name.text,
      avatar: _avatar,
      photo: _photo,
    );
    cues.play(Cue.saved);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Edit profile'),
    footer: BigButton(tr('Save'), key: const Key('save'), onPressed: _save),
    children: [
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
      Field(
        key: const Key('name'),
        label: tr('Your name'),
        controller: _name,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      Panel(
        children: [
          ItemRow(
            title: tr('Card background'),
            icon: Icons.wallpaper,
            onTap: () => push(context, BackgroundsScreen(deps: widget.deps)),
          ),
        ],
      ),
    ],
  );
}

/// A photo from the camera or gallery, or one of the drawn avatars.
class PictureChoice extends StatelessWidget {
  const PictureChoice({
    super.key,
    required this.deps,
    required this.name,
    required this.avatar,
    required this.photo,
    required this.onChanged,
  });

  final Deps deps;
  final String name;
  final int? avatar;
  final Uint8List? photo;
  final void Function(int? avatar, Uint8List? photo) onChanged;

  Future<void> _take(bool camera) async {
    final taken = await deps.device.pickPhoto(camera: camera, square: true);
    if (taken != null) onChanged(null, taken);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: Avatar(name: name, avatar: avatar, photo: photo, size: 96),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: () => _take(true),
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: Text(tr('Take a photo')),
          ),
          TextButton.icon(
            onPressed: () => _take(false),
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: Text(tr('Choose from gallery')),
          ),
          if (photo != null || avatar != null)
            TextButton(
              onPressed: () => onChanged(null, null),
              child: Text(tr('Remove picture')),
            ),
        ],
      ),
      SectionLabel(tr('Or pick an avatar')),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < avatarIcons.length; i++)
            IconButton(
              key: Key('avatar-$i'),
              tooltip: trf('Avatar {n}', {'n': '${i + 1}'}),
              isSelected: avatar == i,
              onPressed: () {
                cues.play(Cue.tick);
                onChanged(i, null);
              },
              icon: Avatar(avatar: i, size: 40),
            ),
        ],
      ),
    ],
  );
}
