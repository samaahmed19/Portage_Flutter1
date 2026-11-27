import 'package:flutter/widgets.dart';

final _rtl = RegExp(r'[֐-ࣿיִ-﷿ﹰ-﻿]');
final _ltr = RegExp(r'[A-Za-z0-9]');

/// The direction of a piece of text from its first strong character (Arabic → RTL, Latin → LTR).
/// Returns null when the text has no strong character yet (keep the ambient direction).
TextDirection? directionOf(String text) {
  for (final ch in text.characters) {
    if (_rtl.hasMatch(ch)) return TextDirection.rtl;
    if (_ltr.hasMatch(ch)) return TextDirection.ltr;
  }
  return null;
}
