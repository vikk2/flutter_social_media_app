import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:kaifinn_mobile/screens/auth/login_screen.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/services/share_service.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

/// Thrown when the API rejects our token (expired or invalid). The user is
/// already being sent back to the login screen by the time this surfaces, so
/// screens only need to avoid showing it as a normal failure.
class SessionExpiredException implements Exception {
  final String message;
  const SessionExpiredException([
    this.message = 'Session expired. Please log in again.',
  ]);

  @override
  String toString() => message;
}

class ApiClient {
  /// Lets the service layer navigate without a BuildContext. Wired up in main.dart.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  // A dead token makes every in-flight request 401 at once; without this we
  // would push the login screen once per request.
  static bool _redirecting = false;

  /// Decodes a response body, turning a 401 into a forced logout.
  ///
  /// Callers keep their own success-status checks and pass the decoded map to
  /// [errorFrom] on failure.
  static Map<String, dynamic> decode(http.Response response) {
    if (response.statusCode == 401) {
      _handleUnauthorized();
      throw const SessionExpiredException();
    }

    if (response.body.isEmpty) return <String, dynamic>{};
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Builds the exception for a failed response. The middleware reports auth
  /// problems under `error` while handlers use `message`, so check both before
  /// falling back to the caller's generic text.
  static Exception errorFrom(Map<String, dynamic> data, String fallback) {
    return Exception(data['message'] ?? data['error'] ?? fallback);
  }

  static void _handleUnauthorized() {
    if (_redirecting) return;
    _redirecting = true;

    // The token is already dead, so there is nothing to tell the server —
    // calling /auth/logout here would just 401 again. Everything else has to
    // match a manual sign-out, or the next account inherits these caches.
    AuthService().removeToken().then((_) {
      UserAvatar.invalidate();
      FollowStore.clear();
      ShareStore.clear();

      final navigator = navigatorKey.currentState;
      if (navigator == null) {
        _redirecting = false;
        return;
      }

      navigator
          .pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          )
          .whenComplete(() => _redirecting = false);
    });
  }
}
