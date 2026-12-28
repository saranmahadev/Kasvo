import 'package:flutter/services.dart';

/// What Kasvo asks of the phone. Faked in tests.
abstract class Device {
  /// Opens the system share sheet with [text].
  Future<void> shareText(String text);

  /// Blocks screenshots and the app-switcher preview.
  Future<void> setSecure(bool on);

  Future<bool> biometricsAvailable();

  /// True if the person passed the fingerprint or face check.
  Future<bool> authenticate(String reason);
}

/// Talks to `MainActivity.kt`.
class AndroidDevice implements Device {
  static const _channel = MethodChannel('kasvo/device');

  @override
  Future<void> shareText(String text) =>
      _channel.invokeMethod('shareText', {'text': text});

  @override
  Future<void> setSecure(bool on) =>
      _channel.invokeMethod('setSecure', {'on': on});

  @override
  Future<bool> biometricsAvailable() async =>
      await _channel.invokeMethod<bool>('biometricsAvailable') ?? false;

  @override
  Future<bool> authenticate(String reason) async =>
      await _channel.invokeMethod<bool>('authenticate', {'reason': reason}) ??
      false;
}
