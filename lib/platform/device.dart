import 'package:flutter/services.dart';

/// What Kasvo asks of the phone. Faked in tests.
abstract class Device {
  /// Opens the system share sheet with [text].
  Future<void> shareText(String text);
}

/// Talks to `MainActivity.kt`.
class AndroidDevice implements Device {
  static const _channel = MethodChannel('kasvo/device');

  @override
  Future<void> shareText(String text) =>
      _channel.invokeMethod('shareText', {'text': text});
}
