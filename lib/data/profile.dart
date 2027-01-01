import 'dart:convert';
import 'dart:typed_data';

import '../domain/day.dart';
import 'ledger.dart';

/// Who the app belongs to, for the card and the greeting.
class Profile {
  const Profile({
    this.name = '',
    this.avatar,
    this.photo,
    this.background = 'kasvo-classic',
    this.since,
  });

  final String name;

  /// One of the drawn avatars, when there is no photo.
  final int? avatar;
  final Uint8List? photo;
  final String background;

  /// The day the first account was made.
  final String? since;
}

extension LedgerProfile on Ledger {
  Future<Profile> profile() async {
    final photo = await setting('profile.photo');
    final first = await db
        .customSelect('SELECT MIN(created_at) AS at FROM account')
        .getSingle();
    final at = first.readNullable<int>('at');
    return Profile(
      name: await setting('profile.name') ?? '',
      avatar: int.tryParse(await setting('profile.avatar') ?? ''),
      photo: photo == null || photo.isEmpty ? null : base64Decode(photo),
      background: await setting('profile.background') ?? 'kasvo-classic',
      since: at == null ? null : dayOf(DateTime.fromMillisecondsSinceEpoch(at)),
    );
  }

  /// A photo takes the place of an avatar, and the other way round.
  Future<void> setProfile({
    required String name,
    int? avatar,
    Uint8List? photo,
  }) async {
    await setSetting('profile.name', name.trim());
    await setSetting('profile.avatar', avatar?.toString() ?? '');
    await setSetting('profile.photo', photo == null ? '' : base64Encode(photo));
  }
}
