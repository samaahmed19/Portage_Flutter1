import 'dart:typed_data';

import 'file_open_io.dart' if (dart.library.js_interop) 'file_open_web.dart' as impl;

class OpenedFile {
  const OpenedFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

/// Lets the person choose a document (Excel / CSV / PDF).
/// Web: the browser's own file dialog (no package). Other platforms: not available until a file
/// picker package is approved -- [isSupported] is false there and the screen says so.
Future<OpenedFile?> openFile(List<String> extensions) => impl.openFile(extensions);

bool get fileOpenSupported => impl.isSupported;
