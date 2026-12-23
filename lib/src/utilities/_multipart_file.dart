import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';

/// Browsers have no file path ([PlatformFile.path] throws there), so send the
/// picked bytes instead. Elsewhere the file is still streamed from disk.
Future<http.MultipartFile> multipartFromPlatformFile(PlatformFile file) async {
  final path = kIsWeb ? null : file.path;
  final contentType = MediaType.parse(
      lookupMimeType(path ?? file.name) ?? 'application/octet-stream');
  if (path != null) {
    return http.MultipartFile.fromPath('file', path,
        filename: file.name, contentType: contentType);
  }
  final bytes = file.bytes;
  if (bytes == null) {
    throw ArgumentError(
        'File "${file.name}" has no bytes. Pick it with withData: true.');
  }
  return http.MultipartFile.fromBytes('file', bytes,
      filename: file.name, contentType: contentType);
}
