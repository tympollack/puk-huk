import '../data/models/game_session_model.dart';
import '../data/models/player_model.dart';

/// Deterministic offline sandbox fixtures for Puk Huk.
///
/// Strictly intended for local development and tests gated behind
/// `PUKHUK_MOCK_MODE=true`. Never imported or returned in production flows.
abstract final class MockPukHukFixtures {
  static const String localPlayerId = '11111111-1111-4111-8111-111111111111';
  static const String opponentId = '22222222-2222-4222-8222-222222222222';
  static const String thirdPlayerId = '33333333-3333-4333-8333-333333333333';
  static const String activeSessionId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  static const String completedMatchId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

  static final DateTime _baseTimestamp = DateTime.utc(2026, 12, 1, 18, 0, 0);

  /// Synthetic players covering bronze/silver/gold/diamond tiers and personal bests.
  static List<PlayerModel> get players => [
        PlayerModel(
          uid: localPlayerId,
          displayName: 'Sandbox Slider',
          elo: 1480,
          unrankedElo: 1240,
          tier: 'silver',
          wins: 14,
          losses: 9,
          totalGames: 23,
          winStreak: 3,
          bestWinStreak: 5,
          highestPuckSpeed: 3.42,
          longestPuckDistance: 3.58,
          totalPucksThrown: 184,
          achievements: const ['first_win', 'sharpshooter'],
          isOnline: true,
          createdAt: _baseTimestamp,
          lastSeen: _baseTimestamp,
        ),
        PlayerModel(
          uid: opponentId,
          displayName: 'Maple Tactician',
          elo: 1625,
          unrankedElo: 1310,
          tier: 'gold',
          wins: 28,
          losses: 12,
          totalGames: 40,
          winStreak: 2,
          bestWinStreak: 7,
          highestPuckSpeed: 3.85,
          longestPuckDistance: 3.63,
          totalPucksThrown: 320,
          achievements: const ['first_win', 'gold_tier', 'win_streak_5'],
          isOnline: true,
          createdAt: _baseTimestamp,
          lastSeen: _baseTimestamp,
        ),
        PlayerModel(
          uid: thirdPlayerId,
          displayName: 'Alpine Hanger',
          elo: 1840,
          unrankedElo: 1400,
          tier: 'diamond',
          wins: 51,
          losses: 11,
          totalGames: 62,
          winStreak: 6,
          bestWinStreak: 11,
          highestPuckSpeed: 4.18,
          longestPuckDistance: 3.66,
          totalPucksThrown: 496,
          achievements: const [
            'first_win',
            'gold_tier',
            'diamond_tier',
            'speed_demon',
          ],
          isOnline: false,
          createdAt: _baseTimestamp,
          lastSeen: _baseTimestamp,
        ),
      ];

  /// Mid-round active game session with 6 of 8 pucks thrown on the 3.66 m board.
  static GameSessionState get activeMidRoundSession => GameSessionState(
        status: 'active',
        themeId: 'classic_maple',
        turnNumber: 7,
        currentTurnPlayerId: localPlayerId,
        turnStartedAt: _baseTimestamp,
        scores: const {
          localPlayerId: 6,
          opponentId: 4,
        },
        lastAction: ActionModel(
          playerId: opponentId,
          vectorX: 0.08,
          vectorY: -2.42,
          rotation: -1.15,
          force: 0.044,
          timestamp: _baseTimestamp,
        ),
        boardState: const [
          PuckStateModel(
            puckId: 'puck-1',
            ownerId: localPlayerId,
            x: 0.24,
            y: 1.05,
            status: 'scoring',
          ),
          PuckStateModel(
            puckId: 'puck-2',
            ownerId: opponentId,
            x: 0.31,
            y: 0.72,
            status: 'scoring',
          ),
          PuckStateModel(
            puckId: 'puck-3',
            ownerId: localPlayerId,
            x: 0.27,
            y: 0.56,
            status: 'scoring',
          ),
          PuckStateModel(
            puckId: 'puck-4',
            ownerId: opponentId,
            x: 0.14,
            y: 0.94,
            status: 'scoring',
          ),
          PuckStateModel(
            puckId: 'puck-5',
            ownerId: localPlayerId,
            x: 0.42,
            y: 0.38,
            status: 'scoring',
          ),
          PuckStateModel(
            puckId: 'puck-6',
            ownerId: opponentId,
            x: 0.58,
            y: 1.18,
            status: 'knocked_off',
          ),
        ],
      );

  /// Synthetic completed match archive rows aligned with `pukhuk.matches` columns.
  static List<Map<String, dynamic>> get completedMatches => [
        {
          'id': completedMatchId,
          'player1_id': localPlayerId,
          'player2_id': opponentId,
          'winner_id': localPlayerId,
          'loser_id': opponentId,
          'status': 'completed',
          'match_type': 'ranked',
          'scheduled_at': _baseTimestamp.toIso8601String(),
          'winner_score': 15,
          'loser_score': 9,
          'winner_elo_change': 22,
          'loser_elo_change': -22,
          'winner_new_elo': 1480,
          'loser_new_elo': 1625,
        },
        {
          'id': 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
          'player1_id': thirdPlayerId,
          'player2_id': localPlayerId,
          'winner_id': thirdPlayerId,
          'loser_id': localPlayerId,
          'status': 'completed',
          'match_type': 'ranked',
          'scheduled_at':
              _baseTimestamp.subtract(const Duration(hours: 6)).toIso8601String(),
          'winner_score': 15,
          'loser_score': 11,
          'winner_elo_change': 9,
          'loser_elo_change': -9,
          'winner_new_elo': 1840,
          'loser_new_elo': 1458,
        },
      ];

  /// Leaderboard standings ordered by ELO descending.
  static List<LeaderboardEntry> get leaderboard {
    final sorted = [...players]..sort((a, b) => b.elo.compareTo(a.elo));
    return [
      for (var i = 0; i < sorted.length; i++)
        LeaderboardEntry(
          uid: sorted[i].uid,
          displayName: sorted[i].displayName,
          elo: sorted[i].elo,
          wins: sorted[i].wins,
          tier: sorted[i].tier,
          rank: i + 1,
        ),
    ];
  }

  /// Combined JSON bundle written by `tool/seed_mock.dart`.
  static Map<String, dynamic> toFixtureBundle() => {
        'mock_mode': true,
        'generated_for': 'puk-huk',
        'active_session_id': activeSessionId,
        'active_session': activeMidRoundSession.toJson(),
        'players': players.map((p) => p.toJson()).toList(),
        'leaderboard': leaderboard.map((e) => e.toJson()).toList(),
        'completed_matches': completedMatches,
      };
}
