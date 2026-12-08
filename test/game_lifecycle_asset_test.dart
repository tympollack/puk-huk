import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puk_huk/features/game/engine/puk_huk_game.dart';
import 'package:puk_huk/services/asset_registry_service.dart';

Future<ui.Image> _createTestImage() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, 2, 2), Paint()..color = Colors.white);
  final picture = recorder.endRecording();
  return picture.toImage(2, 2);
}

Future<void> _pumpFlameTicks(WidgetTester tester, {int ticks = 4}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group('BUG-0002 & BUG-0003: Non-blocking artwork load and match disposal cleanup', () {
    testWidgets('onLoad mounts board and puck immediately without blocking on stalled CDN fetch', (tester) async {
      final catalogCompleter = Completer<List<PukHukCatalogAsset>>();
      final imageCompleter = Completer<ui.Image?>();

      final registry = AssetRegistryService.create(
        catalogLoader: () => catalogCompleter.future,
        imageLoader: (_) => imageCompleter.future,
      );

      final game = PukHukGame(assetRegistry: registry);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameWidget(game: game),
          ),
        ),
      );
      await _pumpFlameTicks(tester);

      final board = game.boardBoundary;
      expect(board, isNotNull);
      expect(board!.isLoaded, isTrue);
      expect(board.isMounted, isTrue);
      expect(board.surfaceTexture, isNull);

      final puck = game.spawnPuck(
        ownerId: 'player-1',
        color: Colors.cyan,
        puckId: 'puck-1',
      );
      expect(puck, isNotNull);
      await _pumpFlameTicks(tester);

      expect(puck!.isLoaded, isTrue);
      expect(puck.isMounted, isTrue);
      expect(puck.puckSprite, isNull);

      // Complete catalog + CDN image fetches later and verify textures swap in
      final testImage = await tester.runAsync(_createTestImage);
      expect(testImage, isNotNull);
      addTearDown(testImage!.dispose);
      catalogCompleter.complete(AssetRegistryService.seedCatalog);
      imageCompleter.complete(testImage);
      await _pumpFlameTicks(tester);

      expect(board.surfaceTexture, isNotNull);
      expect(puck.puckSprite, isNotNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('closing game unregisters swapRevision listeners and blocks subsequent swap notifications', (tester) async {
      var imageLoadCalls = 0;
      final testImage = await tester.runAsync(_createTestImage);
      expect(testImage, isNotNull);
      addTearDown(testImage!.dispose);

      final registry = AssetRegistryService.create(
        imageLoader: (_) async {
          imageLoadCalls++;
          return testImage;
        },
      );

      final game = PukHukGame(assetRegistry: registry);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameWidget(game: game),
          ),
        ),
      );
      await _pumpFlameTicks(tester);

      final board = game.boardBoundary!;
      final puck = game.spawnPuck(
        ownerId: 'player-1',
        color: Colors.cyan,
        puckId: 'puck-1',
      )!;
      await _pumpFlameTicks(tester);

      expect(board.isSwapListenerAttached, isTrue);
      expect(puck.isSwapListenerAttached, isTrue);

      final callsBeforeClose = imageLoadCalls;
      expect(callsBeforeClose, greaterThanOrEqualTo(2));

      // Leave the match (dispose GameWidget -> PukHukGame.onDispose)
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(game.isDisposed, isTrue);
      expect(board.isMounted, isFalse);
      expect(puck.isMounted, isFalse);
      expect(board.isSwapListenerAttached, isFalse);
      expect(puck.isSwapListenerAttached, isFalse);

      // Subsequent asset hot-swap must not reach disposed components
      registry.registerOverride(
        'puk-lane-surface',
        const PukHukAssetOverride(url: 'https://cdn.example.com/new-lane.png'),
      );
      registry.registerOverride(
        'puk-puck-standard',
        const PukHukAssetOverride(url: 'https://cdn.example.com/new-puck.png'),
      );
      await _pumpFlameTicks(tester);

      expect(imageLoadCalls, equals(callsBeforeClose));
    });

    testWidgets('disposing game mid-flight ignores late CDN image completions and leaves no listeners', (tester) async {
      final imageCompleter = Completer<ui.Image?>();
      final registry = AssetRegistryService.create(
        imageLoader: (_) => imageCompleter.future,
      );

      final game = PukHukGame(assetRegistry: registry);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameWidget(game: game),
          ),
        ),
      );
      await _pumpFlameTicks(tester);

      final board = game.boardBoundary!;
      final puck = game.spawnPuck(
        ownerId: 'player-1',
        color: Colors.cyan,
        puckId: 'puck-1',
      )!;
      await _pumpFlameTicks(tester);

      // Dispose before the in-flight image fetch completes
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      final testImage = await tester.runAsync(_createTestImage);
      expect(testImage, isNotNull);
      addTearDown(testImage!.dispose);
      imageCompleter.complete(testImage);
      await _pumpFlameTicks(tester);

      expect(board.surfaceTexture, isNull);
      expect(puck.puckSprite, isNull);
      expect(board.isSwapListenerAttached, isFalse);
      expect(puck.isSwapListenerAttached, isFalse);
    });
  });
}
