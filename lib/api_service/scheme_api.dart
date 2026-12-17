import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Represents a society deposit scheme returned by the mobile schemes API.
class SchemeModel {
  const SchemeModel({
    required this.id,
    required this.name,
    required this.code,
    required this.schemeType,
    required this.schemeTypeName,
    required this.schemeImg,
  });

  final int id;
  final String name;
  final String code;
  final int schemeType;
  final String schemeTypeName;
  final String schemeImg;

  factory SchemeModel.fromJson(Map<String, dynamic> json) {
    return SchemeModel(
      id: _parseInt(json['id']),
      name: (json['name'] ?? '').toString().trim(),
      code: (json['code'] ?? '').toString().trim(),
      schemeType: _parseInt(json['scheme_type']),
      schemeTypeName: (json['scheme_type_name'] ?? '').toString().trim(),
      schemeImg: (json['scheme_img'] ?? '').toString().trim(),
    );
  }

  static int _parseInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// Exception thrown when fetching schemes fails or the API returns an error.
class SchemeApiException implements Exception {
  const SchemeApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// API client for fetching society schemes (`type: 2509`).
class SchemeApi {
  SchemeApi({http.Client? client}) : _client = client ?? http.Client();

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';

  final http.Client _client;

  Future<List<SchemeModel>> fetchSchemes({
    String type = '2509',
    String cid = '83284898',
    String deviceId = '13',
    String lt = '11',
    String ln = '11',
  }) async {
    if (DemoAccountHelper.isDemoSession) {
      debugPrint(
        '[SchemeApi] Demo response: {type: $type, cid: $cid, device_id: ${DemoAccountHelper.demoDeviceId}, lt: ${DemoAccountHelper.demoLatitude}, ln: ${DemoAccountHelper.demoLongitude}}',
      );
      return DemoAccountHelper.demoSocietySchemesJson
          .map(SchemeModel.fromJson)
          .toList();
    }

    try {
      final Map<String, String> body = <String, String>{
        'type': type,
        'cid': cid,
        'device_id': deviceId,
        'lt': lt,
        'ln': ln,
      };
      debugPrint('[SchemeApi] POST $baseUrl');
      debugPrint('[SchemeApi] Request: $body');

      final http.Response response = await _client
          .post(
            Uri.parse(baseUrl),
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      debugPrint('[SchemeApi] Response (${response.statusCode}): ${response.body}');

      if (response.statusCode != 200) {
        throw SchemeApiException(
          'Unable to load schemes (HTTP ${response.statusCode}).',
        );
      }

      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const SchemeApiException('Unexpected response format.');
      }

      if (decoded['error'] == true) {
        final String message =
            (decoded['message'] ?? 'Failed to fetch schemes.').toString();
        throw SchemeApiException(message);
      }

      final Object? rawList = decoded['data'];
      if (rawList is! List<dynamic>) {
        return const <SchemeModel>[];
      }

      return rawList
          .whereType<Map<String, dynamic>>()
          .map(SchemeModel.fromJson)
          .toList();
    } on SchemeApiException {
      rethrow;
    } on TimeoutException {
      throw const SchemeApiException('Request timed out. Please try again.');
    } catch (_) {
      throw const SchemeApiException(
        'Could not connect to the server. Please try again.',
      );
    }
  }
}
