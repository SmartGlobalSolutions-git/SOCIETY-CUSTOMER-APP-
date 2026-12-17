import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Response returned by the `type: 2536` upload payment proof API.
class PaymentProofResponse {
  const PaymentProofResponse({
    required this.error,
    required this.errorMsg,
    required this.id,
    required this.ledId,
    required this.proofImg,
  });

  final bool error;
  final String errorMsg;
  final int id;
  final int ledId;
  final String proofImg;

  factory PaymentProofResponse.fromJson(Map<String, dynamic> json) {
    return PaymentProofResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      id: _parseInt(json['id']),
      ledId: _parseInt(json['led_id']),
      proofImg: (json['proof_img'] ?? '').toString().trim(),
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// Thrown when uploading a payment proof screenshot (`type: 2536`) fails.
class PaymentProofApiException implements Exception {
  const PaymentProofApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for uploading payment proof screenshots (`type: 2536`).
class PaymentProofApi {
  PaymentProofApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeUploadProof = '2536';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Uploads [imageBytes] as `proof_img` for receipt [id] and ledger [ledId].
  Future<PaymentProofResponse> uploadProof({
    required int id,
    required int ledId,
    required Uint8List imageBytes,
    required String fileName,
    LoginUser? user,
  }) async {
    if (DemoAccountHelper.isDemoActive(user)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[PaymentProofApi] Demo upload: {type: $_typeUploadProof, cid: ${user?.cid ?? _defaultCid}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, device_id: ${demoCtx.deviceId}, id: $id, led_id: $ledId, file: $fileName}',
      );
      return PaymentProofResponse.fromJson(
        DemoAccountHelper.demoPaymentProofJson(id: id, ledId: ledId),
      );
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId = (user?.deviceId.trim().isNotEmpty ?? false)
        ? user!.deviceId.trim()
        : ctx.deviceId;
    final int cid = user?.cid ?? _defaultCid;

    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      Uri.parse(baseUrl),
    );
    request.headers['Accept'] = 'application/json';
    request.fields.addAll(<String, String>{
      'type': _typeUploadProof,
      'cid': cid.toString(),
      'lt': ctx.latitude,
      'ln': ctx.longitude,
      'device_id': deviceId,
      'id': id.toString(),
      'led_id': ledId.toString(),
    });
    request.files.add(
      http.MultipartFile.fromBytes(
        'proof_img',
        imageBytes,
        filename: fileName,
      ),
    );

    debugPrint('[PaymentProofApi] POST $baseUrl');
    debugPrint(
      '[PaymentProofApi] Request fields: ${request.fields}, file: $fileName (${imageBytes.length} bytes)',
    );

    late http.Response response;
    try {
      final http.StreamedResponse streamed =
          await _client.send(request).timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(streamed);
    } catch (error) {
      debugPrint('[PaymentProofApi] Network Error: $error');
      throw const PaymentProofApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[PaymentProofApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PaymentProofApiException(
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
      throw const PaymentProofApiException('Invalid response from server.');
    }

    final PaymentProofResponse parsed =
        PaymentProofResponse.fromJson(decoded);
    if (parsed.error) {
      throw PaymentProofApiException(
        parsed.errorMsg.isNotEmpty
            ? parsed.errorMsg
            : 'Failed to upload payment proof.',
      );
    }
    return parsed;
  }
}
