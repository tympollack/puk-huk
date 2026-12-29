import 'package:flutter_test/flutter_test.dart';
import 'package:puk_huk/engine/elo_calculator.dart';

void main() {
  group('EloCalculator', () {
    test('equal ratings win yields symmetric +16 / -16 at K=32', () {
      final result = EloCalculator.calculate(
        playerAElo: 1200,
        playerBElo: 1200,
        scoreA: 1.0,
      );

      expect(result.playerADelta, 16);
      expect(result.playerBDelta, -16);
      expect(result.playerANewElo, 1216);
      expect(result.playerBNewElo, 1184);
      expect(result.isZeroSum, isTrue);
    });

    test('upset win transfers more points than expected win', () {
      final upset = EloCalculator.calculate(
        playerAElo: 1000,
        playerBElo: 1400,
        scoreA: 1.0,
      );
      final expected = EloCalculator.calculate(
        playerAElo: 1400,
        playerBElo: 1000,
        scoreA: 1.0,
      );

      expect(upset.playerADelta, greaterThan(expected.playerADelta));
      expect(upset.isZeroSum, isTrue);
      expect(expected.isZeroSum, isTrue);
      expect(upset.playerADelta, 29);
      expect(upset.playerBDelta, -29);
    });

    test('tie between equal players yields zero delta', () {
      final draw = EloCalculator.calculate(
        playerAElo: 1500,
        playerBElo: 1500,
        scoreA: 0.5,
      );

      expect(draw.playerADelta, 0);
      expect(draw.playerBDelta, 0);
      expect(draw.isZeroSum, isTrue);
    });

    test('tie between unequal players rewards underdog symmetrically', () {
      final draw = EloCalculator.calculate(
        playerAElo: 1200,
        playerBElo: 1600,
        scoreA: 0.5,
      );

      expect(draw.playerADelta, greaterThan(0));
      expect(draw.playerBDelta, lessThan(0));
      expect(draw.isZeroSum, isTrue);
    });

    test('respects min/max ELO clamps', () {
      final low = EloCalculator.calculate(
        playerAElo: 105,
        playerBElo: 105,
        scoreA: 0.0,
      );
      final high = EloCalculator.calculate(
        playerAElo: 9995,
        playerBElo: 9995,
        scoreA: 1.0,
      );

      expect(low.playerANewElo, EloCalculator.minElo);
      expect(high.playerANewElo, EloCalculator.maxElo);
    });
  });
}
