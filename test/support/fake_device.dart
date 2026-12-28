import 'package:kasvo/platform/device.dart';

class FakeDevice implements Device {
  final shared = <String>[];
  bool secure = false;
  bool biometrics = false;
  bool accept = true;
  int asked = 0;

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
