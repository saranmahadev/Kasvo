import 'dart:typed_data';

import 'package:kasvo/platform/device.dart';

class FakeDevice implements Device {
  final shared = <String>[];
  bool secure = false;
  bool biometrics = false;
  bool accept = true;
  int asked = 0;

  final saved = <String, Uint8List>{};
  Uint8List? picked;

  @override
  Future<bool> saveFile(String name, Uint8List bytes) async {
    saved[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> openFile() async => picked;

  @override
  Future<void> shareText(String text) async => shared.add(text);

  @override
  Future<void> setSecure(bool on) async => secure = on;

  @override
  Future<bool> biometricsAvailable() async => biometrics;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    return accept;
  }
}
