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

  /// Lets the person choose where to save; false if they cancel.
  Future<bool> saveFile(String name, Uint8List bytes);

  /// The chosen file's content, or null if they cancel.
  Future<Uint8List?> openFile();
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

  @override
  Future<bool> saveFile(String name, Uint8List bytes) async =>
      await _channel.invokeMethod<bool>('saveFile', {
        'name': name,
        'bytes': bytes,
      }) ??
      false;

  @override
  Future<Uint8List?> openFile() => _channel.invokeMethod<Uint8List>('openFile');
}
