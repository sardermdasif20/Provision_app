import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Returns true after handing the export to the browser's download manager.
Future<bool> download(String name, String text, String type) async {
  final body = web.document.body;
  if (body == null) {
    throw UnsupportedError('The browser is not ready to download this export.');
  }
  final blob = web.Blob([text.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..hidden = true.toJS;
  try {
    body.append(link);
    link.click();
    return true;
  } finally {
    link.remove();
    Timer(const Duration(seconds: 2), () => web.URL.revokeObjectURL(url));
  }
}