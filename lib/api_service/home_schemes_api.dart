import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/home/my_schemes_screen.dart';

/// Individual scheme summary item returned by the Home schemes API (`type: 2543`).
class HomeSchemeItem {
  const HomeSchemeItem({
    required this.id,
    required this.schemeName,
    required this.balance,
  });

  final int id;
  final String schemeName;
  final double balance;

  factory HomeSchemeItem.fromJson(Map<String, dynamic> json) {
    return HomeSchemeItem(
      id: _parseInt(json['id']),
      schemeName: (json['scheme_name'] ?? json['name'] ?? '').toString().trim(),
      balance: _parseDouble(json['balance']),
    );
  }

  /// Indian-formatted balance without currency symbol for the Home balance badge.
  String get formattedBalance =>
      CustomerSchemeItem.formatRupees(balance).replaceFirst('₹', '');

  /// Adapts this summary item into a [MySchemeAccount] for detail navigation.
  MySchemeAccount toMySchemeAccount({String memId = ''}) {
    final String title = schemeName.isNotEmpty ? schemeName : 'Scheme #$id';
    return MySchemeAccount(
      id: id,
      memId: memId,
      shortName: title,
      fullName: title,
      accountNo: memId.isNotEmpty ? memId : id.toString(),
      status: 'Active',
      planSummary: CustomerSchemeItem.formatRupees(balance),
      footerText: 'Tap to view full account details',
      paidInstallments: 0,
      totalInstallments: 1,
      totalPaidAmount: CustomerSchemeItem.formatRupees(balance),
      contributionLabel: 'Current Balance',
      contributionAmount: CustomerSchemeItem.formatRupees(balance),
      schemeTerm: '-',
      ervLabel: 'Balance',
      ervAmount: CustomerSchemeItem.formatRupees(balance),
      nextDueTitle: 'Next installment',
      nextDueDate: '-',
      nextDueAmount: CustomerSchemeItem.formatRupees(balance),
      schemeBalance: formattedBalance,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse((value ?? '0').toString().replaceAll(',', '').trim()) ??
        0;
  }
}

/// Response payload returned by the Home schemes dropdown API (`type: 2543`).
class HomeSchemesResponse {
  const HomeSchemesResponse({
    required this.error,
    required this.errorMsg,
    required this.name,
    required this.memId,
    required this.count,
    required this.schemes,
  });

  final bool error;
  final String errorMsg;
  final String name;
  final String memId;
  final int count;
  final List<HomeSchemeItem> schemes;

  factory HomeSchemesResponse.fromJson(Map<String, dynamic> json) {
    final dynamic rawSchemes = json['schemes'];
    final List<HomeSchemeItem> parsed = rawSchemes is List
        ? rawSchemes
            .whereType<Map<String, dynamic>>()
            .map(HomeSchemeItem.fromJson)
            .toList()
        : <HomeSchemeItem>[];
    return HomeSchemesResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      memId: (json['mem_id'] ?? '').toString().trim(),
      count: HomeSchemeItem._parseInt(json['count']),
      schemes: parsed,
    );
  }
}

/// Exception thrown when fetching Home schemes (`type: 2543`) fails.
class HomeSchemesApiException implements Exception {
  const HomeSchemesApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// API client for the Home screen schemes dropdown and balance (`type: 2543`).
class HomeSchemesApi {
  HomeSchemesApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeHomeSchemes = '2543';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches the user's schemes and balances for the Home dropdown (`type: 2543`).
  Future<HomeSchemesResponse> fetchHomeSchemes({
    required LoginUser user,
  }) async {
    if (DemoAccountHelper.isDemoUser(user)) {
      return HomeSchemesResponse(
        error: false,
        errorMsg: 'No schemes found',
        name: user.name,
        memId: user.memId,
        count: 0,
        schemes: const <HomeSchemeItem>[],
      );
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId =
        user.deviceId.trim().isNotEmpty ? user.deviceId.trim() : ctx.deviceId;
    final int resolvedCid = user.cid > 0 ? user.cid : _defaultCid;
    final int resolvedId = user.uid > 0 ? user.uid : user.ledId;

    final Map<String, String> body = <String, String>{
      'cid': resolvedCid.toString(),
      'ln': ctx.longitude,
      'lt': ctx.latitude,
      'device_id': deviceId,
      'type': _typeHomeSchemes,
      'id': resolvedId.toString(),
    };

    debugPrint('[HomeSchemesApi] POST $baseUrl');
    debugPrint('[HomeSchemesApi] Request: $body');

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
      debugPrint('[HomeSchemesApi] Network Error: $error');
      throw const HomeSchemesApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[HomeSchemesApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HomeSchemesApiException(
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
      throw const HomeSchemesApiException('Invalid response from server.');
    }

    final HomeSchemesResponse parsed = HomeSchemesResponse.fromJson(decoded);
    if (parsed.error) {
      final String lowerMsg = parsed.errorMsg.toLowerCase();
      if (lowerMsg.contains('member not found') ||
          lowerMsg.contains('account not found') ||
          lowerMsg.contains('schemes not found') ||
          lowerMsg.contains('no schemes found')) {
        return HomeSchemesResponse(
          error: false,
          errorMsg: 'Schemes not found',
          name: parsed.name,
          memId: parsed.memId,
          count: 0,
          schemes: const <HomeSchemeItem>[],
        );
      }
      throw HomeSchemesApiException(
        parsed.errorMsg.isNotEmpty
            ? parsed.errorMsg
            : 'Failed to load schemes.',
      );
    }
    return parsed;
  }
}
