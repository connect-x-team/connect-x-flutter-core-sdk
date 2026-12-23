import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connect_x_sdk/connect_x_sdk_test.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Also run in a browser: flutter test --platform chrome
void main() {
  late http.Request sent;
  final file = PlatformFile(
      name: 'a.png', size: 5, bytes: Uint8List.fromList(utf8.encode('BYTES')));

  setUp(() => SharedPreferences.setMockInitialValues({
        'ConnectxLocalStorage':
            json.encode({'access_token': 'jwt', 'organizeId': 'org'}),
      }));

  Future<dynamic> run(Future<dynamic> Function() upload) => http.runWithClient(
      upload,
      () => MockClient((request) async {
            sent = request;
            return http.Response('{"url":"u"}', 201);
          }));

  void expectFileSent() {
    final body = latin1.decode(sent.bodyBytes);
    expect(body, contains('filename="a.png"'));
    expect(body.toLowerCase(), contains('content-type: image/png'));
    expect(body, contains('BYTES'));
  }

  test('public upload works without a file path', () async {
    final res = await run(() async =>
        await ConnectXMobileSDK().uploadFile(file: file, object: 'notes'));
    expect(res['url'], 'u');
    expect(sent.url.path, '/connectx/api/storage/uploadFile');
    expectFileSent();
  });

  test('private upload works without a file path', () async {
    final res = await run(() async => await ConnectXMobileSDK()
        .uploadPrivateFile(
            file: file, objectName: 'notes', fieldName: 'fileList'));
    expect(res['url'], 'u');
    expect(sent.url.path, '/connectx/api/storage/private/notes');
    expect(sent.headers['Authorization'], 'Bearer jwt');
    expectFileSent();
  });

  test('mobile still sends the file on disk', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/a.png';
    File(path).writeAsStringSync('BYTES');
    await run(() async => await ConnectXMobileSDK().uploadFile(
        file: PlatformFile(name: 'a.png', path: path, size: 5),
        object: 'notes'));
    expectFileSent();
  }, skip: kIsWeb);

  test('a file with neither path nor bytes fails clearly', () {
    expect(
        run(() async => await ConnectXMobileSDK().uploadFile(
            file: PlatformFile(name: 'a.png', size: 0), object: 'notes')),
        throwsArgumentError);
  });
}
