import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';

import '../di/locator.dart';
import 'sound_out_io.dart' if (dart.library.js_interop) 'sound_out_web.dart' as out;

/// The moments that make a sound.
enum Fx {
  /// A small win: a plan activity marked done at home, a session recorded as done.
  success,

  /// A big win: a skill mastered, every plan activity done, a cycle finished.
  celebrate,

  /// Gentle "try again tomorrow" after "not done".
  encourage,

  /// A new notification arrived.
  notify,
}

/// A sound set: how each moment sounds. Notes are generated (no audio files in the app).
enum ToneSet { soft, bells, playful }

/// One note: frequency in Hz, start and length in seconds.
typedef Note = (double hz, double at, double len);

/// Sounds settings (on/off, volume, tone set, notification sound) remembered on this device and changed from
/// the profile page. The browser plays real notes (Web Audio, no package); Android / iOS / Windows play the
/// system click plus a short vibration until an audio package is approved.
class SoundFx {
  SoundFx._();

  static const _kOn = 'sound_on', _kVol = 'sound_volume', _kSet = 'sound_set', _kNotify = 'sound_notify';

  static final on = ValueNotifier<bool>(_read(_kOn, true));
  static final volume = ValueNotifier<double>(_read(_kVol, 0.6));
  static final toneSet = ValueNotifier<ToneSet>(ToneSet.values.asNameMap()[_read<String>(_kSet, 'soft')] ?? ToneSet.soft);
  static final notifySound = ValueNotifier<bool>(_read(_kNotify, true));

  /// True where real notes are played (web); elsewhere only the system click.
  static bool get richSupported => out.rich;

  static T _read<T>(String k, T fallback) {
    try {
      return sl<GetStorage>().read<T>(k) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static void _write(String k, Object v) {
    try {
      sl<GetStorage>().write(k, v);
    } catch (_) {}
  }

  static void setOn(bool v) {
    on.value = v;
    _write(_kOn, v);
  }

  static void setVolume(double v) {
    volume.value = v.clamp(0.0, 1.0);
    _write(_kVol, volume.value);
  }

  static void setToneSet(ToneSet v) {
    toneSet.value = v;
    _write(_kSet, v.name);
    play(Fx.success, force: true);
  }

  static void setNotifySound(bool v) {
    notifySound.value = v;
    _write(_kNotify, v);
  }

  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// Plays [fx] if sounds are on (and, for [Fx.notify], notification sounds too). [force] = the "Try" button.
  static void play(Fx fx, {bool force = false}) {
    if (!force && (!on.value || volume.value <= 0)) return;
    // Phase 8: one Sounds switch covers notifications too (the separate switch left the profile).
    // Two sounds in the same instant (a list refresh firing twice) would just be noise.
    final now = DateTime.now();
    if (!force && now.difference(_last) < const Duration(milliseconds: 250)) return;
    _last = now;
    try {
      out.play(notes(fx, toneSet.value), volume.value, wave(toneSet.value), fx);
    } catch (_) {
      // Sound is a nicety: never let it break the screen.
    }
  }

  static String wave(ToneSet s) => switch (s) { ToneSet.soft => 'sine', ToneSet.bells => 'triangle', ToneSet.playful => 'triangle' };

  /// The notes of each moment in each set (pure; unit-testable).
  static List<Note> notes(Fx fx, ToneSet s) {
    const c5 = 523.25, d5 = 587.33, e5 = 659.25, g5 = 783.99, a5 = 880.0, c6 = 1046.5, e6 = 1318.5, g4 = 392.0, a4 = 440.0;
    switch (s) {
      case ToneSet.soft:
        return switch (fx) {
          Fx.success => [(c5, 0.0, 0.18), (e5, 0.1, 0.18), (g5, 0.2, 0.3)],
          Fx.celebrate => [(c5, 0.0, 0.16), (e5, 0.12, 0.16), (g5, 0.24, 0.16), (c6, 0.36, 0.5), (g5, 0.5, 0.4)],
          Fx.encourage => [(g5, 0.0, 0.2), (e5, 0.16, 0.35)],
          Fx.notify => [(a5, 0.0, 0.15), (e5, 0.14, 0.3)],
        };
      case ToneSet.bells:
        return switch (fx) {
          Fx.success => [(e6, 0.0, 0.6), (c6, 0.12, 0.7)],
          Fx.celebrate => [(c6, 0.0, 0.5), (e6, 0.14, 0.5), (g5, 0.28, 0.5), (c6, 0.42, 0.9)],
          Fx.encourage => [(e5, 0.0, 0.5), (d5, 0.2, 0.7)],
          Fx.notify => [(e6, 0.0, 0.5), (e6, 0.22, 0.6)],
        };
      case ToneSet.playful:
        return switch (fx) {
          Fx.success => [(g4, 0.0, 0.09), (c5, 0.08, 0.09), (e5, 0.16, 0.09), (g5, 0.24, 0.18)],
          Fx.celebrate => [(c5, 0.0, 0.08), (e5, 0.07, 0.08), (g5, 0.14, 0.08), (c6, 0.21, 0.12), (g5, 0.33, 0.08), (c6, 0.41, 0.3)],
          Fx.encourage => [(a4, 0.0, 0.12), (c5, 0.1, 0.12), (a4, 0.2, 0.25)],
          Fx.notify => [(c6, 0.0, 0.08), (g5, 0.09, 0.08), (c6, 0.18, 0.14)],
        };
    }
  }
}
