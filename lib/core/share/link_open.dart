import 'package:flutter/services.dart';

import 'link_open_io.dart' if (dart.library.js_interop) 'link_open_web.dart' as impl;

/// Opens a contact link (WhatsApp, phone, mail, web page). Only http(s), mailto and tel are ever opened.
/// Web: a new browser tab (no package). Android / iOS / Windows: no URL package is installed yet, so the
/// link is copied and the caller says so ([openLink] returns false).
Future<bool> openLink(Uri uri) async {
  if (!const {'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) return false;
  if (impl.canOpen) return impl.open(uri);
  await Clipboard.setData(ClipboardData(text: _copyText(uri)));
  return false;
}

String _copyText(Uri uri) => switch (uri.scheme) {
      'mailto' || 'tel' => uri.path,
      _ => uri.toString(),
    };
