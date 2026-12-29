import 'package:flame/components.dart';

import '../../features/game/engine/particle_emitter_component.dart';

/// High-velocity friction wax/dust emitter with fixed-capacity object pooling.
///
/// Emits subtle dust plumes only when puck speed exceeds [minSpeedThreshold]
/// (`0.8 m/s` by default), preventing clutter and keeping allocations zero.
class FrictionDustEmitter extends PukHukParticleEmitter {
  static const double defaultMinSpeedThreshold = 0.8;
  final double minSpeedThreshold;

  FrictionDustEmitter({
    super.capacity = 120,
    this.minSpeedThreshold = defaultMinSpeedThreshold,
  });

  /// Emits wax/dust scaled proportionally to puck speed when above threshold.
  void emitForPuck(Vector2 position, Vector2 velocity) {
    final speed = velocity.length;
    if (speed <= minSpeedThreshold) return;

    final scaledCount = (speed / 1.2).round().clamp(1, 4);
    emitDust(position, velocity, count: scaledCount);
  }
}
