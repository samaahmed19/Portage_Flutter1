import 'package:flutter/services.dart';

import 'sound_fx.dart';

const bool rich = false;

/// Android / iOS / Windows without an audio package: the system click (or alert for notifications) and a
/// short vibration where the device has one. Real notes need an audio package (not added: asked first).
void play(List<Note> notes, double volume, String wave, Fx fx) {
  SystemSound.play(fx == Fx.notify ? SystemSoundType.alert : SystemSoundType.click);
  switch (fx) {
    case Fx.celebrate:
      HapticFeedback.mediumImpact();
    case Fx.success || Fx.notify:
      HapticFeedback.lightImpact();
    case Fx.encourage:
      HapticFeedback.selectionClick();
  }
}
