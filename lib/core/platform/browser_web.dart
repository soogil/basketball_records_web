import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

void downloadPng(Uint8List bytes, String filename) {
  final blob =
      web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/png'));
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  try {
    web.document.body!.append(anchor);
    anchor.click();
  } finally {
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }
}

void reloadClearingCookies() {
  for (final cookie in web.document.cookie.split(';')) {
    final name = cookie.split('=').first.trim();
    web.document.cookie = '$name=;expires=Thu, 01 Jan 1970 00:00:00 GMT;path=/';
  }
  web.window.location.reload();
}
