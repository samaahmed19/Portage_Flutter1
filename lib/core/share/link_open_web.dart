import 'package:web/web.dart' as web;

const bool canOpen = true;

Future<bool> open(Uri uri) async {
  web.window.open(uri.toString(), '_blank', 'noopener,noreferrer');
  return true;
}
