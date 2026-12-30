import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles `pukhuk://auth?code=<one_time_code>` PKCE deep-link callbacks and
/// anonymous guest voucher launches for local SunShade Flypack/Wi-Fi play.
class PukHukAuthHandler {
  static const String deepLinkScheme = 'pukhuk';
  static const String deepLinkHost = 'auth';

  final Future<void> Function(String code)? _exchangeCode;
  final Future<void> Function()? _signInAnonymously;

  const PukHukAuthHandler({
    Future<void> Function(String code)? exchangeCode,
    Future<void> Function()? signInAnonymously,
  })  : _exchangeCode = exchangeCode,
        _signInAnonymously = signInAnonymously;

  /// Parses a PKCE one-time `code` from a `pukhuk://auth?code=...` URI.
  /// Returns null for unrelated schemes, hosts, or missing/blank codes.
  static String? extractPkceCode(Uri uri) {
    if (uri.scheme.toLowerCase() != deepLinkScheme) return null;
    if (uri.host.toLowerCase() != deepLinkHost) return null;
    final code = uri.queryParameters['code']?.trim();
    if (code == null || code.isEmpty) return null;
    return code;
  }

  /// Handles an incoming `pukhuk://auth?code=...` deep link and returns true
  /// if a PKCE code was extracted and exchanged cleanly.
  Future<bool> handleDeepLink(Uri uri, {SupabaseClient? client}) async {
    final code = extractPkceCode(uri);
    if (code == null) return false;

    try {
      if (_exchangeCode != null) {
        await _exchangeCode(code);
        return true;
      }
      final supabase = client ?? Supabase.instance.client;
      await supabase.auth.exchangeCodeForSession(code);
      return true;
    } catch (e) {
      debugPrint('[PukHukAuthHandler] PKCE exchange failed: $e');
      return false;
    }
  }

  /// Authenticates an attendee using a local guest voucher session without
  /// requiring email/SMS sign-up.
  Future<bool> signInWithGuestVoucher({SupabaseClient? client}) async {
    try {
      if (_signInAnonymously != null) {
        await _signInAnonymously();
        return true;
      }
      final supabase = client ?? Supabase.instance.client;
      final response = await supabase.auth.signInAnonymously();
      return response.session != null || response.user != null;
    } catch (e) {
      debugPrint('[PukHukAuthHandler] Guest voucher auth failed: $e');
      return false;
    }
  }
}
