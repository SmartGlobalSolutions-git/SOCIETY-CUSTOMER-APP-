import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Response returned by the `type: 2529` Shareholder Certificate API.
class ShareCertificateResponse {
  const ShareCertificateResponse({
    required this.error,
    required this.message,
    required this.ledId,
    required this.memId,
    required this.name,
    required this.mobile,
    required this.printUrl,
  });

  final bool error;
  final String message;
  final int ledId;
  final String memId;
  final String name;
  final String mobile;
  final String printUrl;

  factory ShareCertificateResponse.fromJson(Map<String, dynamic> json) {
    final dynamic rawLedId = json['led_id'];
    final int ledId = rawLedId is int
        ? rawLedId
        : (rawLedId is num
            ? rawLedId.toInt()
            : int.tryParse(rawLedId?.toString() ?? '') ?? 0);
    return ShareCertificateResponse(
      error: json['error'] == true,
      message: (json['message'] ?? json['error_msg'] ?? '').toString().trim(),
      ledId: ledId,
      memId: (json['mem_id'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      mobile: (json['mobile'] ?? '').toString().trim(),
      printUrl: (json['print_url'] ?? '').toString().trim(),
    );
  }
}

/// Result of resolving `print_url` into displayable image bytes.
class CertificatePreviewResult {
  const CertificatePreviewResult({
    this.bytes,
    this.isDirectImage = false,
  });

  final Uint8List? bytes;
  final bool isDirectImage;
}

/// Holds both rendered image pages and raw PDF bytes downloaded from `print_url`.
class CertificateDownloadPayload {
  const CertificateDownloadPayload({
    this.pageImages = const <Uint8List>[],
    this.pdfBytes,
  });

  final List<Uint8List> pageImages;
  final Uint8List? pdfBytes;

  Uint8List? get firstImage =>
      pageImages.isNotEmpty ? pageImages.first : null;
}

/// Thrown when fetching or rendering the shareholder certificate fails.
class ShareCertificateApiException implements Exception {
  const ShareCertificateApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for fetching and rendering the Shareholder Certificate (`type: 2529`).
class ShareCertificateApi {
  ShareCertificateApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeShareCertificate = '2529';
  static const int _defaultCid = 83284898;
  static const MethodChannel _certificateChannel = MethodChannel(
    'com.societyshareholder.app/certificate',
  );

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches the shareholder certificate metadata and `print_url` (`type: 2529`).
  Future<ShareCertificateResponse> fetchShareCertificate({
    LoginUser? user,
    String? memId,
  }) async {
    if (DemoAccountHelper.isDemoActive(user)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[ShareCertificateApi] Demo response: {type: $_typeShareCertificate, cid: ${user?.cid ?? _defaultCid}, mem_id: ${DemoAccountHelper.demoMemId}, device_id: ${demoCtx.deviceId}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}}',
      );
      return ShareCertificateResponse.fromJson(
        DemoAccountHelper.demoShareCertificateJson,
      );
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId = (user?.deviceId.trim().isNotEmpty ?? false)
        ? user!.deviceId.trim()
        : ctx.deviceId;
    final int cid = (user != null && user.cid > 0) ? user.cid : _defaultCid;
    final String resolvedMemId = (memId != null && memId.trim().isNotEmpty)
        ? memId.trim()
        : (user?.displayMemberId ?? '');

    final Map<String, String> body = <String, String>{
      'type': _typeShareCertificate,
      'cid': cid.toString(),
      'mem_id': resolvedMemId,
      'device_id': deviceId,
      'lt': ctx.latitude,
      'ln': ctx.longitude,
    };

    debugPrint('[ShareCertificateApi] POST $baseUrl');
    debugPrint('[ShareCertificateApi] Request: $body');

    late http.Response response;
    try {
      final String encodedBody = Uri(queryParameters: body).query;
      response = await _client
          .post(
            Uri.parse(baseUrl),
            headers: const <String, String>{
              'Content-Type': 'application/x-www-form-urlencoded',
              'Accept': 'application/json',
            },
            body: encodedBody,
          )
          .timeout(const Duration(seconds: 20));
    } catch (error) {
      debugPrint('[ShareCertificateApi] Network error: $error');
      throw const ShareCertificateApiException(
        'Network error. Please check your internet connection.',
      );
    }

    debugPrint(
      '[ShareCertificateApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ShareCertificateApiException(
        'Server error (${response.statusCode}). Please try again.',
      );
    }

    late final Map<String, dynamic> jsonBody;
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected response');
      }
      jsonBody = decoded;
    } catch (_) {
      throw const ShareCertificateApiException(
        'Invalid response from server.',
      );
    }

    final ShareCertificateResponse parsed =
        ShareCertificateResponse.fromJson(jsonBody);
    if (parsed.error) {
      final String lowerMsg = parsed.message.toLowerCase();
      final String friendlyMessage = (lowerMsg.contains('invalid mem_id') ||
              lowerMsg.contains('invalid mem id') ||
              lowerMsg.contains('member not found') ||
              lowerMsg.contains('account not found') ||
              lowerMsg.contains('certificate not found'))
          ? 'Certificate not found'
          : (parsed.message.isNotEmpty
              ? parsed.message
              : 'Failed to load shareholder certificate.');
      throw ShareCertificateApiException(friendlyMessage);
    }
    return parsed;
  }

  static bool _looksLikePdf(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
  }

  /// Fetches [printUrl] and returns both raw PDF bytes (if any) and rendered
  /// PNG page images so Download and Share succeed even without image preview.
  Future<CertificateDownloadPayload> fetchCertificateDownloadPayload(
    String printUrl,
  ) async {
    final String trimmed = printUrl.trim();
    if (trimmed.isEmpty) {
      return const CertificateDownloadPayload();
    }

    try {
      final http.Response response = await _client
          .get(Uri.parse(trimmed))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final String contentType =
            (response.headers['content-type'] ?? '').toLowerCase();
        final Uint8List bodyBytes = response.bodyBytes;
        if (contentType.startsWith('image/') && bodyBytes.isNotEmpty) {
          return CertificateDownloadPayload(pageImages: <Uint8List>[bodyBytes]);
        }
        if ((contentType.contains('pdf') || _looksLikePdf(bodyBytes)) &&
            bodyBytes.isNotEmpty) {
          List<Uint8List> pages = const <Uint8List>[];
          try {
            final List<dynamic>? rendered = await _certificateChannel
                .invokeMethod<List<dynamic>>(
                  'renderPdfPages',
                  <String, dynamic>{'pdfBytes': bodyBytes},
                );
            if (rendered != null) {
              pages = rendered
                  .whereType<Uint8List>()
                  .where((Uint8List p) => p.isNotEmpty)
                  .toList();
            }
          } catch (error) {
            debugPrint('[ShareCertificateApi] PDF render skipped: $error');
          }
          return CertificateDownloadPayload(
            pageImages: pages,
            pdfBytes: bodyBytes,
          );
        }
      }
    } catch (error) {
      debugPrint('[ShareCertificateApi] HTTP fetch skipped: $error');
    }

    try {
      final Uint8List? rendered = await _certificateChannel
          .invokeMethod<Uint8List>(
            'renderUrlToImage',
            <String, dynamic>{'url': trimmed},
          );
      if (rendered != null && rendered.isNotEmpty) {
        return CertificateDownloadPayload(pageImages: <Uint8List>[rendered]);
      }
    } catch (error) {
      debugPrint('[ShareCertificateApi] Native render unavailable: $error');
    }
    return const CertificateDownloadPayload();
  }

  /// Fetches [printUrl] and returns PNG page images for display, download,
  /// and sharing.
  Future<List<Uint8List>> fetchCertificatePages(String printUrl) async {
    final CertificateDownloadPayload payload =
        await fetchCertificateDownloadPayload(printUrl);
    return payload.pageImages;
  }

  /// Resolves [printUrl] to displayable PNG/JPEG image bytes alongside whether
  /// [printUrl] directly returned an `image/*` payload.
  Future<CertificatePreviewResult> fetchCertificatePreview(
    String printUrl,
  ) async {
    final List<Uint8List> pages = await fetchCertificatePages(printUrl);
    if (pages.isNotEmpty) {
      return CertificatePreviewResult(bytes: pages.first, isDirectImage: true);
    }
    return const CertificatePreviewResult();
  }

  /// Resolves [printUrl] to displayable PNG/JPEG image bytes.
  Future<Uint8List?> fetchCertificateImage(String printUrl) async {
    final List<Uint8List> pages = await fetchCertificatePages(printUrl);
    return pages.isNotEmpty ? pages.first : null;
  }

  /// Saves PDF bytes to the device Downloads folder via native platform channel.
  static Future<bool> savePdfToDownloads({
    required Uint8List bytes,
    required String fileName,
  }) async {
    try {
      final bool? saved = await _certificateChannel.invokeMethod<bool>(
        'savePdfToDownloads',
        <String, dynamic>{
          'bytes': bytes,
          'fileName': fileName,
        },
      );
      return saved == true;
    } catch (error) {
      debugPrint('[ShareCertificateApi] Native PDF save failed: $error');
      return false;
    }
  }

  /// Opens the native Android Share sheet with [bytes] (or fallback [text]).
  static Future<bool> shareCertificate({
    Uint8List? bytes,
    required String fileName,
    String mimeType = 'image/png',
    required String text,
  }) async {
    try {
      final bool? launched = await _certificateChannel.invokeMethod<bool>(
        'shareCertificate',
        <String, dynamic>{
          'bytes': bytes,
          'fileName': fileName,
          'mimeType': mimeType,
          'text': text,
        },
      );
      return launched == true;
    } catch (error) {
      debugPrint('[ShareCertificateApi] Native share error: $error');
      return false;
    }
  }
}
