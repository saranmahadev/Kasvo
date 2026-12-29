import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';

/// Drawn avatars: an icon on one of the category colours.
const avatarIcons = <IconData>[
  Icons.eco,
  Icons.savings,
  Icons.spa,
  Icons.rocket_launch,
  Icons.pets,
  Icons.wb_sunny,
  Icons.local_florist,
  Icons.sailing,
  Icons.emoji_nature,
  Icons.landscape,
  Icons.star,
  Icons.face,
];

/// The person's picture: a photo, a drawn avatar, or their initial.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    this.name = '',
    this.avatar,
    this.photo,
    this.size = 44,
  });

  final String name;
  final int? avatar;
  final Uint8List? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final i = avatar?.clamp(0, avatarIcons.length - 1);
    final (mark, tile) = i == null
        ? (t.ink, t.tint)
        : t.categories[i % t.categories.length];
    final drawn = i != null
        ? Icon(avatarIcons[i], size: size * 0.55, color: mark)
        : name.isEmpty
        ? Icon(Icons.person_outline, size: size * 0.55, color: mark)
        : Text(
            name.characters.first.toUpperCase(),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: size * 0.45,
              fontWeight: FontWeight.w700,
              color: mark,
            ),
          );
    Widget plain() => ColoredBox(
      color: tile,
      child: Center(child: drawn),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photo == null
            ? plain()
            : Image.memory(
                photo!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => plain(),
              ),
      ),
    );
  }
}
