import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';

/// Individual enrolled scheme returned by the `type: 2532` customer schemes API.
class CustomerSchemeItem {
  const CustomerSchemeItem({
    required this.id,
    required this.certNo,
    required this.fdrdNo,
    required this.schemeCode,
    required this.schemeType,
    required this.date,
    required this.branch,
    required this.memId,
    required this.fhName,
    required this.contactNo,
    required this.installment,
    required this.period,
    required this.roi,
    required this.amount,
    required this.amountWords,
    required this.matDate,
  });

  final int id;
  final String certNo;
  final String fdrdNo;
  final String schemeCode;
  final int schemeType;
  final String date;
  final String branch;
  final String memId;
  final String fhName;
  final String contactNo;
  final String installment;
  final int period;
  final String roi;
  final String amount;
  final String amountWords;
  final String matDate;

  factory CustomerSchemeItem.fromJson(Map<String, dynamic> json) {
    return CustomerSchemeItem(
      id: _parseInt(json['id']),
      certNo: (json['cert_no'] ?? '').toString().trim(),
      fdrdNo: (json['fdrd_no'] ?? '').toString().trim(),
      schemeCode: (json['scheme_code'] ?? '').toString().trim(),
      schemeType: _parseInt(json['scheme_type']),
      date: (json['date'] ?? '').toString().trim(),
      branch: (json['branch'] ?? '').toString().trim(),
      memId: (json['mem_id'] ?? '').toString().trim(),
      fhName: (json['fh_name'] ?? '').toString().trim(),
      contactNo: (json['contact_no'] ?? '').toString().trim(),
      installment: (json['installment'] ?? '0').toString().trim(),
      period: _parseInt(json['period']),
      roi: (json['roi'] ?? '0').toString().trim(),
      amount: (json['amount'] ?? '0').toString().trim(),
      amountWords: (json['amount_words'] ?? '').toString().trim(),
      matDate: (json['mat_date'] ?? '').toString().trim(),
    );
  }

  /// Converts the raw API scheme record into the UI [MySchemeAccount] model.
  MySchemeAccount toMySchemeAccount({DateTime? now}) {
    final SchemeNameMeta meta = resolveSchemeName(schemeCode, schemeType);
    final String accountNo = fdrdNo.isNotEmpty
        ? fdrdNo
        : (certNo.isNotEmpty ? certNo : schemeCode);
    final double installmentValue = _parseDouble(installment);
    final double maturityValue = _parseDouble(amount);
    final double roiValue = _parseDouble(roi);
    final DateTime? parsedMatDate = DateTime.tryParse(matDate);
    final DateTime referenceDate = now ?? DateTime.now();
    final DateTime today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final bool isCompleted =
        parsedMatDate != null && parsedMatDate.isBefore(today);

    final String formattedInstallment = formatRupees(installmentValue);
    final String formattedAmount = formatRupees(maturityValue);
    final String formattedMatDate = formatDate(matDate);
    final String formattedStartDate = formatDate(date);
    final String cadence = _cadenceLabel(schemeCode, schemeType);
    final String periodLabel = period > 0 ? '$period months' : '-';
    final String footerText = isCompleted
        ? 'Matured $formattedMatDate'
        : (formattedMatDate.isNotEmpty
            ? 'Maturity $formattedMatDate'
            : 'Start $formattedStartDate');

    return MySchemeAccount(
      id: id,
      certNo: certNo,
      schemeCode: schemeCode,
      memId: memId,
      shortName: meta.shortName,
      fullName: meta.fullName,
      accountNo: accountNo,
      status: isCompleted ? 'Completed' : 'Active',
      planSummary: '$formattedInstallment $cadence',
      installmentsText: period > 0
          ? '$period months • ROI ${roiValue.toStringAsFixed(roiValue.truncateToDouble() == roiValue ? 0 : 2)}%'
          : schemeCode,
      footerText: footerText,
      paidInstallments: isCompleted ? (period > 0 ? period : 1) : 1,
      totalInstallments: period > 0 ? period : 1,
      totalPaidAmount: formattedInstallment,
      contributionLabel: 'Installment',
      contributionAmount: formattedInstallment,
      schemeTerm: periodLabel,
      ervLabel: 'Maturity Amount',
      ervAmount: formattedAmount,
      nextDueTitle: isCompleted ? 'Matured' : 'Maturity Date',
      nextDueDate: formattedMatDate.isNotEmpty ? formattedMatDate : '-',
      nextDueAmount: formattedAmount,
      schemeBalance: formattedAmount,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _parseDouble(String value) {
    return double.tryParse(value.replaceAll(',', '').trim()) ?? 0;
  }

  static SchemeNameMeta resolveSchemeName(String code, int type) {
    final String upper = code.toUpperCase();
    if (upper.contains('/SDSB/') || upper.endsWith('SDSB')) {
      return const SchemeNameMeta(
        shortName: 'Surabhi',
        fullName: 'Daily Sharing Benefit Scheme',
      );
    }
    if (upper.contains('/AMSB/') || upper.endsWith('AMSB')) {
      return const SchemeNameMeta(
        shortName: 'Akshaya',
        fullName: 'Multiple Sharing Benefit Scheme',
      );
    }
    if (upper.contains('/DVMSB/') || upper.endsWith('DVMSB')) {
      return const SchemeNameMeta(
        shortName: 'Dhana Viruksham',
        fullName: 'Monthly Sharing Benefit Scheme',
      );
    }
    if (upper.contains('/VFSB/') || upper.endsWith('VFSB')) {
      return const SchemeNameMeta(
        shortName: 'Viruksham',
        fullName: 'Fixed Sharing Benefit Scheme',
      );
    }
    if (upper.contains('/ACB/') || upper.endsWith('ACB')) {
      return const SchemeNameMeta(
        shortName: 'Aishwaryam',
        fullName: 'Children Benefit Scheme',
      );
    }
    if (upper.contains('/AMPB/') || upper.endsWith('AMPB')) {
      return const SchemeNameMeta(
        shortName: 'Ayush',
        fullName: 'Monthly Pension Benefit Scheme',
      );
    }
    final List<String> parts =
        code.split('/').where((String p) => p.trim().isNotEmpty).toList();
    final String fallbackShort = parts.length >= 4
        ? parts[parts.length - 2]
        : (code.isNotEmpty ? code : 'Scheme');
    return SchemeNameMeta(
      shortName: fallbackShort,
      fullName: type == 1
          ? 'Recurring Deposit Scheme'
          : (type == 2 ? 'Fixed / Monthly Benefit Scheme' : fallbackShort),
    );
  }

  static String _cadenceLabel(String code, int type) {
    final String upper = code.toUpperCase();
    if (upper.contains('/SDSB/') || upper.endsWith('SDSB')) {
      return 'daily';
    }
    if (upper.contains('/VFSB/') || upper.endsWith('VFSB')) {
      return 'one-time';
    }
    if (type == 2) {
      return 'deposit';
    }
    return 'monthly';
  }

  static String formatRupees(double value) {
    final bool hasDecimals = (value - value.truncateToDouble()).abs() >= 0.01;
    final String raw =
        hasDecimals ? value.toStringAsFixed(2) : value.round().toString();
    final List<String> parts = raw.split('.');
    final String integerPart = parts.first;
    final String formattedInt = _formatIndianNumber(integerPart);
    if (parts.length > 1) {
      return '₹$formattedInt.${parts[1]}';
    }
    return '₹$formattedInt';
  }

  static String _formatIndianNumber(String digits) {
    final bool isNegative = digits.startsWith('-');
    final String clean = isNegative ? digits.substring(1) : digits;
    if (clean.length <= 3) {
      return isNegative ? '-$clean' : clean;
    }
    final String lastThree = clean.substring(clean.length - 3);
    String rest = clean.substring(0, clean.length - 3);
    final List<String> groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      groups.insert(0, rest);
    }
    final String combined = '${groups.join(',')},$lastThree';
    return isNegative ? '-$combined' : combined;
  }

  static String formatDate(String isoDate) {
    final DateTime? dt = DateTime.tryParse(isoDate);
    if (dt == null) return isoDate;
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final String day = dt.day.toString().padLeft(2, '0');
    final String month = months[dt.month - 1];
    return '$day $month ${dt.year}';
  }
}

class SchemeNameMeta {
  const SchemeNameMeta({
    required this.shortName,
    required this.fullName,
  });

  final String shortName;
  final String fullName;
}

/// Response payload returned by `type: 2532` customer schemes endpoint.
class MySchemesResponse {
  const MySchemesResponse({
    required this.error,
    required this.errorMsg,
    required this.ledId,
    required this.name,
    required this.count,
    required this.schemes,
  });

  final bool error;
  final String errorMsg;
  final int ledId;
  final String name;
  final int count;
  final List<CustomerSchemeItem> schemes;

  factory MySchemesResponse.fromJson(Map<String, dynamic> json) {
    final dynamic rawSchemes = json['schemes'];
    final List<CustomerSchemeItem> parsed = rawSchemes is List
        ? rawSchemes
            .whereType<Map<String, dynamic>>()
            .map(CustomerSchemeItem.fromJson)
            .toList()
        : <CustomerSchemeItem>[];
    return MySchemesResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      ledId: CustomerSchemeItem._parseInt(json['led_id']),
      name: (json['name'] ?? '').toString().trim(),
      count: CustomerSchemeItem._parseInt(json['count']),
      schemes: parsed,
    );
  }
}

/// Thrown when fetching enrolled schemes (`type: 2532`) fails.
class MySchemesApiException implements Exception {
  const MySchemesApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for customer enrolled schemes (`type: 2532`).
class MySchemesApi {
  MySchemesApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
    DateTime Function()? clock,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch,
        _clock = clock ?? DateTime.now;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeMySchemes = '2532';

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;
  final DateTime Function() _clock;

  /// Fetches the logged-in customer's enrolled schemes using OTP `uid` and `token`.
  Future<MySchemesResponse> fetchMySchemes({
    required LoginUser user,
  }) async {
    if (DemoAccountHelper.isDemoUser(user)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[MySchemesApi] Demo response: {cid: ${user.cid}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, device_id: ${demoCtx.deviceId}, type: $_typeMySchemes, id: ${user.uid}}',
      );
      return MySchemesResponse.fromJson(DemoAccountHelper.demoMySchemesJson);
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId =
        user.deviceId.trim().isNotEmpty ? user.deviceId.trim() : ctx.deviceId;
    final Map<String, String> body = <String, String>{
      'cid': user.cid.toString(),
      'lt': ctx.latitude,
      'ln': ctx.longitude,
      'device_id': deviceId,
      'mobile': user.mobile,
      'f_token': user.token,
      'type': _typeMySchemes,
      'id': user.uid.toString(),
    };

    debugPrint('[MySchemesApi] POST $baseUrl');
    debugPrint('[MySchemesApi] Request: $body');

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
      debugPrint('[MySchemesApi] Network Error: $error');
      throw const MySchemesApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint('[MySchemesApi] Response (${response.statusCode}): ${response.body}');

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MySchemesApiException(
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
      throw const MySchemesApiException('Invalid response from server.');
    }

    final MySchemesResponse parsed = MySchemesResponse.fromJson(decoded);
    if (parsed.error) {
      final String lowerMsg = parsed.errorMsg.toLowerCase();
      if (lowerMsg.contains('member not found') ||
          lowerMsg.contains('account not found') ||
          lowerMsg.contains('schemes not found') ||
          lowerMsg.contains('no schemes found')) {
        return MySchemesResponse(
          error: false,
          errorMsg: 'Schemes not found',
          ledId: parsed.ledId,
          name: parsed.name,
          count: 0,
          schemes: const <CustomerSchemeItem>[],
        );
      }
      throw MySchemesApiException(
        parsed.errorMsg.isNotEmpty
            ? parsed.errorMsg
            : 'Failed to load your schemes.',
      );
    }
    return parsed;
  }

  /// Convenience helper returning UI-ready [MySchemeAccount] items.
  Future<List<MySchemeAccount>> fetchMySchemeAccounts({
    required LoginUser user,
  }) async {
    final MySchemesResponse response = await fetchMySchemes(user: user);
    final DateTime now = _clock();
    return response.schemes
        .map((CustomerSchemeItem item) => item.toMySchemeAccount(now: now))
        .toList();
  }
}
