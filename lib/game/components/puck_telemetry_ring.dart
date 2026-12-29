import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

/// Dynamic angular velocity spin ring and directional speed vector gauge
/// drawn around moving pucks so players read curve and deceleration live.
class PuckTelemetryRing {
  const PuckTelemetryRing._();

  static void render({
    required Canvas canvas,
    required double radius,
    required Vector2 velocity,
    required double angularVelocity,
    Color speedColor = const Color(0xFF00E5FF),
    Color spinColorCw = const Color(0xFF00E5FF),
    Color spinColorCcw = const Color(0xFFFFAB00),
    double maxReferenceSpeed = 4.0,
  }) {
    final speed = velocity.length;
    if (speed < 0.08 && angularVelocity.abs() < 0.08) return;

    final speedRatio = (speed / maxReferenceSpeed).clamp(0.0, 1.0);
    if (speedRatio > 0.02) {
      final dir = velocity.normalized();
      final arrowLength = radius * (1.25 + speedRatio * 1.45);
      final end = Offset(dir.x * arrowLength, dir.y * arrowLength);

      final vectorPaint = Paint()
        ..color = speedColor.withValues(alpha: 0.45 + speedRatio * 0.45)
        ..strokeWidth = radius * 0.09
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(dir.x * radius * 1.15, dir.y * radius * 1.15),
        end,
        vectorPaint,
      );
    }

    if (angularVelocity.abs() > 0.08) {
      final spinRatio = (angularVelocity.abs() / 8.0).clamp(0.15, 1.0);
      final direction = angularVelocity >= 0 ? 1.0 : -1.0;
      final sweep = math.pi * 0.75 * spinRatio * direction;
      final ringPaint = Paint()
        ..color = (direction > 0 ? spinColorCw : spinColorCcw)
            .withValues(alpha: 0.35 + spinRatio * 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.07
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 1.32),
        -math.pi / 2,
        sweep,
        false,
        ringPaint,
      );
    }
  }
}
