import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// On a computer (web or desktop), switching the keyboard language (Alt+Shift, Win+Space...) can blur the
/// window for a moment, and the text field being typed in loses its focus with it. This puts the focus back
/// on that field when the focus went "nowhere" without a click or tap. (Ported from SalesERP phase 19.)
class FocusKeeper extends StatefulWidget {
  const FocusKeeper({super.key, required this.child});

  final Widget child;

  @override
  State<FocusKeeper> createState() => _FocusKeeperState();
}

class _FocusKeeperState extends State<FocusKeeper> {
  FocusNode? _lastText;
  DateTime _lastPointer = DateTime.fromMillisecondsSinceEpoch(0);
  AppLifecycleListener? _life;

  static bool get _enabled =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    FocusManager.instance.addListener(_onFocus);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    _life = AppLifecycleListener(onResume: _restoreSoon, onShow: _restoreSoon);
  }

  @override
  void dispose() {
    if (_enabled) {
      FocusManager.instance.removeListener(_onFocus);
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
      _life?.dispose();
    }
    super.dispose();
  }

  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent) _lastPointer = DateTime.now();
  }

  static bool _isText(FocusNode n) => n.context?.findAncestorWidgetOfExactType<EditableText>() != null;

  static bool _nowhere(FocusNode? f) => f == null || f is FocusScopeNode;

  void _onFocus() {
    final f = FocusManager.instance.primaryFocus;
    if (f != null && _isText(f)) {
      _lastText = f;
      return;
    }
    if (_lastText != null && _nowhere(f) && DateTime.now().difference(_lastPointer) > const Duration(milliseconds: 400)) {
      _restoreSoon();
    } else if (!_nowhere(f)) {
      _lastText = null;
    }
  }

  void _restoreSoon() => Future.delayed(const Duration(milliseconds: 120), _restore);

  void _restore() {
    final n = _lastText;
    if (!mounted || n == null || n.context == null || !n.canRequestFocus) return;
    if (!_nowhere(FocusManager.instance.primaryFocus)) return;
    if (DateTime.now().difference(_lastPointer) < const Duration(milliseconds: 400)) return;
    n.requestFocus();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
