import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:society_customer_app/api_service/login_api.dart';

/// Profile details returned by `type: 2544` (Profile select).
class ProfileData {
  const ProfileData({
    required this.name,
    required this.memId,
    required this.email,
    required this.phone,
    required this.society,
    required this.address,
    required this.memberSince,
    required this.aadhar,
    required this.pan,
  });

  final String name;
  final String memId;
  final String email;
  final String phone;
  final String society;
  final String address;
  final String memberSince;
  final String aadhar;
  final String pan;

  factory ProfileData.fromUser(LoginUser user) {
    return ProfileData(
      name: user.name.trim(),
      memId: user.displayMemberId.trim(),
      email: user.email.trim(),
      phone: user.mobile.trim(),
      society: user.compName.trim(),
      address: '',
      memberSince: '',
      aadhar: '',
      pan: '',
    );
  }

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    return ProfileData(
      name: (json['name'] ?? '').toString().trim(),
      memId: (json['mem_id'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      phone: (json['phone'] ?? json['mobile'] ?? '').toString().trim(),
      society: (json['society'] ?? json['comp_name'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
      memberSince: (json['member_since'] ?? '').toString().trim(),
      aadhar: (json['aadhar'] ?? '').toString().trim(),
      pan: (json['pan'] ?? '').toString().trim(),
    );
  }

  ProfileData copyWith({
    String? name,
    String? memId,
    String? email,
    String? phone,
    String? society,
    String? address,
    String? memberSince,
    String? aadhar,
    String? pan,
  }) {
    return ProfileData(
      name: name ?? this.name,
      memId: memId ?? this.memId,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      society: society ?? this.society,
      address: address ?? this.address,
      memberSince: memberSince ?? this.memberSince,
      aadhar: aadhar ?? this.aadhar,
      pan: pan ?? this.pan,
    );
  }
}

/// Response returned by `type: 2545` (Profile edit/update).
class ProfileUpdateResponse {
  const ProfileUpdateResponse({
    required this.error,
    required this.errorMsg,
    required this.name,
    required this.email,
    required this.address,
  });

  final bool error;
  final String errorMsg;
  final String name;
  final String email;
  final String address;

  factory ProfileUpdateResponse.fromJson(Map<String, dynamic> json) {
    return ProfileUpdateResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
    );
  }
}

/// Exception thrown when profile select (`type: 2544`) or edit (`type: 2545`) fails.
class ProfileApiException implements Exception {
  const ProfileApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// API client for Profile select (`type: 2544`) and edit (`type: 2545`).
class ProfileApi {
  ProfileApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String _typeProfileSelect = '2544';
  static const String _typeProfileEdit = '2545';
  static const int _defaultCid = 83284898;

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  /// Fetches the member's profile (`type: 2544`) using `user.uid` (`id`).
  Future<ProfileData> fetchProfile({required LoginUser user}) async {
    if (DemoAccountHelper.isDemoUser(user)) {
      return ProfileData.fromJson(DemoAccountHelper.demoProfileJson);
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId =
        user.deviceId.trim().isNotEmpty ? user.deviceId.trim() : ctx.deviceId;
    final int resolvedCid = user.cid > 0 ? user.cid : _defaultCid;
    final int resolvedId = user.uid > 0 ? user.uid : user.ledId;

    final Map<String, dynamic> decoded = await _postForm(<String, String>{
      'cid': resolvedCid.toString(),
      'ln': ctx.longitude,
      'lt': ctx.latitude,
      'device_id': deviceId,
      'type': _typeProfileSelect,
      'id': resolvedId.toString(),
    });
    return ProfileData.fromJson(decoded);
  }

  /// Updates editable profile fields (`name`, `email`, `address`) via `type: 2545`.
  Future<ProfileUpdateResponse> updateProfile({
    required LoginUser user,
    required String name,
    required String email,
    required String address,
  }) async {
    final String trimmedName = name.trim();
    final String trimmedEmail = email.trim();
    final String trimmedAddress = address.trim();

    if (DemoAccountHelper.isDemoUser(user)) {
      DemoAccountHelper.updateDemoProfile(
        name: trimmedName,
        email: trimmedEmail,
        address: trimmedAddress,
      );
      return ProfileUpdateResponse(
        error: false,
        errorMsg: 'Profile updated successfully',
        name: trimmedName,
        email: trimmedEmail,
        address: trimmedAddress,
      );
    }

    final DeviceContext ctx =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String deviceId =
        user.deviceId.trim().isNotEmpty ? user.deviceId.trim() : ctx.deviceId;
    final int resolvedCid = user.cid > 0 ? user.cid : _defaultCid;
    final int resolvedId = user.uid > 0 ? user.uid : user.ledId;

    final Map<String, dynamic> decoded = await _postForm(<String, String>{
      'cid': resolvedCid.toString(),
      'ln': ctx.longitude,
      'lt': ctx.latitude,
      'device_id': deviceId,
      'type': _typeProfileEdit,
      'id': resolvedId.toString(),
      'name': trimmedName,
      'email': trimmedEmail,
      'address': trimmedAddress,
    });
    return ProfileUpdateResponse.fromJson(decoded);
  }

  Future<Map<String, dynamic>> _postForm(Map<String, String> body) async {
    debugPrint('[ProfileApi] POST $baseUrl');
    debugPrint('[ProfileApi] Request: $body');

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
      debugPrint('[ProfileApi] Network Error: $error');
      throw const ProfileApiException(
        'Unable to reach the server. Please check your connection.',
      );
    }

    debugPrint(
      '[ProfileApi] Response (${response.statusCode}): ${response.body}',
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProfileApiException(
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
      throw const ProfileApiException('Invalid response from server.');
    }

    if (decoded['error'] == true) {
      final String message =
          (decoded['error_msg'] ?? decoded['message'] ?? '').toString().trim();
      throw ProfileApiException(
        message.isNotEmpty ? message : 'Profile request failed.',
      );
    }
    return decoded;
  }
}
