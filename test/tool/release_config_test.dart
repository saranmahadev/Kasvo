import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  test('POL-6 own icon, launch colour and release signing', () {
    const res = 'android/app/src/main/res';
    expect(
      read('$res/mipmap-anydpi-v26/ic_launcher.xml'),
      contains('@drawable/ic_launcher_foreground'),
    );
    expect(read('$res/values/colors.xml'), contains('#123C32'));
    expect(
      read('$res/drawable-v21/launch_background.xml'),
      contains('@color/launch'),
    );
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('key.properties'));
    expect(read('android/.gitignore'), contains('key.properties'));
  });
}
