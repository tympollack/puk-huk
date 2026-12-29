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
  })  : _httpClient = httpClient,
        _endpointUrl = endpointUrl ??
            SupabaseConfig.hubBountyAttestUrl ??
            'https://hub-stag.sunshade.icu/api/v1/bounties/attest';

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
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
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
