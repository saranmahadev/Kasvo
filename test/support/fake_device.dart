import 'package:kasvo/platform/device.dart';

class FakeDevice implements Device {
  final shared = <String>[];

  @override
  Future<void> shareText(String text) async => shared.add(text);
}
