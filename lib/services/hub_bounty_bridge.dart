import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/supabase_config.dart';

/// Non-blocking bridge emitting post-match attestation events to SunShade Hub's
/// `/api/v1/bounties/attest` endpoint with deterministic idempotency keys.
class HubBountyBridge {
  static const String eventTypeMatchCompleted = 'PUKHUK_MATCH_COMPLETED';

  final http.Client? _httpClient;
  final String _endpointUrl;

  HubBountyBridge({
    http.Client? httpClient,
    String? endpointUrl,
    Uri? currentUri,
  })  : _httpClient = httpClient,
        _endpointUrl = endpointUrl ??
            SupabaseConfig.hubBountyAttestUrl ??
            defaultEndpointFor(currentUri ?? Uri.base);

  /// Mirrors `SsoAuthHelper.hubLoginUriFor` environment routing so production
  /// bearer tokens are never sent to staging endpoints.
  static String defaultEndpointFor(Uri currentUri) {
    final host = currentUri.host.toLowerCase();
    final isStaging = host.contains('-stag') ||
        host.contains('staging') ||
        host.endsWith('.vercel.app') ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host.isEmpty;
    final base = isStaging
        ? 'https://hub-stag.sunshade.icu'
        : 'https://hub.sunshade.icu';
    return '$base/api/v1/bounties/attest';
  }

  /// Permits HTTPS everywhere and HTTP strictly on loopback developer hosts.
  static bool isSecureEndpoint(Uri uri) {
    if (uri.scheme == 'https' && uri.host.isNotEmpty) return true;
    if (uri.scheme == 'http') {
      final host = uri.host.toLowerCase();
      return host == 'localhost' || host == '127.0.0.1' || host == '::1';
    }
    return false;
  }

  /// Deterministic idempotency key preventing duplicate bounty payouts.
  static String idempotencyKeyForMatch({
    required String matchId,
    required String userId,
  }) =>
      'ph:match:$matchId:$userId';

  /// Emits `PUKHUK_MATCH_COMPLETED` safely. Network errors are logged and
  /// swallowed so post-match UX never blocks on Hub reachability.
  Future<bool> attestMatchCompleted({
    required String matchId,
    required String userId,
    required int userScore,
    required int opponentScore,
    required bool isRanked,
    String? accessToken,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final uri = Uri.tryParse(_endpointUrl);
    if (uri == null || !isSecureEndpoint(uri)) {
      debugPrint(
        '[HubBountyBridge] Refusing insecure or invalid attestation URL: $_endpointUrl',
      );
      return false;
    }

    final idempotencyKey = idempotencyKeyForMatch(
      matchId: matchId,
      userId: userId,
    );

    final payload = {
      'event_type': eventTypeMatchCompleted,
      'idempotency_key': idempotencyKey,
      'match_id': matchId,
      'user_id': userId,
      'won': userScore > opponentScore,
      'user_score': userScore,
      'opponent_score': opponentScore,
      'match_type': isRanked ? 'ranked' : 'unranked',
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
    };

    final client = _httpClient ?? http.Client();
    final shouldClose = _httpClient == null;
    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Idempotency-Key': idempotencyKey,
        if (accessToken != null && accessToken.isNotEmpty)
          'Authorization': 'Bearer $accessToken',
      };

      final response = await client
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(timeout);

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[HubBountyBridge] Attestation skipped gracefully: $e');
      return false;
    } finally {
      if (shouldClose) {
        client.close();
      }
    }
  }
}
