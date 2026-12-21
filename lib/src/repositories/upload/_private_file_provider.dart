import 'dart:convert';
import 'dart:typed_data';

import 'package:connect_x_sdk/src/utilities/_app_config.dart';
import 'package:connect_x_sdk/src/utilities/_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';

class PrivateFileProvider {
  static final _privateUrl = RegExp(r'/storage/private/([^/?#]+)/([^/?#]+)');

  static bool isPrivateFileUrl(String url) => _privateUrl.hasMatch(url);

  static Map<String, String>? parsePrivateFileUrl(String url) {
    final m = _privateUrl.firstMatch(url);
    if (m == null) return null;
    return {'objectName': m.group(1)!, 'fileId': m.group(2)!};
  }

  Future<Map<String, String>> _authHeader() async {
    final raw = await CoreServiceStorage().getItem(key: AppConfig.loginStorage);
    final token = (json.decode(raw ?? '{}') as Map)['access_token'] ?? '';
    return {'Authorization': 'Bearer $token'};
  }

  /// Upload ไฟล์ private → { url, fileId, name, type, ... }
  Future<Map<String, dynamic>> uploadPrivateFile({
    required PlatformFile file,
    required String objectName,
    required String fieldName,
  }) async {
    final uri = Uri.parse('${AppConfig.url}/connectx/api/storage/private/$objectName');
    final mime = lookupMimeType(file.path ?? file.name) ?? 'application/octet-stream';
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(await _authHeader())
      ..fields['fieldName'] = fieldName
      ..files.add(await http.MultipartFile.fromPath(
        'file',
        file.path!,
        filename: file.name,
        contentType: MediaType.parse(mime),
      ));
    final res = await request.send();
    final body = await res.stream.bytesToString();
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('Upload private file failed (${res.statusCode}): $body');
    }
    return json.decode(body) as Map<String, dynamic>;
  }

  /// Upload base64 image เป็น private file → { url, fileId, name, type, ... }
  Future<Map<String, dynamic>> uploadPrivateImageBase64({
    required String base64Image,
    required String objectName,
    required String fieldName,
  }) async {
    final uri = Uri.parse('${AppConfig.url}/connectx/api/storage/private/$objectName');
    final parts = base64Image.split(',');
    final mimeMatch = RegExp(r'data:([^;]+);').firstMatch(parts[0]);
    final mime = mimeMatch?.group(1) ?? 'image/jpeg';
    final ext = mime.split('/').last;
    final Uint8List bytes = base64Decode(parts.length > 1 ? parts[1] : parts[0]);
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(await _authHeader())
      ..fields['fieldName'] = fieldName
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: 'upload.$ext',
        contentType: MediaType.parse(mime),
      ));
    final res = await request.send();
    final body = await res.stream.bytesToString();
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('Upload private image failed (${res.statusCode}): $body');
    }
    return json.decode(body) as Map<String, dynamic>;
  }

  /// ดึงไฟล์ private → { bytes: Uint8List, name: String, mimeType: String }
  Future<Map<String, dynamic>> getPrivateFile({
    required String objectName,
    required String fileId,
  }) async {
    final uri = Uri.parse('${AppConfig.url}/connectx/api/storage/private/$objectName/$fileId');
    final res = await http.get(uri, headers: await _authHeader());
    if (res.statusCode != 200) {
      throw PrivateFileException(res.statusCode, 'Get private file failed');
    }
    final disposition = res.headers['content-disposition'] ?? '';
    final nameMatch = RegExp("filename\\*?=(?:UTF-8'')?[\"']?([^\"';\\n]+)").firstMatch(disposition);
    final name = nameMatch?.group(1)?.trim() ?? fileId;
    final mime = res.headers['content-type'] ?? 'application/octet-stream';
    return {'bytes': res.bodyBytes, 'name': name, 'mimeType': mime};
  }

  /// ลบไฟล์ private
  Future<void> deletePrivateFile({
    required String objectName,
    required String fileId,
  }) async {
    final uri = Uri.parse('${AppConfig.url}/connectx/api/storage/private/$objectName/$fileId');
    final res = await http.delete(uri, headers: await _authHeader());
    if (res.statusCode != 200 && res.statusCode != 204) {
      throw PrivateFileException(res.statusCode, 'Delete private file failed');
    }
  }
}

class PrivateFileException implements Exception {
  final int statusCode;
  final String message;
  PrivateFileException(this.statusCode, this.message);
  @override
  String toString() => 'PrivateFileException($statusCode): $message';
}
