import '../data/models/game_session_model.dart';

/// Pure Dart implementation of regulation 8-puck shuffleboard cancellation scoring.
///
/// Board coordinate convention:
/// - Launch end is at `y = boardLength` (3.66 m).
/// - Far edge (hanger lip) is at `y = 0.0`.
/// - Distance from launch is `boardLength - y`.
/// - Foul line is at `y = boardLength * 0.5`.
/// - Zone 1 (1 pt): `[0.66, 0.77)` of board length from launch.
/// - Zone 2 (2 pts): `[0.77, 0.88)` of board length from launch.
/// - Zone 3 (3 pts): `[0.88, 0.98)` of board length from launch.
/// - Hanger (4 pts): `[0.98, 1.0]` (overhanging the far edge without falling off).
/// - Pucks beyond `boardLength` distance (`y < 0`) or marked `knocked_off` score `0`.
/// - Only pucks belonging to the player with the single furthest valid scoring puck
///   score, counting only pucks strictly ahead of the opponent's best valid puck.
class RoundScoreResult {
  final String? roundWinnerId;
  final int pointsAwarded;
  final Map<String, int> updatedScores;
  final List<PuckStateModel> scoringPucks;
  final bool isMatchComplete;
  final String? matchWinnerId;

  const RoundScoreResult({
    required this.roundWinnerId,
    required this.pointsAwarded,
    required this.updatedScores,
    required this.scoringPucks,
    required this.isMatchComplete,
    required this.matchWinnerId,
  });
}

abstract final class CancellationScoring {
  static const double defaultBoardLength = 3.66;
  static const double defaultPuckRadius = 0.055;
  static const double foulLineFraction = 0.50;
  static const double zone1StartFraction = 0.66;
  static const double zone2StartFraction = 0.77;
  static const double zone3StartFraction = 0.88;
  static const double hangerStartFraction = 0.98;
  static const int winningScore = 15;
  static const int pucksPerRound = 8;

  /// Returns true when a puck centered at [y] still rests on or overhangs the
  /// lane (matching Forge2D's `pos.y < -radius` drop-off boundary).
  static bool isWithinFarEdge(
    double y, {
    double boardLength = defaultBoardLength,
    double puckRadius = defaultPuckRadius,
  }) =>
      y.isFinite && y >= -puckRadius && y <= boardLength;

  /// Returns zone points for a puck resting at [y] on a board of [boardLength].
  ///
  /// Returns `0` for pucks short of Zone 1, completely past the far edge
  /// (`y < -puckRadius`), or behind the foul line. Returns `1`, `2`, `3`, or
  /// `4` (hanger, including pucks overhanging the lip at `-puckRadius <= y <= 0`).
  static int pointsForY(
    double y, {
    double boardLength = defaultBoardLength,
    double puckRadius = defaultPuckRadius,
  }) {
    if (!isWithinFarEdge(y, boardLength: boardLength, puckRadius: puckRadius)) {
      return 0;
    }

    final distance = boardLength - y;
    final fraction = distance / boardLength;
    if (fraction < foulLineFraction || fraction < zone1StartFraction) return 0;
    if (fraction >= hangerStartFraction) return 4;
    if (fraction >= zone3StartFraction) return 3;
    if (fraction >= zone2StartFraction) return 2;
    return 1;
  }

  /// Evaluates standard cancellation scoring for a completed 8-puck round.
  static RoundScoreResult evaluateRound({
    required List<PuckStateModel> pucks,
    required Map<String, int> currentScores,
    required String player1Id,
    required String player2Id,
    double boardLength = defaultBoardLength,
    double puckRadius = defaultPuckRadius,
    int targetScore = winningScore,
  }) {
    final updatedScores = Map<String, int>.from(currentScores);

    final validPucks = pucks
        .where((p) =>
            p.status != 'knocked_off' &&
            isWithinFarEdge(p.y, boardLength: boardLength, puckRadius: puckRadius) &&
            (boardLength - p.y) / boardLength >= foulLineFraction)
        .toList()
      ..sort((a, b) => a.y.compareTo(b.y)); // smallest y = furthest down the board

    String? roundWinnerId;
    var pointsAwarded = 0;
    final scoringPucks = <PuckStateModel>[];

    if (validPucks.isNotEmpty) {
      final furthest = validPucks.first;
      roundWinnerId = furthest.ownerId;

      final bestOpponent = validPucks
          .where((p) => p.ownerId != roundWinnerId)
          .firstOrNull;
      final cutoffY = bestOpponent?.y ?? boardLength;

      // Exact tie for furthest puck cancels both players' points.
      if (bestOpponent != null && (furthest.y - bestOpponent.y).abs() < 1e-6) {
        roundWinnerId = null;
      } else {
        for (final puck in validPucks) {
          if (puck.ownerId == roundWinnerId && puck.y < cutoffY) {
            final pts = pointsForY(
              puck.y,
              boardLength: boardLength,
              puckRadius: puckRadius,
            );
            if (pts > 0) {
              pointsAwarded += pts;
              scoringPucks.add(puck);
            }
          }
        }
        if (pointsAwarded > 0) {
          updatedScores[roundWinnerId] =
              (updatedScores[roundWinnerId] ?? 0) + pointsAwarded;
        } else {
          roundWinnerId = null;
        }
      }
    }

    final p1Score = updatedScores[player1Id] ?? 0;
    final p2Score = updatedScores[player2Id] ?? 0;
    final isComplete = p1Score >= targetScore || p2Score >= targetScore;
    final matchWinnerId = isComplete
        ? (p1Score >= p2Score ? player1Id : player2Id)
        : null;

    return RoundScoreResult(
      roundWinnerId: roundWinnerId,
      pointsAwarded: pointsAwarded,
      updatedScores: updatedScores,
      scoringPucks: scoringPucks,
      isMatchComplete: isComplete,
      matchWinnerId: matchWinnerId,
    );
  }
}
