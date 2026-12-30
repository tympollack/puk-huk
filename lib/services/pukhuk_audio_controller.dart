import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Backend abstraction so audio hooks are testable in headless `flutter test`
/// without platform channel crashes.
abstract class PukHukAudioBackend {
  Future<void> setGlideState({required double pitch, required double volume});
  Future<void> triggerImpact({
    required String kind,
    required double volume,
    required double pitch,
  });
  Future<void> triggerCheer({required int points, required double volume});
}

class _SafeSystemAudioBackend implements PukHukAudioBackend {
  const _SafeSystemAudioBackend();

  @override
  Future<void> setGlideState({
    required double pitch,
    required double volume,
  }) async {
    // No-op stub until bundled OGG glide audio plugin is enabled;
    // keeps browser autoplay and headless tests completely exception-free.
  }

  @override
  Future<void> triggerImpact({
    required String kind,
    required double volume,
    required double pitch,
  }) async {
    try {
      if (kind == 'rail' || kind == 'puck') {
        await HapticFeedback.lightImpact();
      }
    } catch (_) {
      // Ignore missing platform channels in web / headless test runners.
    }
  }

  @override
  Future<void> triggerCheer({
    required int points,
    required double volume,
  }) async {
    try {
      if (points >= 3) {
        await HapticFeedback.mediumImpact();
      } else if (points > 0) {
        await HapticFeedback.selectionClick();
      }
    } catch (_) {
      // Ignore missing platform channels.
    }
  }
}

/// Velocity-modulated wood glide and impact SFX controller for *Puk Huk*.
class PukHukAudioController extends ChangeNotifier {
  final PukHukAudioBackend _backend;

  bool _isMuted = false;
  double _glidePitch = 0.75;
  double _glideVolume = 0.0;
  int _lastImpactCount = 0;

  PukHukAudioController({PukHukAudioBackend? backend})
      : _backend = backend ?? const _SafeSystemAudioBackend();

  static final PukHukAudioController instance = PukHukAudioController();

  bool get isMuted => _isMuted;
  double get glidePitch => _glidePitch;
  double get glideVolume => _glideVolume;
  int get lastImpactCount => _lastImpactCount;

  static const double minGlidePitch = 0.75;
  static const double maxGlidePitch = 1.35;

  void toggleMute() {
    setMuted(!_isMuted);
  }

  void setMuted(bool muted) {
    if (_isMuted == muted) return;
    _isMuted = muted;
    if (_isMuted) {
      _glideVolume = 0.0;
      _safeRun(() => _backend.setGlideState(pitch: _glidePitch, volume: 0.0));
    }
    notifyListeners();
  }

  /// Modulates glide playback pitch (`0.75x` to `1.35x`) and volume based on
  /// normalized puck speed (`0.0` = at rest, `1.0` = max launch velocity).
  Future<void> updateGlideLoop(double speedNormalized) async {
    final clamped = speedNormalized.isFinite
        ? speedNormalized.clamp(0.0, 1.0)
        : 0.0;

    _glidePitch = minGlidePitch + (maxGlidePitch - minGlidePitch) * clamped;
    _glideVolume = (_isMuted || clamped < 0.03) ? 0.0 : clamped * 0.85;

    await _safeRun(
      () => _backend.setGlideState(pitch: _glidePitch, volume: _glideVolume),
    );
  }

  /// Velocity-scaled clack transient on puck-to-puck impact.
  Future<void> playPuckCollision(double impulse) async {
    if (_isMuted) return;
    final clamped = impulse.isFinite ? impulse.clamp(0.0, 5.0) : 0.0;
    if (clamped < 0.05) return;

    final volume = (clamped / 3.0).clamp(0.15, 1.0);
    final pitch = (0.9 + clamped * 0.08).clamp(0.85, 1.35);
    _lastImpactCount++;
    await _safeRun(
      () => _backend.triggerImpact(kind: 'puck', volume: volume, pitch: pitch),
    );
  }

  /// Metallic gutter/rail clang scaled to impact impulse.
  Future<void> playRailClang(double impulse) async {
    if (_isMuted) return;
    final clamped = impulse.isFinite ? impulse.clamp(0.0, 5.0) : 0.0;
    if (clamped < 0.05) return;

    final volume = (clamped / 3.5).clamp(0.12, 0.95);
    final pitch = (0.85 + clamped * 0.09).clamp(0.8, 1.3);
    _lastImpactCount++;
    await _safeRun(
      () => _backend.triggerImpact(kind: 'rail', volume: volume, pitch: pitch),
    );
  }

  /// Crowd cheer intensity scaled to `1`, `2`, `3`, or `4` point placements.
  Future<void> playScoreCheer(int points) async {
    if (_isMuted || points <= 0) return;
    final volume = (0.35 + points * 0.16).clamp(0.35, 1.0);
    await _safeRun(
      () => _backend.triggerCheer(points: points, volume: volume),
    );
  }

  Future<void> _safeRun(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('[PukHukAudioController] Suppressed audio error: $e');
    }
  }
}
