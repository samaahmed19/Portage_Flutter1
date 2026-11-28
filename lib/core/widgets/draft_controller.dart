import 'package:flutter/material.dart';

/// Ported from CS Gawda (lib/core/widgets/draft_controller.dart): a [TextEditingController] that remembers what was
/// typed when its form is closed WITHOUT saving (back, Esc, Cancel) and puts it back the next time the same form
/// opens. A draft is restored only when the form starts from the same initial value it was written for, drafts are
/// dropped as soon as a change is saved ([clearAll]), and they live in memory only (a refresh starts clean).
class DraftController extends TextEditingController {
  static final Map<String, (String, String)> _drafts = {};
  static int _generation = 0;

  final String _key;
  final String _initial;
  final int _bornAt = _generation;

  DraftController(this._key, [String? initial])
      : _initial = initial ?? '',
        super(text: _restore(_key, initial));

  static String? _restore(String key, String? initial) {
    final d = _drafts[key];
    if (d != null && d.$1 == (initial ?? '') && d.$2.isNotEmpty) return d.$2;
    return initial;
  }

  @override
  void dispose() {
    // A save happened while this form was open: its text is not a draft any more.
    if (_bornAt == _generation && text != _initial && text.trim().isNotEmpty) {
      _drafts[_key] = (_initial, text);
    } else {
      _drafts.remove(_key);
    }
    super.dispose();
  }

  /// Forget every remembered draft (a change was saved).
  static void clearAll() {
    _generation++;
    _drafts.clear();
  }
}
