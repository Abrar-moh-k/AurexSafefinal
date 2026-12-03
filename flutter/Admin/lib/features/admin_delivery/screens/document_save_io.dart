import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

Future<bool> saveProtectedDocument(Uint8List bytes, String fileName, String mimeType) async {
  // Android/iOS file_picker writes the supplied bytes; desktop implementations
  // return a selected path, so write the bytes only after a user chooses it.
  final mobile = Platform.isAndroid || Platform.isIOS;
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'حفظ وثيقة المندوب الخاصة',
    fileName: fileName,
    bytes: mobile ? bytes : null,
  );
  if (path == null) return false;
  if (!mobile) await File(path).writeAsBytes(bytes, flush: true);
  return true;
}
