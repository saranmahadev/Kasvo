import 'package:flutter/services.dart';

import '../feedback/cues.dart';
import '../domain/reminders.dart';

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

  /// A photo from the camera or the gallery, made small and, if asked, cut
  /// square about its middle; null if cancelled.
  Future<Uint8List?> pickPhoto({required bool camera, bool square = false});

  /// A PDF drawn from lines of text and pictures.
  Future<Uint8List?> renderPdf(List<Map<String, Object?>> blocks);

  /// Gives the home screen widgets their words.
  Future<void> updateWidgets(Map<String, String> values);

  /// Answers an action by touch, sound or both.
  Future<void> feel(Cue cue, {required bool sound, required bool haptic});

  /// Shows a notification now.
  Future<void> notify(int id, String title, String body);

  /// Asks for permission to notify; true if allowed.
  Future<bool> requestNotifications();

  /// Replaces whatever was scheduled before.
  Future<void> scheduleReminders(List<Reminder> all);

  /// Opens the privacy policy in the phone's browser; false if there is none.
  /// Kasvo itself has no network permission.
  Future<bool> openPrivacyPolicy();

  /// What a shortcut, widget or tile asked for, once.
  Future<String?> takeLaunchAction();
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
  Future<bool> openPrivacyPolicy() async =>
      await _channel.invokeMethod<bool>('openPrivacyPolicy') ?? false;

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

  @override
  Future<Uint8List?> pickPhoto({required bool camera, bool square = false}) =>
      _channel.invokeMethod<Uint8List>('pickPhoto', {
        'camera': camera,
        'square': square,
      });

  @override
  Future<Uint8List?> renderPdf(List<Map<String, Object?>> blocks) =>
      _channel.invokeMethod<Uint8List>('renderPdf', {'blocks': blocks});

  @override
  Future<void> updateWidgets(Map<String, String> values) =>
      _channel.invokeMethod('updateWidgets', values);

  @override
  Future<void> feel(Cue cue, {required bool sound, required bool haptic}) =>
      _channel.invokeMethod('feel', {
        'cue': cue.name,
        'sound': sound,
        'haptic': haptic,
      });

  @override
  Future<void> notify(int id, String title, String body) =>
      _channel.invokeMethod('notify', {'id': id, 'title': title, 'body': body});

  @override
  Future<bool> requestNotifications() async =>
      await _channel.invokeMethod<bool>('requestNotifications') ?? false;

  @override
  Future<void> scheduleReminders(List<Reminder> all) =>
      _channel.invokeMethod('scheduleReminders', {
        'reminders': [
          for (final r in all)
            {
              'id': r.id,
              'at': r.at.millisecondsSinceEpoch,
              'title': r.title,
              'body': r.body,
            },
        ],
      });

  @override
  Future<String?> takeLaunchAction() =>
      _channel.invokeMethod<String>('takeLaunchAction');
}
