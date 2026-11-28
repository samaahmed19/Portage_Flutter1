import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ported from CS Gawda (lib/core/widgets/enter_submit_scope.dart), without its undo / redo shortcuts.
/// Placed once above the Navigator (MaterialApp.builder):
///  * Enter in a single-line field of an [AlertDialog] moves to the next field, and in the last one presses the
///    dialog's primary action (the last enabled button) -- the dialog's own validation still runs. Multi-line
///    fields keep Enter for a new line; a field that handles Enter itself (`onSubmitted`) is left alone.
///  * Esc is "one step back" when nothing else handled it: it first leaves a text field, then closes the page.
class KeyboardScope extends StatelessWidget {
  const KeyboardScope({super.key, required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final focusCtx = FocusManager.instance.primaryFocus?.context;
    final field = focusCtx?.findAncestorStateOfType<EditableTextState>();

    if (key == LogicalKeyboardKey.escape) {
      if (field != null) {
        FocusManager.instance.primaryFocus?.unfocus();
        return KeyEventResult.handled;
      }
      final nav = navigatorKey.currentState;
      if (nav != null && nav.canPop()) {
        nav.maybePop();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (key != LogicalKeyboardKey.enter && key != LogicalKeyboardKey.numpadEnter) return KeyEventResult.ignored;
    if (focusCtx == null || field == null) return KeyEventResult.ignored;
    final w = field.widget;
    if (w.maxLines != 1 || w.onSubmitted != null) return KeyEventResult.ignored;
    final value = field.currentTextEditingValue;
    if (value.composing.isValid && !value.composing.isCollapsed) return KeyEventResult.ignored; // IME composing

    Element? dialogEl;
    focusCtx.visitAncestorElements((e) {
      if (e.widget is AlertDialog) {
        dialogEl = e;
        return false;
      }
      return true;
    });
    if (dialogEl == null) return KeyEventResult.ignored;
    final dialog = dialogEl!.widget as AlertDialog;

    // The dialog's text fields in tree (= visual) order.
    final nodes = <FocusNode>[];
    void collect(Element e) {
      final ew = e.widget;
      if (ew is EditableText) nodes.add(ew.focusNode);
      e.visitChildren(collect);
    }

    dialogEl!.visitChildren(collect);
    final i = nodes.indexOf(w.focusNode);
    if (i >= 0 && i < nodes.length - 1) {
      nodes[i + 1].requestFocus();
      return KeyEventResult.handled;
    }
    for (final a in (dialog.actions ?? const <Widget>[]).reversed) {
      if (a is ButtonStyleButton) {
        a.onPressed?.call();
        // A disabled primary button (a save already running) swallows Enter too.
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(canRequestFocus: false, skipTraversal: true, onKeyEvent: _onKey, child: child);
}
