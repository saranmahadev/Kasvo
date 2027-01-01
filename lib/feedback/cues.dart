/// Sound and touch that answer what the person did. See
/// `specs/features/feedback.md`.
library;

import '../data/ledger.dart';
import '../platform/device.dart';

enum Cue {
  tick(0),
  undone(1, sounds: true),
  refused(1),
  weighty(1),
  saved(2, sounds: true),
  cleared(3, sounds: true),
  reward(4, sounds: true);

  const Cue(this.rank, {this.sounds = false});

  final int rank;
  final bool sounds;
}

/// Sounds never overlap: inside this, only a bigger cue is heard.
const _gap = Duration(milliseconds: 600);

class Cues {
  Device? _device;
  DateTime Function() _clock = DateTime.now;
  DateTime? _at;
  int _rank = 0;

  bool sound = true, haptic = true;

  void attach(Device device, DateTime Function() clock) {
    _device = device;
    _clock = clock;
    _at = null;
    sound = haptic = true;
  }

  void play(Cue cue) {
    var audible = sound && cue.sounds;
    if (audible) {
      final now = _clock();
      if (_at != null && now.difference(_at!) < _gap && cue.rank <= _rank) {
        audible = false;
      } else {
        _at = now;
        _rank = cue.rank;
      }
    }
    if (!audible && !haptic) return;
    // Feedback that fails is not worth an error.
    _device
        ?.feel(cue, sound: audible, haptic: haptic)
        .catchError((Object _) {});
  }

  /// The reward for [key], the first time only; otherwise [otherwise].
  Future<void> rewardOnce(Ledger ledger, String key, {Cue? otherwise}) async {
    if (await ledger.db.getSetting('cued.$key') == null) {
      await ledger.db.putSetting('cued.$key', 'yes');
      play(Cue.reward);
    } else if (otherwise != null) {
      play(otherwise);
    }
  }
}

final cues = Cues();
