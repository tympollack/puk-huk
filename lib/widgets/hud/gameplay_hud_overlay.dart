import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/puk_huk_theme.dart';
import '../../models/shot_telemetry.dart';

/// Sleek, non-occluding telemetry HUD strip showing round turn points,
/// 8-puck pip counter, and session min/max speed & distance records.
class GameplayHudOverlay extends StatelessWidget {
  final int myScore;
  final int oppScore;
  final int activeTurnPoints;
  final int leadingZone; // 0 none, 1-3 scoring zone, 4 hanger
  final int pucksRemaining; // out of 8 total round pucks
  final ShotTelemetry telemetry;
  final Widget? trailingAction;

  const GameplayHudOverlay({
    super.key,
    required this.myScore,
    required this.oppScore,
    required this.activeTurnPoints,
    required this.leadingZone,
    required this.pucksRemaining,
    required this.telemetry,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 460;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16, vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          IgnorePointer(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                _TelemetryPill(
                  label: 'TURN PTS',
                  value: leadingZone == 4
                      ? '+$activeTurnPoints (HANGER)'
                      : (leadingZone > 0
                          ? '+$activeTurnPoints (Z$leadingZone)'
                          : '$activeTurnPoints'),
                  color: leadingZone >= 3
                      ? PukHukTheme.eloGold
                      : PukHukTheme.primary,
                ),
                _PuckPipPill(remaining: pucksRemaining.clamp(0, 8)),
                _TelemetryPill(
                  label: 'HI SPD',
                  value: ShotTelemetry.formatSpeed(telemetry.highestSpeed),
                  color: PukHukTheme.speedHigh,
                ),
                _TelemetryPill(
                  label: 'LO SPD',
                  value: ShotTelemetry.formatSpeed(telemetry.lowestSpeed),
                  color: PukHukTheme.speedLow,
                ),
                _TelemetryPill(
                  label: 'HI DST',
                  value: ShotTelemetry.formatDistance(telemetry.highestDistance),
                  color: PukHukTheme.primary,
                ),
                _TelemetryPill(
                  label: 'LO DST',
                  value: ShotTelemetry.formatDistance(telemetry.lowestDistance),
                  color: PukHukTheme.secondary,
                ),
              ],
            ),
          ),
          ?trailingAction,
        ],
      ),
    );
  }
}

class _TelemetryPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _TelemetryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xD90A0E17),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.orbitron(
              fontSize: 8,
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: GoogleFonts.orbitron(
              fontSize: 9.5,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PuckPipPill extends StatelessWidget {
  final int remaining;
  const _PuckPipPill({required this.remaining});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xD90A0E17),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: PukHukTheme.hudBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'PUCKS $remaining/8',
            style: GoogleFonts.orbitron(
              fontSize: 8,
              color: PukHukTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 5),
          for (var i = 0; i < 8; i++)
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < remaining
                    ? PukHukTheme.primary
                    : Colors.white.withValues(alpha: 0.14),
              ),
            ),
        ],
      ),
    );
  }
}
