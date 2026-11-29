import 'package:web/web.dart' as web;

import 'sound_fx.dart';

const bool rich = true;

web.AudioContext? _ctx;

/// Plays the notes with the browser's Web Audio (an oscillator per note with a short attack and a soft fade).
void play(List<Note> notes, double volume, String wave, Fx fx) {
  final ctx = _ctx ??= web.AudioContext();
  // Browsers start the audio "suspended" until the page has been touched; the first tap resumes it.
  if (ctx.state == 'suspended') ctx.resume();
  final now = ctx.currentTime;
  final peak = 0.25 * volume;
  for (final (hz, at, len) in notes) {
    final t = now + at;
    final osc = ctx.createOscillator()
      ..type = wave
      ..frequency.value = hz;
    final gain = ctx.createGain();
    gain.gain
      ..setValueAtTime(0.0001, t)
      ..linearRampToValueAtTime(peak, t + 0.012)
      ..exponentialRampToValueAtTime(0.0001, t + len);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(t);
    osc.stop(t + len + 0.05);
  }
}
