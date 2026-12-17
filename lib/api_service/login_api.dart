import 'dart:async';
import 'dart:convert';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Holds the real device identifier and real-time GPS coordinates.
class DeviceContext {
  const DeviceContext({
    required this.deviceId,
    required this.latitude,
    required this.longitude,
  });

  final String deviceId;
  final String latitude;
  final String longitude;
}

/// Resolves real-time location (`lt`, `ln`) and real device ID (`device_id`).
class DeviceContextHelper {
  const DeviceContextHelper._();

  static const String defaultDeviceId = 'unknown_device';
  static const String defaultLatitude = '11.0168';
  static const String defaultLongitude = '76.9558';

  static bool isValidCoordinate(String value) {
    final double? parsed = double.tryParse(value.trim());
    return parsed != null && parsed.isFinite && parsed != 0;
  }

  /// Ensures `deviceId`, `latitude`, and `longitude` always carry non-empty,
  /// non-zero values even when location services are turned off.
  static DeviceContext sanitize(DeviceContext raw) {
    final String safeDeviceId = raw.deviceId.trim().isNotEmpty
        ? raw.deviceId.trim()
        : defaultDeviceId;
    final String safeLat = isValidCoordinate(raw.latitude)
        ? raw.latitude.trim()
        : defaultLatitude;
    final String safeLn = isValidCoordinate(raw.longitude)
        ? raw.longitude.trim()
        : defaultLongitude;
    return DeviceContext(
      deviceId: safeDeviceId,
      latitude: safeLat,
      longitude: safeLn,
    );
  }

  static Future<void> requestLocationPermission() async {
    if (kIsWeb) return;
    try {
      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {
      // Ignore plugin errors in unsupported or test environments.
    }
  }

  static Future<DeviceContext> fetch() async {
    final List<String> results = await Future.wait<String>([
      _fetchDeviceId(),
      _fetchCoordinates(),
    ]);
    final List<String> coords = results[1].split(',');
    final String lat = coords.isNotEmpty ? coords[0] : defaultLatitude;
    final String ln = coords.length > 1 ? coords[1] : defaultLongitude;
    return sanitize(
      DeviceContext(
        deviceId: results[0],
        latitude: lat,
        longitude: ln,
      ),
    );
  }

  static Future<String> _fetchDeviceId() async {
    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (kIsWeb) {
        final WebBrowserInfo web = await plugin.webBrowserInfo;
        final String id = (web.vendor ?? web.userAgent ?? '').trim();
        return id.isEmpty ? 'web_device' : id;
      }

      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final AndroidDeviceInfo android = await plugin.androidInfo;
          final String id = android.id.trim();
          if (id.isNotEmpty) return id;
          return android.model.trim().isEmpty
              ? 'android_device'
              : android.model.trim();
        case TargetPlatform.iOS:
          final IosDeviceInfo ios = await plugin.iosInfo;
          final String id = (ios.identifierForVendor ?? '').trim();
          return id.isEmpty ? 'ios_device' : id;
        case TargetPlatform.windows:
          final WindowsDeviceInfo windows = await plugin.windowsInfo;
          final String id = windows.deviceId.trim();
          return id.isEmpty ? 'windows_device' : id;
        case TargetPlatform.macOS:
          final MacOsDeviceInfo mac = await plugin.macOsInfo;
          final String id = (mac.systemGUID ?? '').trim();
          return id.isEmpty ? 'macos_device' : id;
        case TargetPlatform.linux:
          final LinuxDeviceInfo linux = await plugin.linuxInfo;
          final String id = (linux.machineId ?? '').trim();
          return id.isEmpty ? 'linux_device' : id;
        case TargetPlatform.fuchsia:
          return 'fuchsia_device';
      }
    } catch (_) {
      return 'unknown_device';
    }
  }

  static Future<String> _fetchCoordinates() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return '$defaultLatitude,$defaultLongitude';
      }

      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return '$defaultLatitude,$defaultLongitude';
      }

      try {
        final Position position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 8),
          ),
        );
        if (position.latitude.isFinite &&
            position.longitude.isFinite &&
            position.latitude != 0 &&
            position.longitude != 0) {
          return '${position.latitude},${position.longitude}';
        }
      } catch (_) {
        // Fall back to last known position when location is on but live fix fails.
      }

      try {
        final Position? lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null &&
            lastKnown.latitude.isFinite &&
            lastKnown.longitude.isFinite &&
            lastKnown.latitude != 0 &&
            lastKnown.longitude != 0) {
          return '${lastKnown.latitude},${lastKnown.longitude}';
        }
      } catch (_) {
        // Ignore platform errors and return default coordinates.
      }
      return '$defaultLatitude,$defaultLongitude';
    } catch (_) {
      return '$defaultLatitude,$defaultLongitude';
    }
  }
}

/// Response returned by the login OTP request API (`type: 2530`).
class LoginRequestOtpResponse {
  const LoginRequestOtpResponse({
    required this.error,
    required this.errorMsg,
    required this.userId,
    required this.cid,
    required this.compName,
    required this.name,
    required this.mobile,
    required this.otp,
    required this.deviceId,
    required this.fToken,
  });

  final bool error;
  final String errorMsg;
  final int userId;
  final int cid;
  final String compName;
  final String name;
  final String mobile;
  final String otp;
  final String deviceId;
  final String fToken;

  factory LoginRequestOtpResponse.fromJson(Map<String, dynamic> json) {
    return LoginRequestOtpResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? '').toString().trim(),
      userId: _parseInt(json['user_id']),
      cid: _parseInt(json['cid']),
      compName: (json['comp_name'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      mobile: (json['mobile'] ?? '').toString().trim(),
      otp: (json['otp'] ?? '').toString().trim(),
      deviceId: (json['device_id'] ?? '').toString().trim(),
      fToken: (json['f_token'] ?? '').toString().trim(),
    );
  }
}

/// Authenticated user profile returned by the OTP verify API (`type: 2531`).
class LoginUser {
  const LoginUser({
    required this.uid,
    required this.cid,
    required this.ledId,
    required this.name,
    required this.mobile,
    required this.email,
    required this.bid,
    required this.route,
    required this.defAcc,
    required this.compName,
    required this.token,
    required this.deviceId,
    this.memId = '',
  });

  final int uid;
  final int cid;
  final int ledId;
  final String name;
  final String mobile;
  final String email;
  final String bid;
  final String route;
  final String defAcc;
  final String compName;
  final String token;
  final String deviceId;
  final String memId;

  /// Member ID returned by OTP verification, falling back to ledger/user ID.
  String get displayMemberId {
    if (memId.isNotEmpty) return memId;
    if (ledId > 0) return ledId.toString();
    if (uid > 0) return uid.toString();
    return '';
  }

  factory LoginUser.fromJson(
    Map<String, dynamic> json, {
    String fallbackMemId = '',
  }) {
    final String parsedMemId = (json['mem_id'] ??
            json['member_id'] ??
            json['memberId'] ??
            fallbackMemId)
        .toString()
        .trim();
    return LoginUser(
      uid: _parseInt(json['uid']),
      cid: _parseInt(json['cid']),
      ledId: _parseInt(json['led_id']),
      name: (json['name'] ?? '').toString().trim(),
      mobile: (json['mobile'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      bid: (json['bid'] ?? '').toString().trim(),
      route: (json['route'] ?? '').toString().trim(),
      defAcc: (json['def_acc'] ?? '').toString().trim(),
      compName: (json['comp_name'] ?? '').toString().trim(),
      token: (json['token'] ?? '').toString().trim(),
      deviceId: (json['device_id'] ?? '').toString().trim(),
      memId: parsedMemId,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'uid': uid,
      'cid': cid,
      'led_id': ledId,
      'mem_id': memId,
      'name': name,
      'mobile': mobile,
      'email': email,
      'bid': bid,
      'route': route,
      'def_acc': defAcc,
      'comp_name': compName,
      'token': token,
      'device_id': deviceId,
    };
  }

  LoginUser copyWith({
    int? uid,
    int? cid,
    int? ledId,
    String? name,
    String? mobile,
    String? email,
    String? bid,
    String? route,
    String? defAcc,
    String? compName,
    String? token,
    String? deviceId,
    String? memId,
  }) {
    return LoginUser(
      uid: uid ?? this.uid,
      cid: cid ?? this.cid,
      ledId: ledId ?? this.ledId,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      bid: bid ?? this.bid,
      route: route ?? this.route,
      defAcc: defAcc ?? this.defAcc,
      compName: compName ?? this.compName,
      token: token ?? this.token,
      deviceId: deviceId ?? this.deviceId,
      memId: memId ?? this.memId,
    );
  }
}

/// Response returned by the OTP verification API (`type: 2531`).
class LoginVerifyOtpResponse {
  const LoginVerifyOtpResponse({
    required this.error,
    required this.errorMsg,
    required this.user,
  });

  final bool error;
  final String errorMsg;
  final LoginUser user;

  factory LoginVerifyOtpResponse.fromJson(Map<String, dynamic> json) {
    final Object? rawUser = json['user'];
    final Map<String, dynamic> userMap =
        rawUser is Map<String, dynamic> ? rawUser : const <String, dynamic>{};
    final String topLevelMemId =
        (json['mem_id'] ?? json['member_id'] ?? json['memberId'] ?? '')
            .toString()
            .trim();
    return LoginVerifyOtpResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? '').toString().trim(),
      user: LoginUser.fromJson(userMap, fallbackMemId: topLevelMemId),
    );
  }
}

/// Response returned by the logout API (`type: 2537`).
class LoginLogoutResponse {
  const LoginLogoutResponse({
    required this.error,
    required this.errorMsg,
    required this.type,
    required this.userId,
    required this.cid,
    required this.deviceId,
  });

  final bool error;
  final String errorMsg;
  final int type;
  final String userId;
  final String cid;
  final String deviceId;

  factory LoginLogoutResponse.fromJson(Map<String, dynamic> json) {
    return LoginLogoutResponse(
      error: json['error'] == true,
      errorMsg: (json['error_msg'] ?? json['message'] ?? '').toString().trim(),
      type: _parseInt(json['type']),
      userId: (json['user_id'] ?? '').toString().trim(),
      cid: (json['cid'] ?? '').toString().trim(),
      deviceId: (json['device_id'] ?? '').toString().trim(),
    );
  }
}

/// Demo / Play Store review account (`9876543210` / OTP `123456`).
///
/// For this number only, dummy `lt`, `ln`, and `device_id` values are passed
/// without requesting location/device access, and demo responses are returned
/// so the app runs cleanly in Chrome and emulators as well.
class DemoAccountHelper {
  const DemoAccountHelper._();

  static const String demoMobile = '9876543210';
  static const String demoOtp = '123456';
  static const String demoDeviceId = 'demo_device_9876543210';
  static const String demoLatitude = DeviceContextHelper.defaultLatitude;
  static const String demoLongitude = DeviceContextHelper.defaultLongitude;
  static const String demoFToken = 'demo_f_token_9876543210';
  static const String demoToken = 'demo_token_9876543210';
  static const int demoUid = 9999;
  static const int demoCid = 83284898;
  static const String demoMemId = 'TN/CBE/DEMO/1001';
  static const String demoName = 'Demo Shareholder';
  static const String demoEmail = 'demo@ruralsociety.coop.in';
  static const String demoCompName = 'RUMSA co-operative society ltd';

  static const DeviceContext demoDeviceContext = DeviceContext(
    deviceId: demoDeviceId,
    latitude: demoLatitude,
    longitude: demoLongitude,
  );

  /// Tracks whether the active session belongs to the demo account.
  static bool isDemoSession = false;
  static String demoProfileName = demoName;
  static String demoProfileEmail = demoEmail;
  static String demoProfileAddress = 'Coimbatore, Tamil Nadu';

  static void updateDemoProfile({
    required String name,
    required String email,
    required String address,
  }) {
    demoProfileName = name.trim().isNotEmpty ? name.trim() : demoName;
    demoProfileEmail = email.trim();
    demoProfileAddress = address.trim();
  }

  static Map<String, dynamic> get demoProfileJson => <String, dynamic>{
        'error': false,
        'error_msg': 'Success',
        'name': demoProfileName,
        'mem_id': demoMemId,
        'email': demoProfileEmail,
        'phone': demoMobile,
        'society': demoCompName,
        'address': demoProfileAddress,
        'member_since': '17 December 2026',
        'aadhar': '',
        'pan': '',
      };

  static bool isDemoMobile(String? mobile) =>
      (mobile ?? '').trim() == demoMobile;

  static bool isDemoUser(LoginUser? user) {
    if (user == null) return false;
    return isDemoMobile(user.mobile) ||
        user.token.trim() == demoToken ||
        (user.uid == demoUid && user.memId.trim() == demoMemId);
  }

  static void syncFromUser(LoginUser? user) {
    isDemoSession = isDemoUser(user);
  }

  static bool isDemoActive(LoginUser? user) =>
      isDemoUser(user) || (user == null && isDemoSession);

  static LoginRequestOtpResponse demoOtpResponse({required String cid}) {
    final int parsedCid = int.tryParse(cid.trim()) ?? demoCid;
    return LoginRequestOtpResponse(
      error: false,
      errorMsg: 'Allow to next page',
      userId: demoUid,
      cid: parsedCid,
      compName: demoCompName,
      name: demoName,
      mobile: demoMobile,
      otp: demoOtp,
      deviceId: demoDeviceId,
      fToken: demoFToken,
    );
  }

  static LoginVerifyOtpResponse demoVerifyResponse({required String cid}) {
    final int parsedCid = int.tryParse(cid.trim()) ?? demoCid;
    return LoginVerifyOtpResponse(
      error: false,
      errorMsg: 'Login Successful',
      user: LoginUser(
        uid: demoUid,
        cid: parsedCid,
        ledId: demoUid,
        memId: demoMemId,
        name: demoName,
        mobile: demoMobile,
        email: demoEmail,
        bid: '',
        route: '',
        defAcc: '',
        compName: demoCompName,
        token: demoToken,
        deviceId: demoDeviceId,
      ),
    );
  }

  static Map<String, dynamic> get demoMySchemesJson => <String, dynamic>{
        'error': false,
        'error_msg': 'Success',
        'led_id': demoUid,
        'name': demoName,
        'count': 2,
        'schemes': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'cert_no': '2026/CERT/001',
            'fdrd_no': '',
            'scheme_code': 'TN/CBE/DEMO/SDSB/1001',
            'scheme_type': 1,
            'date': '2026-06-11',
            'branch': '1',
            'mem_id': demoMemId,
            'fh_name': 'Sathish',
            'contact_no': demoMobile,
            'installment': '100.00',
            'period': 12,
            'roi': '0.00',
            'amount': '36000.00',
            'amount_words': 'Thirty Six Thousand Only',
            'mat_date': '2027-06-11',
          },
          <String, dynamic>{
            'id': 4,
            'cert_no': '2026/CERT/004',
            'fdrd_no': '',
            'scheme_code': 'TN/CBE/DEMO/DVMSB/1001',
            'scheme_type': 2,
            'date': '2026-12-03',
            'branch': '1',
            'mem_id': demoMemId,
            'fh_name': 'Sathish',
            'contact_no': demoMobile,
            'installment': '1000.00',
            'period': 12,
            'roi': '0.00',
            'amount': '12000.00',
            'amount_words': 'Twelve Thousand Only',
            'mat_date': '2027-12-03',
          },
        ],
      };

  static Map<String, dynamic> demoSchemeDetailsJson(int schemeId) {
    final bool isDaily = schemeId == 1;
    return <String, dynamic>{
      'error': false,
      'id': schemeId,
      'cert_no': isDaily ? '2026/CERT/001' : '2026/CERT/004',
      'scheme_code': isDaily
          ? 'TN/CBE/DEMO/SDSB/1001'
          : 'TN/CBE/DEMO/DVMSB/1001',
      'paid_count': isDaily ? 4 : 2,
      'pending_count': isDaily ? 356 : 10,
      'error_msg': 'Next due',
      'next_due': <String, dynamic>{
        'date': '2027-01-05',
        'amount': isDaily ? 100 : 1000,
        'paid': 0,
        'balance': isDaily ? '100' : '1000',
        'is_overdue': false,
      },
      'balance_amount': isDaily ? 400 : 2000,
      'overdue_count': 0,
    };
  }

  static Map<String, dynamic> demoReceiptsJson(int schemeId) =>
      <String, dynamic>{
        'error': false,
        'error_msg': 'Success',
        'id': schemeId,
        'cert_no': '2026/CERT/001',
        'scheme_code': 'TN/CBE/DEMO/SDSB/1001',
        'count': 0,
        'total_amount': 0,
        'receipts': <Map<String, dynamic>>[],
      };

  static Map<String, dynamic> get demoPaymentQrJson => <String, dynamic>{
        'error': false,
        'error_msg': 'Success',
        'cid': demoCid,
        'upi_id': 'ruralsocietytnkl@indianbk',
        'qr': '',
        'acc_name': 'Rural Society',
        'acc_no': '8020222375',
        'ifsc': 'IDIB000K018',
      };

  static Map<String, dynamic> demoPaymentProofJson({
    required int id,
    required int ledId,
  }) =>
      <String, dynamic>{
        'error': false,
        'error_msg': 'Proof updated',
        'id': id,
        'led_id': ledId > 0 ? ledId : demoUid,
        'proof_img': '',
      };

  static Map<String, dynamic> get demoShareCertificateJson =>
      <String, dynamic>{
        'error': false,
        'message': 'Data fetched successfully',
        'led_id': demoUid,
        'mem_id': demoMemId,
        'name': demoName,
        'mobile': demoMobile,
        'print_url':
            'https://ruralsociety.coop.in/wapp/api/print/share_certificate_print.php?cid=$demoCid&id=1',
      };

  static List<Map<String, dynamic>> get demoSocietySchemesJson =>
      <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'name': 'Surabhi Daily Sharing Benifit Scheme',
          'code': 'SDSB',
          'scheme_type': 1,
          'scheme_type_name': 'FD',
          'scheme_img': '',
        },
        <String, dynamic>{
          'id': 2,
          'name': 'Akshaya Multiple Sharing Benifit Scheme',
          'code': 'AMSB',
          'scheme_type': 1,
          'scheme_type_name': 'FD',
          'scheme_img': '',
        },
        <String, dynamic>{
          'id': 3,
          'name': 'Dhana Viruksham Monthly Sharing Benifit Scheme',
          'code': 'DVMSB',
          'scheme_type': 2,
          'scheme_type_name': 'RD',
          'scheme_img': '',
        },
        <String, dynamic>{
          'id': 4,
          'name': 'Viruksham Fixed sharing Benifit scheme',
          'code': 'VFSB',
          'scheme_type': 2,
          'scheme_type_name': 'RD',
          'scheme_img': '',
        },
      ];
}

/// Exception thrown when a login or OTP verification API request fails.
class LoginApiException implements Exception {
  const LoginApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// API client for mobile login (`type: 2530`) and OTP verification (`type: 2531`).
class LoginApi {
  LoginApi({
    http.Client? client,
    Future<DeviceContext> Function()? deviceContextLoader,
  })  : _client = client ?? http.Client(),
        _deviceContextLoader =
            deviceContextLoader ?? DeviceContextHelper.fetch;

  static const String baseUrl = 'https://ruralsociety.coop.in/wapp/api/mobile/';
  static const String defaultCid = '83284898';

  final http.Client _client;
  final Future<DeviceContext> Function() _deviceContextLoader;

  Future<LoginRequestOtpResponse> requestOtp({
    required String mobile,
    String cid = defaultCid,
  }) async {
    if (DemoAccountHelper.isDemoMobile(mobile)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[LoginApi] Demo Request OTP: {cid: $cid, mobile: ${mobile.trim()}, device_id: ${demoCtx.deviceId}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, type: 2530}',
      );
      return DemoAccountHelper.demoOtpResponse(cid: cid);
    }

    final DeviceContext context =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final Map<String, dynamic> decoded = await _postForm(<String, String>{
      'cid': cid,
      'mobile': mobile,
      'device_id': context.deviceId,
      'lt': context.latitude,
      'ln': context.longitude,
      'type': '2530',
    });
    return LoginRequestOtpResponse.fromJson(decoded);
  }

  Future<LoginVerifyOtpResponse> verifyOtp({
    required String mobile,
    required String otp,
    required String fToken,
    String? deviceId,
    String cid = defaultCid,
  }) async {
    if (DemoAccountHelper.isDemoMobile(mobile)) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[LoginApi] Demo Verify OTP: {cid: $cid, mobile: ${mobile.trim()}, device_id: ${demoCtx.deviceId}, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, type: 2531}',
      );
      if (otp.trim() != DemoAccountHelper.demoOtp) {
        throw const LoginApiException('Invalid OTP. Please enter 123456.');
      }
      DemoAccountHelper.isDemoSession = true;
      return DemoAccountHelper.demoVerifyResponse(cid: cid);
    }

    final DeviceContext context =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String resolvedDeviceId =
        (deviceId != null && deviceId.trim().isNotEmpty)
            ? deviceId.trim()
            : context.deviceId;
    final Map<String, dynamic> decoded = await _postForm(<String, String>{
      'cid': cid,
      'lt': context.latitude,
      'ln': context.longitude,
      'mobile': mobile.trim(),
      'otp': otp.trim(),
      'f_token': fToken.trim(),
      'device_id': resolvedDeviceId,
      'type': '2531',
    });
    DemoAccountHelper.isDemoSession = false;
    return LoginVerifyOtpResponse.fromJson(decoded);
  }

  /// Logs out the authenticated [user] on the backend (`type: 2537`).
  Future<LoginLogoutResponse> logout({required LoginUser user}) async {
    final bool isDemo = DemoAccountHelper.isDemoUser(user);
    DemoAccountHelper.isDemoSession = false;
    final String resolvedCid =
        user.cid > 0 ? user.cid.toString() : defaultCid;
    final int resolvedUserId = user.uid > 0 ? user.uid : user.ledId;
    if (isDemo) {
      const DeviceContext demoCtx = DemoAccountHelper.demoDeviceContext;
      debugPrint(
        '[LoginApi] Demo Logout: {type: 2537, cid: $resolvedCid, lt: ${demoCtx.latitude}, ln: ${demoCtx.longitude}, device_id: ${demoCtx.deviceId}, user_id: $resolvedUserId}',
      );
      return LoginLogoutResponse(
        error: false,
        errorMsg: 'Logout Successful',
        type: 2537,
        userId: resolvedUserId.toString(),
        cid: resolvedCid,
        deviceId: demoCtx.deviceId,
      );
    }

    final DeviceContext context =
        DeviceContextHelper.sanitize(await _deviceContextLoader());
    final String resolvedDeviceId = user.deviceId.trim().isNotEmpty
        ? user.deviceId.trim()
        : context.deviceId;
    final Map<String, String> payload = <String, String>{
      'type': '2537',
      'cid': resolvedCid,
      'lt': context.latitude,
      'ln': context.longitude,
      'device_id': resolvedDeviceId,
      'user_id': resolvedUserId.toString(),
      'f_token': user.token,
    };

    try {
      final Map<String, dynamic> decoded = await _postForm(payload);
      return LoginLogoutResponse.fromJson(decoded);
    } on LoginApiException catch (error) {
      final String lower = error.message.toLowerCase();
      if (lower.contains('already logged out') ||
          lower.contains('invalid token')) {
        return LoginLogoutResponse(
          error: true,
          errorMsg: error.message,
          type: 2537,
          userId: resolvedUserId.toString(),
          cid: resolvedCid,
          deviceId: resolvedDeviceId,
        );
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _postForm(Map<String, String> body) async {
    try {
      final String encodedBody = Uri(queryParameters: body).query;
      debugPrint('[LoginApi] POST $baseUrl');
      debugPrint('[LoginApi] Request: $body');

      final http.Response response = await _client
          .post(
            Uri.parse(baseUrl),
            headers: const <String, String>{
              'Content-Type': 'application/x-www-form-urlencoded',
              'Accept': 'application/json',
            },
            body: encodedBody,
          )
          .timeout(const Duration(seconds: 20));

      debugPrint('[LoginApi] Response (${response.statusCode}): ${response.body}');

      if (response.statusCode != 200) {
        if (response.statusCode == 500 && body['type'] == '2531') {
          throw const LoginApiException(
            'OTP session expired or invalid (HTTP 500). Please tap Resend OTP.',
          );
        }
        throw LoginApiException(
          'Server error (HTTP ${response.statusCode}). Please try again.',
        );
      }

      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const LoginApiException('Unexpected server response.');
      }

      if (decoded['error'] == true) {
        final String message =
            (decoded['error_msg'] ?? decoded['message'] ?? 'Request failed.')
                .toString()
                .trim();
        throw LoginApiException(
          message.isEmpty ? 'Request failed. Please try again.' : message,
        );
      }

      return decoded;
    } on LoginApiException {
      rethrow;
    } on TimeoutException catch (e) {
      debugPrint('[LoginApi] Timeout: $e');
      throw const LoginApiException('Request timed out. Please try again.');
    } catch (e) {
      debugPrint('[LoginApi] Error: $e');
      throw const LoginApiException(
        'Could not connect to the server. Please try again.',
      );
    }
  }
}

int _parseInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
