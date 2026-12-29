import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opennutritracker/features/app_update/app_update_service.dart';

void main() {
  final apk = utf8.encode('pretend apk');
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('update_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Map<String, dynamic> manifest({int code = 101, String? hash, String? url}) => {
    'versionCode': code,
    'versionName': '1.0.1',
    'notes': 'Hábitos',
    'url': url ?? 'https://example.com/app.apk',
    'sha256': hash ?? sha256.convert(apk).toString(),
  };

  AppUpdateService service(Map<String, dynamic> json, {int status = 200}) =>
      AppUpdateService(
        manifestUrl: 'https://example.com/latest.json',
        installedVersionCode: () async => 100,
        cacheDirectory: () async => dir,
        client: MockClient(
          (r) async => r.url.path.endsWith('.json')
              ? http.Response.bytes(utf8.encode(jsonEncode(json)), status)
              : http.Response.bytes(apk, 200),
        ),
      );

  test('offers a newer version, with its notes intact', () async {
    final update = await service(manifest()).check();
    expect(update!.versionName, '1.0.1');
    expect(update.notes, 'Hábitos');
  });

  test('offers nothing for the installed or an older version', () async {
    expect(await service(manifest(code: 100)).check(), isNull);
    expect(await service(manifest(code: 99)).check(), isNull);
  });

  test('a failed check throws instead of reading as up to date', () {
    expect(service(manifest(), status: 404).check(), throwsException);
  });

  test('refuses an address that is not https', () {
    expect(
      service(manifest(url: 'http://example.com/app.apk')).check(),
      throwsFormatException,
    );
  });

  test('downloads a verified file and reports progress', () async {
    final s = service(manifest());
    double? last;
    final file = await s.download(
      (await s.check())!,
      onProgress: (p) => last = p,
    );
    expect(file.readAsBytesSync(), apk);
    expect(last, 1.0);
  });

  test('deletes a file whose checksum does not match', () async {
    final s = service(manifest(hash: 'a' * 64));
    await expectLater(s.download((await s.check())!), throwsFormatException);
    expect(Directory('${dir.path}/updates').listSync(), isEmpty);
  });
}
