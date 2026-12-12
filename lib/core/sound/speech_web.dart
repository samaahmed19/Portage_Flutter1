import 'package:web/web.dart' as web;

bool get available => true;

void say(String text, String lang) {
  final synth = web.window.speechSynthesis;
  synth.cancel();
  final u = web.SpeechSynthesisUtterance(text)
    ..lang = lang
    ..rate = 0.85
    ..pitch = 1.1;
  synth.speak(u);
}

void stop() => web.window.speechSynthesis.cancel();
