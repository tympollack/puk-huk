import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:puk_huk/data/models/game_session_model.dart';

void main() {
  group('GameSessionState JSONB serialization', () {
    test('round-trips last_action and board_state coordinates cleanly', () {
      final ts = DateTime.utc(2026, 12, 29, 2, 30, 0);
      final original = GameSessionState(
        status: 'active',
        themeId: 'cyber_neon',
        turnNumber: 5,
        currentTurnPlayerId: 'player-a',
        turnStartedAt: ts,
        missedTurns: const {'player-a': 0, 'player-b': 1},
        reserveTime: const {'player-a': 30, 'player-b': 22},
        pausesUsed: const {'player-a': 1},
        scores: const {'player-a': 7, 'player-b': 4},
        lastAction: ActionModel(
          playerId: 'player-b',
          vectorX: -0.145,
          vectorY: -2.612,
          rotation: 1.75,
          force: 0.048,
          timestamp: ts,
        ),
        boardState: const [
          PuckStateModel(
            puckId: 'puck-1',
            ownerId: 'player-a',
            x: 0.281234,
            y: 0.442198,
            status: 'scoring',
          ),
          PuckStateModel(
            puckId: 'puck-2',
            ownerId: 'player-b',
            x: 0.59,
            y: 1.12,
            status: 'knocked_off',
          ),
        ],
      );

      final map = original.toJson();
      // Nested objects must serialize as plain Maps/Lists without jsonEncode workaround.
      expect(map['last_action'], isA<Map<String, dynamic>>());
      expect(map['board_state'], isA<List<dynamic>>());
      expect((map['board_state'] as List).first, isA<Map<String, dynamic>>());

      final encoded = jsonDecode(jsonEncode(map)) as Map<String, dynamic>;
      final restored = GameSessionState.fromJson(encoded);

      expect(restored.status, original.status);
      expect(restored.themeId, 'cyber_neon');
      expect(restored.turnNumber, 5);
      expect(restored.currentTurnPlayerId, 'player-a');
      expect(restored.scores, {'player-a': 7, 'player-b': 4});
      expect(restored.lastAction, isNotNull);
      expect(restored.lastAction!.vectorX, closeTo(-0.145, 1e-9));
      expect(restored.lastAction!.vectorY, closeTo(-2.612, 1e-9));
      expect(restored.lastAction!.rotation, closeTo(1.75, 1e-9));
      expect(restored.boardState.length, 2);
      expect(restored.boardState.first.x, closeTo(0.281234, 1e-9));
      expect(restored.boardState.first.y, closeTo(0.442198, 1e-9));
      expect(restored.boardState.last.status, 'knocked_off');
    });

    test('handles null last_action and empty board_state defaults', () {
      final restored = GameSessionState.fromJson({
        'status': 'waiting',
        'turn_number': 1,
        'current_turn_player_id': 'p1',
        'scores': {'p1': 0, 'p2': 0},
      });

      expect(restored.lastAction, isNull);
      expect(restored.boardState, isEmpty);
      expect(restored.themeId, 'cyberpunk');
      expect(restored.matchType, isNull);
    });

    test('preserves match_type across copyWith and JSON round-trip', () {
      final started = GameSessionState.fromJson({
        'status': 'active',
        'match_type': 'private',
        'turn_number': 1,
        'current_turn_player_id': 'host',
        'scores': {'host': 0, 'guest': 0},
        'board_state': [],
      });

      final completed = started.copyWith(status: 'completed', turnNumber: 8);
      final encoded = jsonDecode(jsonEncode(completed.toJson())) as Map<String, dynamic>;
      final restored = GameSessionState.fromJson(encoded);

      expect(encoded['match_type'], 'private');
      expect(restored.matchType, 'private');
    });
  });
}
