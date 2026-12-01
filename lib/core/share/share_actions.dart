import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/l10n_ext.dart';
import '../widgets/states.dart';
import 'file_saver.dart';

/// Wraps any card so it can be copied (as text), captured (screenshot), downloaded (PNG), sent and printed.
/// Every important piece of information in the app sits in one of these.
///
/// The capture is an image of exactly what is on screen, so Arabic text prints correctly without
/// any PDF font work, and nothing is sent anywhere unless the person chooses "Send".
/// The buttons a [ShareableCard] may show under its content.
enum ShareAction { copy, screenshot, download, send, print }

class ShareableCard extends StatefulWidget {
  const ShareableCard({
    super.key,
    required this.child,
    required this.shareText,
    required this.fileName,
    this.onEdit,
    this.compact = false,
    this.actions = const {ShareAction.copy, ShareAction.screenshot, ShareAction.download, ShareAction.send, ShareAction.print},
  });

  final Widget child;

  /// Plain text used by Copy and Send.
  final String shareText;

  /// File name without extension, e.g. "child-ahmedxqz".
  final String fileName;
  final VoidCallback? onEdit;
  final bool compact;

  /// Phase 8: which secondary buttons appear (profiles drop copy and send, account cards keep copy and download).
  final Set<ShareAction> actions;

  @override
  State<ShareableCard> createState() => _ShareableCardState();
}

class _ShareableCardState extends State<ShareableCard> {
  final _boundary = GlobalKey();
  bool _busy = false;

  Future<Uint8List?> _capture() async {
    final ctx = _boundary.currentContext;
    final render = ctx?.findRenderObject();
    if (render is! RenderRepaintBoundary) return null;
    final ratio = MediaQuery.devicePixelRatioOf(context).clamp(2.0, 3.0);
    final image = await render.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) showMessage(context, context.l.actionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.shareText));
    if (mounted) showMessage(context, context.l.copied);
  }

  Future<void> _download() => _run(() async {
        final png = await _capture();
        if (png == null) throw StateError('capture');
        final where = await saveBytes(png, '${widget.fileName}.png', 'image/png');
        if (!mounted) return;
        showMessage(context, where == null ? context.l.actionFailed : context.l.savedTo(where));
      });

  Future<void> _screenshot() => _run(() async {
        final png = await _capture();
        if (png == null) throw StateError('capture');
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(ctx.l.screenshot),
            content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: Image.memory(png)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l.close)),
              FilledButton.icon(
                onPressed: () async {
                  final where = await saveBytes(png, '${widget.fileName}.png', 'image/png');
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) showMessage(context, where == null ? context.l.actionFailed : context.l.savedTo(where));
                },
                icon: const Icon(Icons.download),
                label: Text(ctx.l.download),
              ),
            ],
          ),
        );
      });

  Future<void> _send() => _run(() async {
        // Read the position before any await (the context must not be used across async gaps).
        final box = context.findRenderObject() as RenderBox?;
        final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
        final png = await _capture();
        await SharePlus.instance.share(ShareParams(
          text: widget.shareText,
          files: png == null ? null : [XFile.fromData(png, mimeType: 'image/png', name: '${widget.fileName}.png')],
          sharePositionOrigin: origin,
        ));
      });

  Future<void> _print() => _run(() async {
        final png = await _capture();
        if (png == null) throw StateError('capture');
        final doc = pw.Document();
        final image = pw.MemoryImage(png);
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
        ));
        final bytes = await doc.save();
        await Printing.layoutPdf(name: widget.fileName, onLayout: (_) async => bytes);
      });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final on = widget.actions;
    final actions = <(IconData, String, VoidCallback)>[
      if (widget.onEdit != null) (Icons.edit_outlined, l.edit, widget.onEdit!),
      if (on.contains(ShareAction.copy)) (Icons.copy_outlined, l.copy, _copy),
      if (on.contains(ShareAction.screenshot)) (Icons.photo_camera_outlined, l.screenshot, _screenshot),
      if (on.contains(ShareAction.download)) (Icons.download_outlined, l.download, _download),
      if (on.contains(ShareAction.send)) (Icons.send_outlined, l.send, _send),
      if (on.contains(ShareAction.print)) (Icons.print_outlined, l.print, _print),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      RepaintBoundary(
        key: _boundary,
        // A solid background, so the captured image is not transparent.
        child: ColoredBox(color: Theme.of(context).colorScheme.surface, child: widget.child),
      ),
      if (actions.isNotEmpty) const SizedBox(height: 8),
      if (actions.isNotEmpty) Wrap(
        alignment: WrapAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final a in actions)
            widget.compact
                ? IconButton(tooltip: a.$2, onPressed: _busy ? null : a.$3, icon: Icon(a.$1))
                : TextButton.icon(onPressed: _busy ? null : a.$3, icon: Icon(a.$1, size: 20), label: Text(a.$2)),
        ],
      ),
    ]);
  }
}
