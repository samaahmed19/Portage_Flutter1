import 'package:flutter/material.dart';

import '../utils/l10n_ext.dart';
import 'states.dart';

class FormStepItem {
  const FormStepItem({required this.title, required this.icon, required this.child, this.validate});

  final String title;
  final IconData icon;
  final Widget child;

  /// Extra check beyond the step's form validators; return an error message to block "Next".
  final String? Function()? validate;
}

/// Multi-step form used for every long input in the app.
/// All steps stay mounted in an IndexedStack, so validation reaches every field (a lazy list would skip
/// fields that are off screen); errors show in a bar above the buttons, not in a SnackBar that covers them.
class FormStepper extends StatefulWidget {
  const FormStepper({
    super.key,
    required this.steps,
    required this.onFinish,
    required this.finishLabel,
    this.header,
  });

  final List<FormStepItem> steps;

  /// Runs on the last step after validation; return an error message to show, or null on success.
  final Future<String?> Function() onFinish;
  final String finishLabel;
  final Widget? header;

  @override
  State<FormStepper> createState() => _FormStepperState();
}

class _FormStepperState extends State<FormStepper> {
  late final List<GlobalKey<FormState>> _keys = List.generate(widget.steps.length, (_) => GlobalKey<FormState>());
  int _index = 0;
  bool _busy = false;
  String? _error;

  bool _validate(int i) {
    final formOk = _keys[i].currentState?.validate() ?? true;
    final extra = widget.steps[i].validate?.call();
    setState(() => _error = extra);
    return formOk && extra == null;
  }

  Future<void> _next() async {
    if (!_validate(_index)) return;
    if (_index < widget.steps.length - 1) {
      setState(() => _index++);
      return;
    }
    // Last step: make sure every earlier step is still valid, jump to the first that is not.
    for (var i = 0; i < widget.steps.length; i++) {
      if (!_validate(i)) {
        setState(() => _index = i);
        return;
      }
    }
    setState(() => _busy = true);
    final err = await widget.onFinish();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  void _goTo(int i) {
    if (i < _index || _validate(_index)) setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final last = _index == widget.steps.length - 1;
    return Column(children: [
      if (widget.header != null) widget.header!,
      StepStrip(steps: widget.steps, index: _index, onTap: _goTo),
      const SizedBox(height: 8),
      Expanded(
        child: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < widget.steps.length; i++)
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Form(key: _keys[i], child: widget.steps[i].child),
                  ),
                ),
              ),
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FormErrorBar(message: _error),
              Row(children: [
                if (_index > 0)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => setState(() { _index--; _error = null; }),
                    icon: const Icon(Icons.arrow_back),
                    label: Text(l.back),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _busy ? null : _next,
                  icon: _busy
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(last ? Icons.check : Icons.arrow_forward),
                  label: Text(last ? widget.finishLabel : l.next),
                ),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// The step header: numbered circles joined by a line; finished steps get a check mark.
class StepStrip extends StatelessWidget {
  const StepStrip({super.key, required this.steps, required this.index, this.onTap});

  final List<FormStepItem> steps;
  final int index;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Container(width: wide ? 40 : 18, height: 2, color: i <= index ? scheme.primary : scheme.outlineVariant),
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap == null ? null : () => onTap!(i),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < index ? scheme.primary : (i == index ? scheme.primaryContainer : scheme.surfaceContainerHighest),
                    border: Border.all(color: i <= index ? scheme.primary : scheme.outlineVariant, width: 2),
                  ),
                  child: Icon(i < index ? Icons.check : steps[i].icon, size: 18,
                      color: i < index ? scheme.onPrimary : (i == index ? scheme.primary : scheme.onSurfaceVariant)),
                ),
                if (wide || i == index) ...[
                  const SizedBox(width: 8),
                  Text(steps[i].title,
                      style: TextStyle(fontWeight: i == index ? FontWeight.w600 : FontWeight.w400,
                          color: i == index ? scheme.onSurface : scheme.onSurfaceVariant)),
                ],
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}
