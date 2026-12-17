import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:society_customer_app/api_service/login_api.dart';

/// Persists the authenticated [LoginUser] session and stores user details
/// (`name`, `email`, `comp_name`, `mem_id`, etc.) keyed against `uid`.
class SessionStorage {
  SessionStorage({
    this.saveOverride,
    this.loadOverride,
    this.loadByUserIdOverride,
    this.clearOverride,
  });

  static const MethodChannel _channel = MethodChannel(
    'com.societyshareholder.app/session',
  );

  final Future<void> Function(String json)? saveOverride;
  final Future<String?> Function()? loadOverride;
  final Future<String?> Function(int userId)? loadByUserIdOverride;
  final Future<void> Function()? clearOverride;

  /// Persists [user] as the active session and stores its details under `user.uid`.
  Future<void> saveUser(LoginUser user) async {
    DemoAccountHelper.syncFromUser(user);
    final String encoded = jsonEncode(user.toJson());
    try {
      if (saveOverride != null) {
        await saveOverride!(encoded);
        return;
      }
      await _channel.invokeMethod<bool>(
        'saveSession',
        <String, dynamic>{
          'sessionJson': encoded,
          'userId': user.uid > 0 ? user.uid.toString() : '',
        },
      );
    } on MissingPluginException {
      // Ignore in test environments where native channels are not registered.
    } catch (error) {
      debugPrint('[SessionStorage] Failed to save session: $error');
    }
  }

  /// Loads the active persisted [LoginUser], or `null` if none is stored.
  Future<LoginUser?> loadUser() async {
    try {
      final String? raw = loadOverride != null
          ? await loadOverride!()
          : await _channel.invokeMethod<String>('loadSession');
      return _decodeUser(raw);
    } on MissingPluginException {
      return null;
    } catch (error) {
      debugPrint('[SessionStorage] Failed to load session: $error');
      return null;
    }
  }

  /// Loads the stored [LoginUser] profile (`name`, `email`, `comp_name`, etc.)
  /// saved against [userId].
  Future<LoginUser?> loadUserById(int userId) async {
    if (userId <= 0) return null;
    try {
      final String? raw = loadByUserIdOverride != null
          ? await loadByUserIdOverride!(userId)
          : await _channel.invokeMethod<String>(
              'loadUserById',
              <String, dynamic>{'userId': userId.toString()},
            );
      return _decodeUser(raw);
    } on MissingPluginException {
      return null;
    } catch (error) {
      debugPrint('[SessionStorage] Failed to load user $userId: $error');
      return null;
    }
  }

  LoginUser? _decodeUser(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    final LoginUser user = LoginUser.fromJson(decoded);
    if ((user.uid <= 0 && user.ledId <= 0) || user.token.isEmpty) {
      return null;
    }
    DemoAccountHelper.syncFromUser(user);
    return user;
  }

  /// Clears the active authentication session (used on Log out).
  Future<void> clearUser() async {
    DemoAccountHelper.isDemoSession = false;
    try {
      if (clearOverride != null) {
        await clearOverride!();
        return;
      }
      await _channel.invokeMethod<bool>('clearSession');
    } on MissingPluginException {
      // Ignore in test environments where native channels are not registered.
    } catch (error) {
      debugPrint('[SessionStorage] Failed to clear session: $error');
    }
  }
}
