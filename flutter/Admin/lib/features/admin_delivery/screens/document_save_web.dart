// The URL points to an in-memory Blob, not to the protected API or a token.
// ignore: deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

Future<bool> saveProtectedDocument(Uint8List bytes, String fileName, String mimeType) async {
  final blob = html.Blob([bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)..download = fileName;
  anchor.click();
  Future<void>.delayed(const Duration(seconds: 2), () => html.Url.revokeObjectUrl(url));
  return true;
}
