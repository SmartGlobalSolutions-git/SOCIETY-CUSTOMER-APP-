import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';
import 'package:society_customer_app/api_service/my_schemes_api.dart';
import 'package:society_customer_app/home/statement_screen.dart';

/// Response payload returned by the scheme statement API (`type: 2542`).
class StatementApiResponse {
  const StatementApiResponse({
    required this.status,
    required this.date,
    required this.statements,
  });

  final String status;
  final String date;
  final List<SchemeStatementSummary> statements;

  factory StatementApiResponse.fromJson(Map<String, dynamic> json) {
    final String status = (json['status'] ?? '').toString().trim();
    final String topDate = (json['date'] ?? '').toString().trim();
    final dynamic rawStatements = json['statements'];
    final List<SchemeStatementSummary> parsedStatements = rawStatements is List
        ? rawStatements
            .whereType<Map<String, dynamic>>()
            .map(
              (Map<String, dynamic> item) => _parseStatementSummary(
                item,
                fallbackDate: topDate,
              ),
            )
            .toList()
        : <SchemeStatementSummary>[];

    return StatementApiResponse(
      status: status,
      date: topDate,
      statements: parsedStatements,
    );
  }

  static SchemeStatementSummary _parseStatementSummary(
    Map<String, dynamic> json, {
    required String fallbackDate,
  }) {
    final int rowId = _parseInt(json['deposit_row_id']);
    final String depositId =
        (json['deposit_id'] ?? (rowId > 0 ? '$rowId' : '')).toString().trim();
    final String schemeName =
        (json['scheme'] ?? json['scheme_code'] ?? '').toString().trim();
    final String memberName = (json['member_name'] ?? '').toString().trim();
    final String cdDate = (json['cd_date'] ?? '').toString().trim();
    final String filterDate = cdDate.isNotEmpty ? cdDate : fallbackDate;
    final String displayDate = fallbackDate.isNotEmpty ? fallbackDate : cdDate;
    final double runningBalance = _parseDouble(json['running_balance']);
    final double totalDebit = _parseDouble(json['total_debit']);
    final double totalCredit = _parseDouble(json['total_credit']);

    final dynamic rawRows = json['rows'];
    final List<StatementLedgerEntry> entries = rawRows is List
        ? rawRows
            .whereType<Map<String, dynamic>>()
            .map(_parseLedgerRow)
            .toList()
        : <StatementLedgerEntry>[];

    return SchemeStatementSummary(
      depositId: depositId,
      schemeTitle: schemeName.isNotEmpty ? schemeName : 'Scheme Statement',
      shareholderName: memberName,
      dateText: filterDate,
      displayDate: displayDate,
      runningBalance: CustomerSchemeItem.formatRupees(runningBalance),
      entries: entries,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
    );
  }

  static StatementLedgerEntry _parseLedgerRow(Map<String, dynamic> row) {
    final int sno = _parseInt(row['sno']);
    final String date = (row['date'] ?? '').toString().trim();
    final String rawType = (row['type'] ?? '').toString().trim();
    final int dueNo = _parseInt(row['due_no']);
    final double debit = _parseDouble(row['debit']);
    final double credit = _parseDouble(row['credit']);
    final double balance = _parseDouble(row['balance']);

    final bool isDue =
        rawType.toLowerCase().contains('due') || (debit > 0 && credit == 0);
    final String typeLabel = isDue && dueNo > 0
        ? 'Due - $dueNo'
        : (rawType.isNotEmpty ? rawType : (isDue ? 'Due' : 'Credit'));

    return StatementLedgerEntry(
      serialNo: sno,
      date: date,
      typeLabel: typeLabel,
      isDue: isDue,
      debitText: debit > 0 ? CustomerSchemeItem.formatRupees(debit) : '-',
      creditText: credit > 0
          ? CustomerSchemeItem.formatRupees(credit)
          : (debit > 0 ? '₹0' : '-'),
      balanceText: CustomerSchemeItem.formatRupees(balance),
      debitAmount: debit,
      creditAmount: credit,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse((value ?? '').toString().trim()) ?? 0;
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse((value ?? '0').toString().replaceAll(',', '').trim()) ??
        0;
  }
}

/// Exception thrown when fetching a scheme statement (`type: 2542`) fails.
class StatementApiException implements Exception {
  const StatementApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// API client for fetching deposit statements (`type: 2542`).
class StatementApi {
  StatementApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeStatement = '2542';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches statement ledger details for enrolled scheme [depositId].
  Future<StatementApiResponse> fetchStatement({
    required int depositId,
    LoginUser? user,
  }) async {
    if (DemoAccountHelper.isDemoActive(user)) {
      return const StatementApiResponse(
        status: 'success',
        date: '',
        statements: <SchemeStatementSummary>[],
      );
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId = (user?.deviceId.trim().isNotEmpty ?? false)
        ? user!.deviceId.trim()
        : ctx.deviceId;
    final int cid = (user != null && user.cid > 0) ? user.cid : _defaultCid;

    final Map<String, String> body = <String, String>{
      'type': _typeStatement,
      'cid': cid.toString(),
      'lt': ctx.latitude,
      'ln': ctx.longitude,
      'device_id': deviceId,
      'action': 'statement',
      'deposit_id': depositId.toString(),
    };

    debugPrint('[StatementApi] POST $baseUrl');
    debugPrint('[StatementApi] Request: $body');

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
      debugPrint('[StatementApi] Network Error: $error');
      throw const StatementApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[StatementApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StatementApiException(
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
      throw const StatementApiException('Invalid response from server.');
    }

    final String status = (decoded['status'] ?? '').toString().trim();
    final bool hasErrorFlag = decoded['error'] == true ||
        (status.isNotEmpty && status.toLowerCase() != 'success');
    if (hasErrorFlag) {
      final String msg =
          (decoded['error_msg'] ?? decoded['message'] ?? '').toString().trim();
      final String lower = msg.toLowerCase();
      if (lower.contains('not found') || lower.contains('no statement')) {
        return const StatementApiResponse(
          status: 'success',
          date: '',
          statements: <SchemeStatementSummary>[],
        );
      }
      throw StatementApiException(
        msg.isNotEmpty ? msg : 'Failed to load statement.',
      );
    }

    return StatementApiResponse.fromJson(decoded);
  }
}
