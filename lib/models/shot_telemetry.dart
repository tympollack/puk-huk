/// Pure shot telemetry tracker accumulating session min/max speed & distance.
class ShotTelemetry {
  final double? highestSpeed;
  final double? lowestSpeed;
  final double? highestDistance;
  final double? lowestDistance;
  final double? lastSpeed;
  final double? lastDistance;
  final int shotsRecorded;
  final int pucksRemainingInRound;

  const ShotTelemetry({
    this.highestSpeed,
    this.lowestSpeed,
    this.highestDistance,
    this.lowestDistance,
    this.lastSpeed,
    this.lastDistance,
    this.shotsRecorded = 0,
    this.pucksRemainingInRound = 8,
  });

  /// Records a completed throw and returns updated min/max telemetry.
  ShotTelemetry recordThrow({
    required double speed,
    required double distance,
    int? pucksRemaining,
  }) {
    final validSpeed = speed.isFinite && speed > 0;
    final validDistance = distance.isFinite && distance > 0;

    return ShotTelemetry(
      highestSpeed: validSpeed
          ? (highestSpeed == null || speed > highestSpeed! ? speed : highestSpeed)
          : highestSpeed,
      lowestSpeed: validSpeed
          ? (lowestSpeed == null || speed < lowestSpeed! ? speed : lowestSpeed)
          : lowestSpeed,
      highestDistance: validDistance
          ? (highestDistance == null || distance > highestDistance!
              ? distance
              : highestDistance)
          : highestDistance,
      lowestDistance: validDistance
          ? (lowestDistance == null || distance < lowestDistance!
              ? distance
              : lowestDistance)
          : lowestDistance,
      lastSpeed: validSpeed ? speed : lastSpeed,
      lastDistance: validDistance ? distance : lastDistance,
      shotsRecorded: shotsRecorded + (validSpeed || validDistance ? 1 : 0),
      pucksRemainingInRound:
          (pucksRemaining ?? (pucksRemainingInRound - 1)).clamp(0, 8),
    );
  }

  static String formatSpeed(double? value) =>
      (value == null || !value.isFinite || value <= 0)
          ? '--'
          : '${value.toStringAsFixed(2)} m/s';

  static String formatDistance(double? value) =>
      (value == null || !value.isFinite || value <= 0)
          ? '--'
          : '${value.toStringAsFixed(2)} m';
}
