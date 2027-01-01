// The app icon: soft orbs, a pane of glass and three rising dots, after the icon
// of the sibling app Moment. Writes Android's adaptive icon layers.
//
//     dart run tool/make_icon.dart
//
// The numbers match lib/design/logo.dart, on a 512 unit square.
import 'dart:io';

const res = 'android/app/src/main/res';

/// Centre, radius, inner and outer colour of each orb.
const orbs = [
  (118, 124, 235, '8CE9C8', '20C997'),
  (440, 300, 205, '2E9E77', '087F5B'),
  (150, 468, 195, 'FBE3B4', 'F2C879'),
];

String circle(num x, num y, num r) =>
    'M${x - r},${y}a$r,$r 0 1,0 ${2 * r},0a$r,$r 0 1,0 ${-2 * r},0z';

String radial(String path, num x, num y, num r, List<(double, String)> stops) =>
    '''
        <path android:pathData="$path">
            <aapt:attr name="android:fillColor">
                <gradient android:type="radial" android:centerX="$x" android:centerY="$y" android:gradientRadius="$r">
${stops.map((s) => '                    <item android:offset="${s.$1}" android:color="#${s.$2}" />').join('\n')}
                </gradient>
            </aapt:attr>
        </path>''';

/// Growth: centre and radius of each dot, smallest first.
const dots = [(176, 316, 24), (232, 268, 30), (316, 208, 52)];

String growth(List<String> colors) => [
  for (final (i, (x, y, r)) in dots.indexed)
    '        <path android:pathData="${circle(x, y, r)}" '
        'android:fillColor="${colors[i]}" />',
].join('\n');

/// Android shows the middle two thirds of each 108dp layer, so the 512
/// square is drawn into the middle 72dp.
void vector(String name, String outside, String inside) {
  File('$res/drawable/$name.xml').writeAsStringSync('''
<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tool/make_icon.dart. Do not edit. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">$outside
    <group android:translateX="18" android:translateY="18" android:scaleX="0.140625" android:scaleY="0.140625">
$inside
    </group>
</vector>
''');
}

void main() {
  vector(
    'ic_launcher_background',
    '\n    <path android:pathData="M0,0h108v108h-108z" android:fillColor="#F6FAF8" />',
    [
      for (final (x, y, r, inner, outer) in orbs)
        radial(circle(x, y, r), x, y, r, [
          (0, 'E6$inner'),
          (0.6, 'BF$outer'),
          (1, '00$outer'),
        ]),
    ].join('\n'),
  );
  vector(
    'ic_launcher_foreground',
    '',
    [
      // The pane's shadow, then the pane and its bright edge.
      radial(circle(256, 270, 196), 256, 270, 196, [
        (0, '380B2A22'),
        (0.78, '2E0B2A22'),
        (1, '000B2A22'),
      ]),
      '        <path android:pathData="${circle(256, 256, 160)}" android:fillColor="#FFEFF6F2"\n'
          '            android:fillAlpha="0.86" android:strokeColor="#FFFFFF" android:strokeWidth="3" />',
      growth(['#0A5F49', '#087F5B', '#20C997']),
    ].join('\n'),
  );
  // Android 13 tints this one to match the wallpaper.
  vector(
    'ic_launcher_monochrome',
    '',
    growth(['#000000', '#000000', '#000000']),
  );
  File('$res/mipmap-anydpi-v26/ic_launcher.xml').writeAsStringSync('''
<?xml version="1.0" encoding="utf-8"?>
<!-- Written by tool/make_icon.dart. Do not edit. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
''');
}
