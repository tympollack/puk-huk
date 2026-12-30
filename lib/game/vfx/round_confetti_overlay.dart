import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Celebratory confetti burst triggered on 3/4-point hangers or round wins.
///
/// Strictly respects `MediaQuery.disableAnimations` reduced-motion settings.
class RoundConfettiOverlay extends StatefulWidget {
  final int triggerCount;
  final Duration duration;
  final int particleCount;

  const RoundConfettiOverlay({
    super.key,
    required this.triggerCount,
    this.duration = const Duration(milliseconds: 1600),
    this.particleCount = 42,
  });

  @override
  State<RoundConfettiOverlay> createState() => _RoundConfettiOverlayState();
}

class _RoundConfettiOverlayState extends State<RoundConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_ConfettiPiece> _pieces;

  static const _palette = [
    Color(0xFF00E5FF),
    Color(0xFFFFD700),
    Color(0xFFFF6D00),
    Color(0xFF00C853),
    Color(0xFFFF4081),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _pieces = _generatePieces(widget.triggerCount);
    if (widget.triggerCount > 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant RoundConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount != oldWidget.triggerCount && widget.triggerCount > 0) {
      _pieces = _generatePieces(widget.triggerCount);
      _controller.forward(from: 0);
    }
  }

  List<_ConfettiPiece> _generatePieces(int seed) {
    final rng = math.Random(seed * 7919 + 31);
    return List.generate(widget.particleCount, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 0.9;
      final speed = 180 + rng.nextDouble() * 340;
      return _ConfettiPiece(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        size: 5 + rng.nextDouble() * 6,
        rotationSpeed: (rng.nextDouble() - 0.5) * 8,
        color: _palette[i % _palette.length],
        originXFraction: 0.25 + rng.nextDouble() * 0.5,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations || widget.triggerCount <= 0) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.isAnimating && _controller.value == 0) {
            return const SizedBox.shrink();
          }
          if (_controller.value >= 1.0) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(
              pieces: _pieces,
              progress: _controller.value,
            ),
          );
        },
      ),
    );
  }
}

class _ConfettiPiece {
  final double vx;
  final double vy;
  final double size;
  final double rotationSpeed;
  final Color color;
  final double originXFraction;

  const _ConfettiPiece({
    required this.vx,
    required this.vy,
    required this.size,
    required this.rotationSpeed,
    required this.color,
    required this.originXFraction,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiPiece> pieces;
  final double progress;

  const _ConfettiPainter({required this.pieces, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 1.6;
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    const gravity = 460.0;

    for (final p in pieces) {
      final x = size.width * p.originXFraction + p.vx * t;
      final y = size.height * 0.35 + p.vy * t + 0.5 * gravity * t * t;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
