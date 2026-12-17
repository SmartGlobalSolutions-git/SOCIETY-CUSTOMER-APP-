import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Next installment due payload returned inside the `type: 2533` response.
class SchemeNextDue {
  const SchemeNextDue({
    required this.date,
    required this.amount,
    required this.paid,
    required this.balance,
    required this.isOverdue,
  });

  final String date;
  final double amount;
  final double paid;
  final double balance;
  final bool isOverdue;

  factory SchemeNextDue.fromJson(Map<String, dynamic> json) {
    return SchemeNextDue(
      date: (json['date'] ?? '').toString().trim(),
      amount: _parseDouble(json['amount']),
      paid: _parseDouble(json['paid']),
      balance: _parseDouble(json['balance']),
      isOverdue: json['is_overdue'] == true,
    );
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse((value ?? '0').toString().replaceAll(',', '').trim()) ??
        0;
  }
}

/// Detailed scheme installment status returned by the `type: 2533` API.
class SchemeAccountDetailsResponse {
  const SchemeAccountDetailsResponse({
    required this.error,
    required this.errorMsg,
    required this.id,
    required this.certNo,
    required this.schemeCode,
    required this.paidCount,
    required this.pendingCount,
    required this.balanceAmount,
    required this.overdueCount,
    this.nextDue,
  });

  final bool error;
  final String errorMsg;
  final int id;
  final String certNo;
  final String schemeCode;
  final int paidCount;
  final int pendingCount;
  final double balanceAmount;
  final int overdueCount;
  final SchemeNextDue? nextDue;

  int get totalCount => paidCount + pendingCount;

  factory SchemeAccountDetailsResponse.fromJson(Map<String, dynamic> json) {
    final dynamic rawNextDue = json['next_due'];
    return SchemeAccountDetailsResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      id: _parseInt(json['id']),
      certNo: (json['cert_no'] ?? '').toString().trim(),
      schemeCode: (json['scheme_code'] ?? '').toString().trim(),
      paidCount: _parseInt(json['paid_count']),
      pendingCount: _parseInt(json['pending_count']),
      balanceAmount: SchemeNextDue._parseDouble(json['balance_amount']),
      overdueCount: _parseInt(json['overdue_count']),
      nextDue: rawNextDue is Map<String, dynamic>
          ? SchemeNextDue.fromJson(rawNextDue)
          : null,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// Thrown when fetching scheme account details (`type: 2533`) fails.
class SchemeDetailsApiException implements Exception {
  const SchemeDetailsApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for enrolled scheme installment & due details (`type: 2533`).
class SchemeDetailsApi {
  SchemeDetailsApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeSchemeDetails = '2533';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches live installment counts, balance, and next due info for [schemeId].
  Future<SchemeAccountDetailsResponse> fetchDetails({
    required int schemeId,
    LoginUser? user,
  }) async {
    if (DemoAccountHelper.isDemoActive(user)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[SchemeDetailsApi] Demo response: {cid: ${user?.cid ?? _defaultCid}, device_id: ${demoCtx.deviceId}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, type: $_typeSchemeDetails, id: $schemeId}',
      );
      return SchemeAccountDetailsResponse.fromJson(
        DemoAccountHelper.demoSchemeDetailsJson(schemeId),
      );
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
      'type': _typeSchemeDetails,
      'id': schemeId.toString(),
    };

    debugPrint('[SchemeDetailsApi] POST $baseUrl');
    debugPrint('[SchemeDetailsApi] Request: $body');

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
      debugPrint('[SchemeDetailsApi] Network Error: $error');
      throw const SchemeDetailsApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[SchemeDetailsApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SchemeDetailsApiException(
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
      throw const SchemeDetailsApiException('Invalid response from server.');
    }

    final SchemeAccountDetailsResponse parsed =
        SchemeAccountDetailsResponse.fromJson(decoded);
    if (parsed.error) {
      throw SchemeDetailsApiException(
        parsed.errorMsg.isNotEmpty
            ? parsed.errorMsg
            : 'Failed to load scheme details.',
      );
    }
    return parsed;
  }
}
