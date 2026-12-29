import 'package:flutter_test/flutter_test.dart';
import 'package:puk_huk/data/models/game_session_model.dart';
import 'package:puk_huk/engine/cancellation_scoring.dart';

void main() {
  const p1 = '11111111-1111-4111-8111-111111111111';
  const p2 = '22222222-2222-4222-8222-222222222222';
  const boardLen = CancellationScoring.defaultBoardLength; // 3.66 m

  double yAtFraction(double fractionFromLaunch) =>
      boardLen * (1.0 - fractionFromLaunch);

  PuckStateModel puck(
    String id,
    String owner,
    double y, {
    String status = 'scoring',
  }) =>
      PuckStateModel(
        puckId: id,
        ownerId: owner,
        x: 0.28,
        y: y,
        status: status,
      );

  group('CancellationScoring.pointsForY', () {
    test('scores 0 behind foul line, before zone 1, or off far edge', () {
      expect(CancellationScoring.pointsForY(yAtFraction(0.30)), 0);
      expect(CancellationScoring.pointsForY(yAtFraction(0.65)), 0);
      expect(CancellationScoring.pointsForY(-0.06), 0); // fully beyond far lip (-0.055)
      expect(CancellationScoring.pointsForY(double.nan), 0);
      expect(CancellationScoring.pointsForY(double.infinity), 0);
    });

    test('scores zones 1, 2, 3 and 4-point hanger accurately', () {
      expect(CancellationScoring.pointsForY(yAtFraction(0.70)), 1);
      expect(CancellationScoring.pointsForY(yAtFraction(0.80)), 2);
      expect(CancellationScoring.pointsForY(yAtFraction(0.92)), 3);
      expect(CancellationScoring.pointsForY(yAtFraction(0.99)), 4);
      expect(CancellationScoring.pointsForY(0.0), 4);
    });

    test('awards hanger points for overhanging pucks and rejects fully fallen pucks', () {
      // Puck radius is 0.055m: y = -0.02 still overhangs the lane (0.035m overlap).
      expect(CancellationScoring.isWithinFarEdge(-0.02), isTrue);
      expect(CancellationScoring.pointsForY(-0.02), 4);
      expect(CancellationScoring.pointsForY(-0.055), 4);

      // Center past -0.055m means the entire puck cleared the lip.
      expect(CancellationScoring.isWithinFarEdge(-0.06), isFalse);
      expect(CancellationScoring.pointsForY(-0.06), 0);
    });
  });

  group('CancellationScoring.evaluateRound', () {
    test('counts settled overhanging hanger ahead of opponent pucks', () {
      final res = CancellationScoring.evaluateRound(
        pucks: [
          puck('hanger', p1, -0.02), // 4-pt hanger overhanging lip
          puck('opp', p2, yAtFraction(0.90)),
          puck('fallen', p1, -0.06), // cleared lip completely -> 0
        ],
        currentScores: {p1: 0, p2: 0},
        player1Id: p1,
        player2Id: p2,
      );

      expect(res.roundWinnerId, p1);
      expect(res.pointsAwarded, 4);
      expect(res.scoringPucks.map((p) => p.puckId), ['hanger']);
    });

    test('only furthest player scores pucks ahead of opponent best puck', () {
      final pucks = [
        puck('p1-1', p1, yAtFraction(0.99)), // 4 (hanger) - scores
        puck('p1-2', p1, yAtFraction(0.90)), // 3 - scores
        puck('p2-1', p2, yAtFraction(0.82)), // opponent cutoff (2 zone)
        puck('p1-3', p1, yAtFraction(0.72)), // behind opponent best - 0
        puck('p1-4', p1, -0.15), // beyond 3.66m - 0
        puck('p2-2', p2, yAtFraction(0.70)), // cancelled
        puck('p2-3', p2, yAtFraction(0.60)), // short
        puck('p2-4', p2, yAtFraction(0.95), status: 'knocked_off'), // ignored
      ];

      final res = CancellationScoring.evaluateRound(
        pucks: pucks,
        currentScores: {p1: 2, p2: 4},
        player1Id: p1,
        player2Id: p2,
      );

      expect(res.roundWinnerId, p1);
      expect(res.pointsAwarded, 7); // 4 + 3
      expect(res.updatedScores[p1], 9);
      expect(res.updatedScores[p2], 4);
      expect(res.scoringPucks.length, 2);
      expect(res.isMatchComplete, isFalse);
    });

    test('exact tie for furthest puck cancels round points', () {
      final y = yAtFraction(0.91);
      final res = CancellationScoring.evaluateRound(
        pucks: [puck('a', p1, y), puck('b', p2, y)],
        currentScores: {p1: 5, p2: 5},
        player1Id: p1,
        player2Id: p2,
      );

      expect(res.roundWinnerId, isNull);
      expect(res.pointsAwarded, 0);
      expect(res.updatedScores[p1], 5);
      expect(res.updatedScores[p2], 5);
    });

    test('marks match complete when a player reaches 15 points', () {
      final res = CancellationScoring.evaluateRound(
        pucks: [puck('a', p2, yAtFraction(0.99))],
        currentScores: {p1: 11, p2: 12},
        player1Id: p1,
        player2Id: p2,
      );

      expect(res.roundWinnerId, p2);
      expect(res.pointsAwarded, 4);
      expect(res.updatedScores[p2], 16);
      expect(res.isMatchComplete, isTrue);
      expect(res.matchWinnerId, p2);
    });
  });
}
