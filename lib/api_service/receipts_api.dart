import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';
import 'package:society_customer_app/home/receipt_screen.dart';

/// Individual scheme payment receipt returned by the `type: 2534` API.
class SchemeReceiptItem {
  const SchemeReceiptItem({
    required this.id,
    required this.appId,
    required this.cid,
    required this.date,
    required this.dtime,
    required this.name,
    required this.depId,
    required this.ledId,
    required this.depType,
    required this.amt,
    required this.pType,
    required this.pAcc,
    required this.refer,
    this.bal,
  });

  final int id;
  final int appId;
  final int cid;
  final String date;
  final String dtime;
  final String name;
  final String depId;
  final String ledId;
  final String depType;
  final String amt;
  final String pType;
  final String pAcc;
  final String refer;
  final String? bal;

  factory SchemeReceiptItem.fromJson(Map<String, dynamic> json) {
    return SchemeReceiptItem(
      id: _parseInt(json['id']),
      appId: _parseInt(json['app_id']),
      cid: _parseInt(json['cid']),
      date: (json['date'] ?? '').toString().trim(),
      dtime: (json['dtime'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      depId: (json['dep_id'] ?? '').toString().trim(),
      ledId: (json['led_id'] ?? '').toString().trim(),
      depType: (json['dep_type'] ?? '').toString().trim(),
      amt: (json['amt'] ?? '0').toString().trim(),
      pType: (json['p_type'] ?? '').toString().trim(),
      pAcc: (json['p_acc'] ?? '').toString().trim(),
      refer: (json['refer'] ?? '').toString().trim(),
      bal: json['bal']?.toString().trim(),
    );
  }

  /// Converts a raw receipt entry into the UI [ReceiptTransaction] model.
  ReceiptTransaction toReceiptTransaction({
    required String schemeCode,
    required String certNo,
    MySchemeAccount? scheme,
    LoginUser? user,
  }) {
    final SchemeNameMeta meta = CustomerSchemeItem.resolveSchemeName(
      schemeCode,
      0,
    );
    final String shortName = (scheme != null && scheme.shortName.isNotEmpty)
        ? scheme.shortName
        : (schemeCode.isNotEmpty
            ? meta.shortName
            : (name.isNotEmpty ? name : 'Scheme'));
    final String fullName = (scheme != null && scheme.fullName.isNotEmpty)
        ? scheme.fullName
        : (schemeCode.isNotEmpty ? meta.fullName : name);

    final double amountValue =
        double.tryParse(amt.replaceAll(',', '').trim()) ?? 0;
    final String formattedAmount = CustomerSchemeItem.formatRupees(amountValue);

    final DateTime? parsedDtime = DateTime.tryParse(dtime.replaceFirst(' ', 'T'));
    final String dateSource = date.isNotEmpty
        ? date
        : (parsedDtime != null
            ? '${parsedDtime.year}-${parsedDtime.month.toString().padLeft(2, '0')}-${parsedDtime.day.toString().padLeft(2, '0')}'
            : '');
    final String formattedDate = dateSource.isNotEmpty
        ? CustomerSchemeItem.formatDate(dateSource)
        : '-';
    final String formattedTime =
        parsedDtime != null ? _formatTime(parsedDtime) : '-';

    final String receiptRef = refer.isNotEmpty
        ? refer
        : 'RCP-${id.toString().padLeft(4, '0')}';

    final String memberId = (user != null && user.displayMemberId.isNotEmpty)
        ? user.displayMemberId
        : ((scheme != null && scheme.memId.isNotEmpty)
            ? scheme.memId
            : (certNo.isNotEmpty ? certNo : (depId.isNotEmpty ? depId : '-')));

    return ReceiptTransaction(
      id: id,
      schemeName: shortName,
      schemeFullName: fullName,
      date: formattedDate,
      time: formattedTime,
      amount: formattedAmount,
      isPaid: true,
      receiptNumber: receiptRef,
      memberId: memberId,
      paymentMethod: _mapPaymentMethod(pType),
      certNo: certNo,
      isDemo: false,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _formatTime(DateTime dt) {
    final int hour24 = dt.hour;
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String minute = dt.minute.toString().padLeft(2, '0');
    final String period = hour24 >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period IST';
  }

  static String _mapPaymentMethod(String typeCode) {
    switch (typeCode.trim()) {
      case '1':
        return 'Cash';
      case '2':
        return 'UPI';
      case '3':
        return 'Bank Transfer';
      default:
        return typeCode.trim().isNotEmpty ? 'Mode ${typeCode.trim()}' : 'Cash';
    }
  }
}

/// Response returned by the `type: 2534` scheme receipts endpoint.
class SchemeReceiptsResponse {
  const SchemeReceiptsResponse({
    required this.error,
    required this.errorMsg,
    required this.id,
    required this.certNo,
    required this.schemeCode,
    required this.count,
    required this.totalAmount,
    required this.receipts,
  });

  final bool error;
  final String errorMsg;
  final int id;
  final String certNo;
  final String schemeCode;
  final int count;
  final double totalAmount;
  final List<SchemeReceiptItem> receipts;

  factory SchemeReceiptsResponse.fromJson(Map<String, dynamic> json) {
    final dynamic rawReceipts = json['receipts'];
    final List<SchemeReceiptItem> parsed = rawReceipts is List
        ? rawReceipts
            .whereType<Map<String, dynamic>>()
            .map(SchemeReceiptItem.fromJson)
            .toList()
        : <SchemeReceiptItem>[];
    final dynamic rawTotal = json['total_amount'];
    final double totalAmount = rawTotal is num
        ? rawTotal.toDouble()
        : (double.tryParse((rawTotal ?? '0').toString()) ?? 0);

    return SchemeReceiptsResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      id: SchemeReceiptItem._parseInt(json['id']),
      certNo: (json['cert_no'] ?? '').toString().trim(),
      schemeCode: (json['scheme_code'] ?? '').toString().trim(),
      count: SchemeReceiptItem._parseInt(json['count']),
      totalAmount: totalAmount,
      receipts: parsed,
    );
  }
}

/// Thrown when fetching scheme receipts (`type: 2534`) fails.
class ReceiptsApiException implements Exception {
  const ReceiptsApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for enrolled scheme payment receipts (`type: 2534`).
class ReceiptsApi {
  ReceiptsApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeSchemeReceipts = '2534';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches payment receipts for a single enrolled [schemeId].
  Future<SchemeReceiptsResponse> fetchSchemeReceipts({
    required int schemeId,
    LoginUser? user,
  }) async {
    if (DemoAccountHelper.isDemoActive(user)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[ReceiptsApi] Demo response: {cid: ${user?.cid ?? _defaultCid}, device_id: ${demoCtx.deviceId}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, id: $schemeId, type: $_typeSchemeReceipts}',
      );
      return SchemeReceiptsResponse.fromJson(
        DemoAccountHelper.demoReceiptsJson(schemeId),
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
      'id': schemeId.toString(),
      'type': _typeSchemeReceipts,
    };

    debugPrint('[ReceiptsApi] POST $baseUrl');
    debugPrint('[ReceiptsApi] Request: $body');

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
      debugPrint('[ReceiptsApi] Network Error: $error');
      throw const ReceiptsApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[ReceiptsApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ReceiptsApiException(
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
      throw const ReceiptsApiException('Invalid response from server.');
    }

    final SchemeReceiptsResponse parsed =
        SchemeReceiptsResponse.fromJson(decoded);
    if (parsed.error) {
      final String lowerMsg = parsed.errorMsg.toLowerCase();
      if (lowerMsg.contains('account not found') ||
          lowerMsg.contains('member not found') ||
          lowerMsg.contains('receipt not found') ||
          lowerMsg.contains('receipts not found') ||
          lowerMsg.contains('no receipts found')) {
        return SchemeReceiptsResponse(
          error: false,
          errorMsg: 'Receipt not found',
          id: parsed.id,
          certNo: parsed.certNo,
          schemeCode: parsed.schemeCode,
          count: 0,
          totalAmount: 0,
          receipts: const <SchemeReceiptItem>[],
        );
      }
      throw ReceiptsApiException(
        parsed.errorMsg.isNotEmpty
            ? parsed.errorMsg
            : 'Failed to load receipts.',
      );
    }
    return parsed;
  }
}
