import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_manifest.dart';

void main() {
  String manifest(String permission) =>
      '<manifest><uses-permission android:name="$permission"/></manifest>';

  test('FND-1 the release manifest has no forbidden permission', () {
    final xml = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(findForbiddenPermissions(xml), isEmpty);
  });

  test('FND-1 network and SMS permissions are caught', () {
    for (final p in [
      'android.permission.INTERNET',
      'android.permission.READ_SMS',
    ]) {
      expect(findForbiddenPermissions(manifest(p)), [p]);
    }
  });

  test('FND-1 Android cloud backup stays off', () {
    final xml = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(xml, contains('android:allowBackup="false"'));
  });
}
