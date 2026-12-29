import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Renders a pseudo-3D directional drop shadow and rotating specular metallic
/// rim reflection highlight around a shuffleboard puck.
class PuckShadowAndRim {
  const PuckShadowAndRim._();

  /// Draws an overhead-lit directional drop shadow underneath the puck base.
  static void drawDropShadow(
    Canvas canvas, {
    required double radius,
    Offset lightOffset = const Offset(0.008, 0.016),
    double opacity = 0.55,
  }) {
    final shadowPaint = Paint()
      ..shader = ui.Gradient.radial(
        lightOffset,
        radius * 1.15,
        [
          Colors.black.withValues(alpha: opacity),
          Colors.black.withValues(alpha: 0.0),
        ],
      );
    canvas.drawCircle(lightOffset, radius * 1.15, shadowPaint);
  }

  /// Draws a specular metallic rim highlight that rotates with [bodyAngle].
  static void drawSpecularRim(
    Canvas canvas, {
    required double radius,
    required double bodyAngle,
    required double angularVelocity,
    Color highlightColor = Colors.white,
  }) {
    final spinBoost = (angularVelocity.abs() / 10.0).clamp(0.0, 0.35);
    final rimPaint = Paint()
      ..color = highlightColor.withValues(alpha: 0.42 + spinBoost)
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.075
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.rotate(bodyAngle);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: radius * 0.92),
      -math.pi * 0.65,
      math.pi * 0.45,
      false,
      rimPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: radius * 0.92),
      math.pi * 0.35,
      math.pi * 0.25,
      false,
      rimPaint..color = highlightColor.withValues(alpha: 0.22 + spinBoost * 0.5),
    );
    canvas.restore();
  }
}
