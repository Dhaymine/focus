import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Saving Excel files, the same way the backup feature saves its file:
///  * Android / iOS: the system "save" dialog receives the bytes and writes
///    them itself (no storage permission needed).
///  * Windows / Linux: the dialog only returns a path, so the file is written
///    here, and the .xlsx extension is guaranteed.
class ExcelTimetableFiles {
  const ExcelTimetableFiles._();

  /// Returns the saved path, or null when the user cancelled the dialog.
  /// Throws on a real I/O failure; the caller shows a message.
  static Future<String?> save({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final mobile = Platform.isAndroid || Platform.isIOS;
    var path = await FilePicker.platform.saveFile(
      dialogTitle: fileName,
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
      bytes: mobile ? bytes : null,
    );
    if (path == null) return null;
    if (!mobile) {
      if (!path.toLowerCase().endsWith('.xlsx')) path = '$path.xlsx';
      await File(path).writeAsBytes(bytes, flush: true);
    }
    return path;
  }
}
