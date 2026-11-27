import 'dart:typed_data';

import 'file_saver_io.dart' if (dart.library.js_interop) 'file_saver_web.dart' as impl;

/// Saves bytes as a file: a browser download on the web, the Downloads (or Documents) folder elsewhere.
/// Returns where it went (file name on the web, full path on devices), or null when it failed.
Future<String?> saveBytes(Uint8List bytes, String fileName, String mimeType) => impl.saveBytes(bytes, fileName, mimeType);
