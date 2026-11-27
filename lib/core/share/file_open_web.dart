import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'file_open.dart';

const bool isSupported = true;

Future<OpenedFile?> openFile(List<String> extensions) {
  final completer = Completer<OpenedFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = extensions.map((e) => '.$e').join(',');
  input.style.display = 'none';
  web.document.body?.appendChild(input);

  void finish(OpenedFile? f) {
    if (!completer.isCompleted) completer.complete(f);
    input.remove();
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      final file = input.files?.item(0);
      if (file == null) {
        finish(null);
        return;
      }
      file.arrayBuffer().toDart.then(
            (buf) => finish(OpenedFile(file.name, buf.toDart.asUint8List())),
            onError: (Object _) => finish(null),
          );
    }).toJS,
  );
  input.addEventListener('cancel', ((web.Event _) => finish(null)).toJS);
  input.click();
  return completer.future;
}
