import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../core/providers/auth_provider.dart';
import '../data/models/player_model.dart';
import '../features/game/providers/game_providers.dart';
import '../features/lobby/screens/lobby_screen.dart';
import '../services/leaderboard_service.dart';
import '../services/match_history_service.dart';
import 'mock_pukhuk_fixtures.dart';

/// Returns true when offline mock mode is enabled and Supabase credentials are
/// unconfigured placeholders, so startup skips `Supabase.initialize` completely.
bool shouldBootInOfflineMockMode({
  required bool isMockMode,
  required String supabaseUrl,
  required String supabaseAnonKey,
}) {
  if (!isMockMode) return false;
  final trimmedUrl = supabaseUrl.trim();
  final trimmedKey = supabaseAnonKey.trim();
  return trimmedUrl.isEmpty ||
      trimmedUrl == 'YOUR_SUPABASE_URL' ||
      trimmedKey.isEmpty ||
      trimmedKey == 'YOUR_SUPABASE_ANON_KEY';
}

/// Riverpod provider overrides backing the zero-secret offline sandbox.
///
/// Strictly used when `PUKHUK_MOCK_MODE=true` without live credentials.
List<Override> buildOfflineMockOverrides() {
  final localPlayer = MockPukHukFixtures.players.first;
  final opponent = MockPukHukFixtures.players[1];

  final speedSorted = [...MockPukHukFixtures.players]
    ..sort((a, b) => b.highestPuckSpeed.compareTo(a.highestPuckSpeed));
  final speedBoard = [
    for (var i = 0; i < speedSorted.length; i++)
      LeaderboardEntry(
        uid: speedSorted[i].uid,
        displayName: speedSorted[i].displayName,
        elo: speedSorted[i].elo,
        wins: speedSorted[i].wins,
        tier: speedSorted[i].tier,
        rank: i + 1,
        highestPuckSpeed: speedSorted[i].highestPuckSpeed,
      ),
  ];

  final mockHistory = [
    MatchHistoryItem(
      sessionId: MockPukHukFixtures.activeSessionId,
      state: MockPukHukFixtures.activeMidRoundSession,
      createdAt: MockPukHukFixtures.activeMidRoundSession.turnStartedAt ??
          DateTime.utc(2026, 12, 1),
      opponent: opponent,
      isMyTurn: true,
      isCompleted: false,
    ),
  ];

  return [
    authStateProvider.overrideWithValue(
      const AsyncData(MockPukHukFixtures.localPlayerId),
    ),
    currentPlayerProvider.overrideWith(
      (ref) async => localPlayer,
    ),
    globalLeaderboardProvider.overrideWith(
      (ref) async => MockPukHukFixtures.leaderboard,
    ),
    globalSpeedLeaderboardProvider.overrideWith(
      (ref) async => speedBoard,
    ),
    matchHistoryProvider.overrideWith(
      (ref) async => mockHistory,
    ),
    activeTournamentsProvider.overrideWithValue(
      const AsyncData([]),
    ),
    gameSessionProvider(MockPukHukFixtures.activeSessionId).overrideWithValue(
      AsyncData(MockPukHukFixtures.activeMidRoundSession),
    ),
  ];
}
