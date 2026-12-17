import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Response returned by the `type: 2538` app version check API.
class AppVersionResponse {
  const AppVersionResponse({
    required this.error,
    required this.status,
    required this.updateRequired,
    required this.currentVersion,
    required this.latestVersion,
    required this.downloadUrl,
    required this.message,
    required this.uid,
  });

  final bool error;
  final String status;
  final bool updateRequired;
  final String currentVersion;
  final String latestVersion;
  final String downloadUrl;
  final String message;
  final String uid;

  factory AppVersionResponse.fromJson(Map<String, dynamic> json) {
    final String status = (json['status'] ?? '').toString().trim();
    final bool updateRequired = json['update_required'] == true ||
        status.toLowerCase() == 'update_required';
    return AppVersionResponse(
      error: json['error'] == true,
      status: status,
      updateRequired: updateRequired,
      currentVersion: (json['current_version'] ?? '').toString().trim(),
      latestVersion: (json['latest_version'] ?? '').toString().trim(),
      downloadUrl: (json['download_url'] ?? '').toString().trim(),
      message: (json['message'] ?? json['error_msg'] ?? '').toString().trim(),
      uid: (json['uid'] ?? '').toString().trim(),
    );
  }
}

/// Client for app version check (`type: 2538`) and native store launch.
class VersionApi {
  VersionApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
    this.versionLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String defaultCid = '83284898';
  static const String defaultVersion = '1.0.0';
  static const String _typeVersionCheck = '2538';
  static const MethodChannel _appInfoChannel = MethodChannel(
    'com.societyshareholder.app/app_info',
  );

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;
  final Future<String> Function()? versionLoader;

  /// Resolves the installed app version name (`versionName` on Android).
  static Future<String> getInstalledVersion() async {
    try {
      final String? version =
          await _appInfoChannel.invokeMethod<String>('getAppVersion');
      if (version != null && version.trim().isNotEmpty) {
        return version.trim();
      }
    } catch (_) {
      // Fall back to defaultVersion in test or unsupported environments.
    }
    return defaultVersion;
  }

  /// Opens [url] (e.g. Play Store listing) using the native platform viewer.
  static Future<bool> openDownloadUrl(String url) async {
    final String trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    try {
      final bool? launched = await _appInfoChannel.invokeMethod<bool>(
        'openUrl',
        <String, dynamic>{'url': trimmed},
      );
      return launched == true;
    } catch (error) {
      debugPrint('[VersionApi] Failed to open URL: $error');
      return false;
    }
  }

  /// Checks whether an app update is required via `type: 2538`.
  /// Returns `null` if the server is unreachable so offline launch isn't blocked.
  Future<AppVersionResponse?> checkVersion({
    String cid = defaultCid,
    String? version,
  }) async {
    try {
      final DeviceContext ctx =
          DeviceContextHelper.sanitize(await _deviceContextLoader());
      final String resolvedVersion = (version != null && version.trim().isNotEmpty)
          ? version.trim()
          : (versionLoader != null
              ? await versionLoader!()
              : await getInstalledVersion());

      final Map<String, String> body = <String, String>{
        'type': _typeVersionCheck,
        'cid': cid,
        'lt': ctx.latitude,
        'ln': ctx.longitude,
        'device_id': ctx.deviceId,
        'version': resolvedVersion.isNotEmpty ? resolvedVersion : defaultVersion,
      };

      debugPrint('[VersionApi] POST $baseUrl');
      debugPrint('[VersionApi] Request: $body');

      final String encodedBody = Uri(queryParameters: body).query;
      final http.Response response = await _client
          .post(
            Uri.parse(baseUrl),
            headers: const <String, String>{
              'Content-Type': 'application/x-www-form-urlencoded',
              'Accept': 'application/json',
            },
            body: encodedBody,
          )
          .timeout(const Duration(seconds: 8));

      debugPrint(
        '[VersionApi] Response (${response.statusCode}): ${response.body}',
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final dynamic jsonBody = jsonDecode(response.body);
      if (jsonBody is! Map<String, dynamic>) {
        return null;
      }

      final AppVersionResponse parsed = AppVersionResponse.fromJson(jsonBody);
      if (parsed.error) {
        return null;
      }
      return parsed;
    } catch (error) {
      debugPrint('[VersionApi] Version check skipped: $error');
      return null;
    }
  }
}
