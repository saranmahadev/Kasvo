import 'dart:typed_data';

import 'package:kasvo/domain/reminders.dart';
import 'package:kasvo/feedback/cues.dart';
import 'package:kasvo/platform/device.dart';

class FakeDevice implements Device {
  final shared = <String>[];
  bool secure = false;
  bool biometrics = false;
  bool accept = true;
  int asked = 0;

  final saved = <String, Uint8List>{};
  Uint8List? picked;
  List<Reminder> reminders = [];
  String? launch;
  bool allowNotifications = true;

  final notified = <String>[];
  Uint8List? photo;
  Map<String, String> widgets = {};

  @override
  Future<void> updateWidgets(Map<String, String> values) async =>
      widgets = values;

  List<Map<String, Object?>> pdf = [];

  /// Every cue asked for, and whether it was to sound and be felt.
  final felt = <(Cue, bool, bool)>[];
  List<Cue> get cueNames => [for (final (c, _, _) in felt) c];

  @override
  Future<void> feel(
    Cue cue, {
    required bool sound,
    required bool haptic,
  }) async => felt.add((cue, sound, haptic));

  @override
  Future<Uint8List?> renderPdf(List<Map<String, Object?>> blocks) async {
    pdf = blocks;
    return Uint8List.fromList([37, 80, 68, 70]);
  }

  @override
  Future<Uint8List?> pickPhoto({
    required bool camera,
    bool square = false,
  }) async => photo;

  @override
  Future<void> notify(int id, String title, String body) async =>
      notified.add(title);

  @override
  Future<bool> requestNotifications() async => allowNotifications;

  @override
  Future<void> scheduleReminders(List<Reminder> all) async => reminders = all;

  @override
  Future<String?> takeLaunchAction() async {
    final action = launch;
    launch = null;
    return action;
  }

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

  /// Whether the phone has a browser, and how often it was sent there.
  bool browser = true;
  int policies = 0;

  @override
  Future<bool> openPrivacyPolicy() async {
    policies++;
    return browser;
  }

  @override
  Future<bool> biometricsAvailable() async => biometrics;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    return accept;
  }
}
