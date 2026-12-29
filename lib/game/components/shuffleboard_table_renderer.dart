import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/pukhuk_board_skins.dart';

/// Stateless canvas renderer for the 3.66 m shuffleboard table.
///
/// Switching [PukHukBoardSkin] updates visuals immediately without modifying
/// any Box2D physics friction or restitution constants.
class ShuffleboardTableRenderer {
  const ShuffleboardTableRenderer._();

  static const double gutterWidth = 0.1;
  static const List<double> zoneFractions = [0.66, 0.77, 0.88];
  static const double hangerStartFraction = 0.98;

  static void render({
    required Canvas canvas,
    required double width,
    required double length,
    required PukHukBoardSkin skin,
    ui.Image? surfaceTexture,
  }) {
    // 1. Gutter troughs
    final gutterPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(-gutterWidth, 0),
        Offset(width + gutterWidth, 0),
        skin.gutterColors,
        const [0.0, 0.5, 1.0],
      );
    canvas.drawRect(
      Rect.fromLTWH(
        -gutterWidth,
        -gutterWidth,
        width + (2 * gutterWidth),
        length + gutterWidth,
      ),
      gutterPaint,
    );

    // Rail edge shadows
    final railShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawRect(Rect.fromLTWH(-0.015, 0, 0.015, length), railShadowPaint);
    canvas.drawRect(Rect.fromLTWH(width, 0, 0.015, length), railShadowPaint);

    // 2. Playing surface (CDN/bundled texture only for classic maple; otherwise themed lane)
    if (surfaceTexture != null && skin.id == PukHukBoardSkins.classicMaple.id) {
      canvas.drawImageRect(
        surfaceTexture,
        Rect.fromLTWH(
          0,
          0,
          surfaceTexture.width.toDouble(),
          surfaceTexture.height.toDouble(),
        ),
        Rect.fromLTWH(0, 0, width, length),
        Paint(),
      );
    } else {
      _renderThemedPlanks(canvas, width, length, skin);
    }

    // 3. Foul line, scoring zones (1, 2, 3), and hanger lip
    _renderScoringZones(canvas, width, length, skin);
  }

  static void _renderThemedPlanks(
    Canvas canvas,
    double width,
    double length,
    PukHukBoardSkin skin,
  ) {
    const plankCount = 5;
    final plankWidth = width / plankCount;

    for (var i = 0; i < plankCount; i++) {
      final px = i * plankWidth;
      final plankRect = Rect.fromLTWH(px, 0, plankWidth, length);
      canvas.drawRect(
        plankRect,
        Paint()..color = skin.plankColors[i % skin.plankColors.length],
      );

      final grainPaint = Paint()
        ..color = skin.grainColor
        ..strokeWidth = 0.0012;
      for (var gx = 0.006; gx < plankWidth; gx += 0.01) {
        canvas.drawLine(Offset(px + gx, 0), Offset(px + gx, length), grainPaint);
      }

      final seamPaint = Paint()
        ..color = skin.seamColor
        ..strokeWidth = 0.0018;
      canvas.drawLine(Offset(px, 0), Offset(px, length), seamPaint);
    }

    // High-gloss lacquer reflection highlight
    final glossPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        Offset(width, 0),
        [
          Colors.white.withValues(alpha: 0.0),
          skin.glossHighlightColor,
          Colors.white.withValues(alpha: 0.0),
        ],
        const [0.25, 0.5, 0.75],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, width, length), glossPaint);
  }

  static void _renderScoringZones(
    Canvas canvas,
    double width,
    double length,
    PukHukBoardSkin skin,
  ) {
    final foulY = length * 0.5;
    canvas.drawLine(
      Offset(0, foulY),
      Offset(width, foulY),
      Paint()
        ..color = skin.foulLineColor.withValues(alpha: 0.65)
        ..strokeWidth = 0.004,
    );
    _drawZoneText(canvas, 'FOUL LINE', width / 2, foulY + 0.05, 0.022, skin.foulLineColor);

    final zoneColors = [skin.zone1Color, skin.zone2Color, skin.zone3Color];
    for (var i = 0; i < zoneFractions.length; i++) {
      final y = length * (1.0 - zoneFractions[i]);
      canvas.drawLine(
        Offset(0, y),
        Offset(width, y),
        Paint()
          ..color = zoneColors[i].withValues(alpha: 0.88)
          ..strokeWidth = 0.005,
      );
    }

    final hangerY = length * (1.0 - hangerStartFraction);
    canvas.drawLine(
      Offset(0, hangerY),
      Offset(width, hangerY),
      Paint()
        ..color = skin.hangerColor
        ..strokeWidth = 0.006,
    );

    final yZone1 = (length * (1.0 - 0.66) + length * (1.0 - 0.77)) / 2;
    _drawZoneText(canvas, '1', width / 2, yZone1, 0.055, skin.zone1Color);

    final yZone2 = (length * (1.0 - 0.77) + length * (1.0 - 0.88)) / 2;
    _drawZoneText(canvas, '2', width / 2, yZone2, 0.055, skin.zone2Color);

    final yZone3 = (length * (1.0 - 0.88) + hangerY) / 2;
    _drawZoneText(canvas, '3', width / 2, yZone3, 0.055, skin.zone3Color);

    _drawZoneText(canvas, '4 HANGER', width / 2, hangerY * 0.5, 0.016, skin.hangerColor);
  }

  static void _drawZoneText(
    Canvas canvas,
    String text,
    double x,
    double y,
    double sizeMeters,
    Color color,
  ) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 32,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.translate(x, y);
    final scale = sizeMeters / 32.0;
    canvas.scale(scale, scale);
    textPainter.paint(canvas, Offset(-textPainter.width / 2, -textPainter.height / 2));
    canvas.restore();
  }
}
