import 'package:flutter/services.dart';

/// Phase 8: a username typed by hand is stored exactly as the sign-in screen will read it: Latin digits
/// (Arabic-Indic and Persian digits converted), lower case, no spaces. Without this, "Sara 01" or "sara٠١"
/// were saved and then never matched at sign-in.
String normalizeUsernameInput(String v) {
  final b = StringBuffer();
  for (final r in v.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if (r == 0x20 || r == 0x09 || r == 0xA0) {
      continue;
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString().toLowerCase();
}

class UsernameInputFormatter extends TextInputFormatter {
  const UsernameInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = normalizeUsernameInput(newValue.text);
    if (text == newValue.text) return newValue;
    final end = normalizeUsernameInput(newValue.text.substring(0, newValue.selection.end.clamp(0, newValue.text.length))).length;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: end));
  }
}
