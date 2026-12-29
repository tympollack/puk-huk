import 'dart:math' as math;

/// Pure zero-sum K=32 ELO calculator for deterministic tests and previews.
///
/// For live tiered matchmaking ratings matching `pukhuk.calculate_elo_delta`,
/// see `lib/services/elo_service.dart`.
class ZeroSumEloResult {
  final int playerANewElo;
  final int playerBNewElo;
  final int playerADelta;
  final int playerBDelta;

  const ZeroSumEloResult({
    required this.playerANewElo,
    required this.playerBNewElo,
    required this.playerADelta,
    required this.playerBDelta,
  });

  bool get isZeroSum => playerADelta + playerBDelta == 0;
}

abstract final class EloCalculator {
  static const int defaultKFactor = 32;
  static const int minElo = 100;
  static const int maxElo = 9999;

  /// Computes expected win probability for [rating] against [opponentRating].
  static double expectedScore(int rating, int opponentRating) =>
      1.0 / (1.0 + math.pow(10.0, (opponentRating - rating) / 400.0));

  /// Calculates symmetric zero-sum rating updates.
  ///
  /// [scoreA] is `1.0` for A win, `0.5` for draw/tie, `0.0` for B win.
  static ZeroSumEloResult calculate({
    required int playerAElo,
    required int playerBElo,
    required double scoreA,
    int kFactor = defaultKFactor,
  }) {
    final expectedA = expectedScore(playerAElo, playerBElo);
    final rawDeltaA = (kFactor * (scoreA - expectedA)).round();
    final deltaB = -rawDeltaA;

    return ZeroSumEloResult(
      playerANewElo: (playerAElo + rawDeltaA).clamp(minElo, maxElo),
      playerBNewElo: (playerBElo + deltaB).clamp(minElo, maxElo),
      playerADelta: rawDeltaA,
      playerBDelta: deltaB,
    );
  }
}
