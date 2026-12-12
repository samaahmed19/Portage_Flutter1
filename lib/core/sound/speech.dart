import 'speech_io.dart' if (dart.library.js_interop) 'speech_web.dart' as impl;

/// Phase 9: reads a game's words aloud. Web: the browser's own speech (no package). Android / iOS / Windows:
/// not available until a text-to-speech package is approved, so [Speech.available] is false there and the
/// parent reads the words.
class Speech {
  Speech._();

  static bool get available => impl.available;

  /// Speaks [text] (Arabic voice when the device has one); stops anything still speaking first.
  static void say(String text, {String lang = 'ar-EG'}) {
    if (text.trim().isEmpty) return;
    impl.say(text, lang);
  }

  static void stop() => impl.stop();
}
