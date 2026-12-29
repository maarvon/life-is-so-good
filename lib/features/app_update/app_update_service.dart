import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// A published build newer than, or equal to, the one installed.
class AppUpdate {
  final int versionCode;
  final String versionName;
  final String notes;
  final Uri url;
  final String sha256;

  const AppUpdate({
    required this.versionCode,
    required this.versionName,
    required this.notes,
    required this.url,
    required this.sha256,
  });

  /// Throws [FormatException] for a manifest that is incomplete or that points
  /// at anything other than an https address.
  factory AppUpdate.fromJson(Map<String, dynamic> json) {
    final code = json['versionCode'];
    final name = json['versionName'];
    final url = Uri.tryParse('${json['url']}');
    final hash = '${json['sha256']}'.toLowerCase();
    if (code is! int ||
        name is! String ||
        url == null ||
        url.scheme != 'https' ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
      throw const FormatException('Invalid update manifest');
    }
    return AppUpdate(
      versionCode: code,
      versionName: name,
      notes: json['notes'] is String ? json['notes'] as String : '',
      url: url,
      sha256: hash,
    );
  }
}

/// Finds, downloads and hands over new versions of this app.
///
/// Nothing about the user is sent: both requests are plain GETs. Android is
/// the last gate — it refuses an APK not signed with the installed app's key,
/// and it always asks the user before installing.
class AppUpdateService {
  /// Set at build time with `--dart-define=UPDATE_MANIFEST_URL=…`. Empty in a
  /// build that has no update channel, which then hides the feature.
  static const manifestUrl = String.fromEnvironment('UPDATE_MANIFEST_URL');
  static const _channel = MethodChannel('com.lifeissogood/update');
  static final _log = Logger('AppUpdateService');

  final http.Client _client;
  final String _manifestUrl;
  final Future<int> Function() _installedVersionCode;
  final Future<Directory> Function() _cacheDirectory;

  AppUpdateService({
    http.Client? client,
    String manifestUrl = AppUpdateService.manifestUrl,
    Future<int> Function()? installedVersionCode,
    Future<Directory> Function()? cacheDirectory,
  }) : _client = client ?? http.Client(),
       _manifestUrl = manifestUrl,
       _installedVersionCode = installedVersionCode ?? _readVersionCode,
       _cacheDirectory = cacheDirectory ?? getTemporaryDirectory;

  static bool get isAvailable => Platform.isAndroid && manifestUrl.isNotEmpty;

  static Future<int> _readVersionCode() async =>
      int.parse((await PackageInfo.fromPlatform()).buildNumber);

  /// The published version when it is newer than the installed one, else null.
  /// Throws when the answer could not be obtained, so a caller never reports
  /// "up to date" because of a lost connection.
  Future<AppUpdate?> check() async {
    final response = await _client
        .get(Uri.parse(_manifestUrl), headers: {'Cache-Control': 'no-cache'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw HttpException('Update manifest answered ${response.statusCode}');
    }
    final update = AppUpdate.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
    return update.versionCode > await _installedVersionCode() ? update : null;
  }

  /// Downloads [update] and verifies its checksum. A file that does not match
  /// is deleted and never reaches the installer.
  Future<File> download(
    AppUpdate update, {
    void Function(double? progress)? onProgress,
  }) async {
    final dir = Directory('${(await _cacheDirectory()).path}/updates');
    // Leftovers of earlier updates, about 50 MB each.
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final file = File('${dir.path}/life-is-so-good-${update.versionCode}.apk');

    final response = await _client
        .send(http.Request('GET', update.url))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException('Update download answered ${response.statusCode}');
    }
    final total = response.contentLength;
    var received = 0;
    final sink = file.openWrite();
    try {
      await sink.addStream(
        response.stream.timeout(const Duration(seconds: 30)).map((chunk) {
          received += chunk.length;
          onProgress?.call(
            total == null || total == 0
                ? null
                : (received / total).clamp(0.0, 1.0),
          );
          return chunk;
        }),
      );
    } finally {
      await sink.close();
    }

    final actual = (await sha256.bind(file.openRead()).first).toString();
    if (actual != update.sha256) {
      _log.warning('Update checksum mismatch, discarding the download');
      file.deleteSync();
      throw const FormatException('Update checksum mismatch');
    }
    return file;
  }

  /// Whether Android lets this app open the installer. The user grants it once.
  Future<bool> canInstall() async =>
      await _channel.invokeMethod<bool>('canInstall') ?? false;

  Future<void> openInstallPermission() =>
      _channel.invokeMethod<void>('openInstallPermission');

  Future<void> install(File file) =>
      _channel.invokeMethod<void>('install', {'path': file.path});
}
