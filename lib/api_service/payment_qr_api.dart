import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Response returned by the `type: 2535` UPI, QR & bank payment details API.
class PaymentQrResponse {
  const PaymentQrResponse({
    required this.error,
    required this.errorMsg,
    required this.cid,
    required this.upiId,
    required this.qrUrl,
    this.accName = '',
    this.accNo = '',
    this.ifsc = '',
  });

  final bool error;
  final String errorMsg;
  final int cid;
  final String upiId;
  final String qrUrl;
  final String accName;
  final String accNo;
  final String ifsc;

  bool get hasBankDetails =>
      accName.isNotEmpty || accNo.isNotEmpty || ifsc.isNotEmpty;

  factory PaymentQrResponse.fromJson(Map<String, dynamic> json) {
    final dynamic rawCid = json['cid'];
    final int cid = rawCid is int
        ? rawCid
        : (rawCid is num
            ? rawCid.toInt()
            : int.tryParse(rawCid?.toString() ?? '') ?? 0);
    return PaymentQrResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      cid: cid,
      upiId: (json['upi_id'] ?? '').toString().trim(),
      qrUrl: (json['qr'] ?? '').toString().trim(),
      accName: (json['acc_name'] ?? '').toString().trim(),
      accNo: (json['acc_no'] ?? '').toString().trim(),
      ifsc: (json['ifsc'] ?? '').toString().trim(),
    );
  }
}

/// Thrown when fetching or downloading payment QR details fails.
class PaymentQrApiException implements Exception {
  const PaymentQrApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for society UPI ID and QR code details (`type: 2535`).
class PaymentQrApi {
  PaymentQrApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typePaymentQr = '2535';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches the live `upi_id` and `qr` image URL from `type: 2535`.
  Future<PaymentQrResponse> fetchPaymentQr({LoginUser? user}) async {
    if (DemoAccountHelper.isDemoActive(user)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[PaymentQrApi] Demo response: {cid: ${user?.cid ?? _defaultCid}, device_id: ${demoCtx.deviceId}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, type: $_typePaymentQr}',
      );
      return PaymentQrResponse.fromJson(DemoAccountHelper.demoPaymentQrJson);
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId = (user?.deviceId.trim().isNotEmpty ?? false)
        ? user!.deviceId.trim()
        : ctx.deviceId;
    final int cid = user?.cid ?? _defaultCid;

    final Map<String, String> body = <String, String>{
      'cid': cid.toString(),
      'device_id': deviceId,
      'lt': ctx.latitude,
      'ln': ctx.longitude,
      'type': _typePaymentQr,
    };

    debugPrint('[PaymentQrApi] POST $baseUrl');
    debugPrint('[PaymentQrApi] Request: $body');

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
      debugPrint('[PaymentQrApi] Network Error: $error');
      throw const PaymentQrApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[PaymentQrApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PaymentQrApiException(
        'Server returned an error (${response.statusCode}).',
      );
    }

    late Map<String, dynamic> decoded;
    try {
      final dynamic jsonBody = jsonDecode(response.body);
      if (jsonBody is! Map<String, dynamic>) {
        throw const FormatException('Unexpected JSON root');
      }
      decoded = jsonBody;
    } catch (_) {
      throw const PaymentQrApiException('Invalid response from server.');
    }

    final PaymentQrResponse parsed = PaymentQrResponse.fromJson(decoded);
    if (parsed.error) {
      throw PaymentQrApiException(
        parsed.errorMsg.isNotEmpty
            ? parsed.errorMsg
            : 'Failed to load payment QR details.',
      );
    }
    return parsed;
  }

  /// Downloads the QR image bytes from [qrUrl] for saving to the gallery.
  Future<Uint8List> downloadQrBytes(String qrUrl) async {
    final Uri? uri = Uri.tryParse(qrUrl.trim());
    if (uri == null || !uri.hasScheme) {
      throw const PaymentQrApiException('Invalid QR image URL.');
    }

    debugPrint('[PaymentQrApi] GET $uri');
    late http.Response response;
    try {
      response = await _client.get(uri).timeout(const Duration(seconds: 20));
    } catch (error) {
      debugPrint('[PaymentQrApi] Download Error: $error');
      throw const PaymentQrApiException(
        'Unable to download QR image. Please try again.',
      );
    }

    debugPrint(
      '[PaymentQrApi] Download (${response.statusCode}): ${response.bodyBytes.length} bytes',
    );
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        response.bodyBytes.isEmpty) {
      throw PaymentQrApiException(
        'Failed to download QR image (${response.statusCode}).',
      );
    }
    return response.bodyBytes;
  }
}
