import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puk_huk/features/game/engine/puck_component.dart';
import 'package:puk_huk/features/game/engine/puk_huk_game.dart';
import 'package:puk_huk/models/shot_telemetry.dart';
import 'package:puk_huk/widgets/hud/gameplay_hud_overlay.dart';

void main() {
  group('TASK-PUK-PHYSICS-DETERMINISTIC-SYNC', () {
    test('PuckComponent captures release impulse vector and spin', () {
      final puck = PuckComponent(
        puckId: 'puck-launch-test',
        ownerId: 'player-1',
        color: Colors.cyan,
        radius: PukHukGame.puckRadius,
        friction: PukHukGame.puckFriction,
        restitution: PukHukGame.puckRestitution,
        linearDampingValue: PukHukGame.linearDamping,
        position: Vector2(PukHukGame.boardWidth / 2, PukHukGame.boardLength - 0.25),
      );

      final impulse = Vector2(0.012, -0.045);
      puck.recordLaunch(impulse: impulse, spinImpulse: 0.000048);

      // Mutating caller vector must not alter stored launchVector.
      impulse.setZero();

      // Vector2 stores 32-bit floats internally.
      expect(puck.launchVector.x, closeTo(0.012, 1e-6));
      expect(puck.launchVector.y, closeTo(-0.045, 1e-6));
      expect(puck.launchSpin, closeTo(0.000048, 1e-9));
      expect(puck.launchForce, greaterThan(0.046));
    });

    test('replayOpponentShot invokes snap callback safely when disposed', () {
      final game = PukHukGame();
      game.onDispose();

      var snapped = false;
      game.replayOpponentShot(
        puckId: 'replay-1',
        ownerId: 'player-2',
        color: Colors.orange,
        impulse: Vector2(0.0, -0.04),
        spinImpulse: 0.0,
        onReplayComplete: () => snapped = true,
      );

      expect(snapped, isTrue);
      expect(game.replayingPuck, isNull);
    });
  });

  group('TASK-PUK-HUD-OVERLAY-POLISH', () {
    testWidgets('GameplayHudOverlay ignores pointers on pills but keeps trailingAction tappable',
        (tester) async {
      var trailingTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameplayHudOverlay(
              myScore: 6,
              oppScore: 3,
              activeTurnPoints: 2,
              leadingZone: 2,
              pucksRemaining: 5,
              telemetry: const ShotTelemetry(),
              trailingAction: ElevatedButton(
                key: const ValueKey('trailing-action-btn'),
                onPressed: () => trailingTapped = true,
                child: const Text('MUTE'),
              ),
            ),
          ),
        ),
      );

      // Non-interactive telemetry pills sit under an IgnorePointer(ignoring: true).
      final ignorePointers = tester.widgetList<IgnorePointer>(
        find.descendant(
          of: find.byType(GameplayHudOverlay),
          matching: find.byType(IgnorePointer),
        ),
      );
      expect(ignorePointers.any((w) => w.ignoring), isTrue);

      // Trailing action remains interactive.
      await tester.tap(find.byKey(const ValueKey('trailing-action-btn')));
      expect(trailingTapped, isTrue);
    });
  });
}
