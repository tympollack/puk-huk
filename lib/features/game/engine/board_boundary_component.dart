import 'dart:async';
import 'dart:ui' as ui;
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';

import '../../../game/components/shuffleboard_table_renderer.dart';
import '../../../services/asset_registry_service.dart';
import '../../../theme/pukhuk_board_skins.dart';
import 'puk_huk_game.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BoardBoundaryComponent — static physics walls for rails plus visual
// rendering of the Kenney wood-grain shuffleboard lane and defined scoring zones.
// ─────────────────────────────────────────────────────────────────────────────
class BoardBoundaryComponent extends BodyComponent {
  final double length;
  final double width;
  final AssetRegistryService _assetRegistry;
  PukHukBoardSkin _skin;

  BoardBoundaryComponent({
    required this.length,
    required this.width,
    AssetRegistryService? assetRegistry,
    PukHukBoardSkin? skin,
  })  : _assetRegistry = assetRegistry ?? AssetRegistryService.instance,
        _skin = skin ?? PukHukBoardSkins.classicMaple,
        super(renderBody: false);

  PukHukBoardSkin get skin => _skin;

  /// Switches the visual board theme without altering any physics properties.
  void setSkin(PukHukBoardSkin nextSkin) {
    _skin = nextSkin;
  }

  // Scoring zone boundaries for standard Table Shuffleboard (from far end)
  // Zone 3 (3pts) closest to far edge, Zone 1 (1pt) closest to centre.
  static const List<double> zoneStartFractions = [0.66, 0.77, 0.88];
  static const double hangerStartFraction = 0.98; // overhang bonus zone (4pts)

  ui.Image? _surfaceTexture;
  String? _resolvedLaneTextureUrl;
  bool _disposed = false;
  bool _isActive = false;
  bool _isListenerAttached = false;
  int _loadEpoch = 0;

  String? get resolvedLaneTextureUrl => _resolvedLaneTextureUrl;

  @visibleForTesting
  bool get isSwapListenerAttached => _isListenerAttached;

  @visibleForTesting
  ui.Image? get surfaceTexture => _surfaceTexture;

  Future<void> _hydrateAndLoadLaneTexture() async {
    final epoch = ++_loadEpoch;
    if (_disposed || !_isActive) return;
    await _assetRegistry.hydrateCatalog();
    if (_disposed || !_isActive || !isMounted || epoch != _loadEpoch) return;
    await _loadLaneTexture(expectedEpoch: epoch);
  }

  Future<void> _loadLaneTexture({int? expectedEpoch}) async {
    final epoch = expectedEpoch ?? ++_loadEpoch;
    if (_disposed || !_isActive) return;

    final laneUrl = _assetRegistry.resolvePukHukLaneUrl();
    _resolvedLaneTextureUrl = laneUrl;

    final cdnTexture = await _assetRegistry.loadCdnImage(laneUrl);
    if (_disposed || !_isActive || !isMounted || epoch != _loadEpoch) return;

    if (cdnTexture != null) {
      _surfaceTexture = cdnTexture;
      return;
    }
    if (_surfaceTexture == null) {
      try {
        final localTexture = await game.images.load('board_surface.jpg');
        if (_disposed || !_isActive || !isMounted || epoch != _loadEpoch) return;
        _surfaceTexture = localTexture;
      } catch (_) {
        // Graceful fallback to procedural Kenney wood grain lane
      }
    }
  }

  void _handleSwapRevision() {
    if (_disposed || !isMounted) return;
    unawaited(_loadLaneTexture());
  }

  void _attachSwapListener() {
    if (_disposed || _isListenerAttached) return;
    _assetRegistry.swapRevision.addListener(_handleSwapRevision);
    _isListenerAttached = true;
  }

  /// Unsubscribes asset listeners and invalidates any in-flight async loads.
  void disposeAssetResources() {
    _disposed = true;
    _isActive = false;
    _loadEpoch++;
    if (_isListenerAttached) {
      _assetRegistry.swapRevision.removeListener(_handleSwapRevision);
      _isListenerAttached = false;
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // Mount immediately with procedural fallback artwork; catalog hydration and
    // CDN image fetches run asynchronously after mount so they never block
    // component readiness or consume turn clock time.
  }

  @override
  void onMount() {
    super.onMount();
    final parentGame = findGame();
    if (_disposed || (parentGame is PukHukGame && parentGame.isDisposed)) {
      _disposed = true;
      return;
    }
    _isActive = true;
    _attachSwapListener();
    unawaited(_hydrateAndLoadLaneTexture());
  }

  @override
  void onRemove() {
    disposeAssetResources();
    super.onRemove();
  }

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      position: Vector2.zero(),
      type: BodyType.static,
      userData: this,
    );
    final body = world.createBody(bodyDef);

    // Gutters are 0.1m wide on each side and far end
    const double gutter = 0.1;

    // Left rail
    _addRail(body, Vector2(-gutter, -gutter), Vector2(-gutter, length));
    // Right rail
    _addRail(body, Vector2(width + gutter, -gutter), Vector2(width + gutter, length));
    // Launch-end wall (bottom edge - flush)
    _addRail(body, Vector2(-gutter, length), Vector2(width + gutter, length));

    return body;
  }

  void _addRail(Body body, Vector2 start, Vector2 end) {
    final shape = EdgeShape()..set(start, end);
    final fixtureDef = FixtureDef(shape, friction: 0.1, restitution: 0.6);
    body.createFixture(fixtureDef);
  }

  /// Determine scoring zone (1-3) for a given y position, or 0 if not scored.
  /// Returns -1 if the puck is a "hanger" (bonus zone).
  static int zoneForPosition(double y, double boardLength) {
    // Launch is at boardLength, so position from launch is (boardLength - y)
    final distance = boardLength - y;
    final fraction = distance / boardLength;
    if (fraction >= hangerStartFraction) return -1; // hanger bonus
    for (var i = zoneStartFractions.length - 1; i >= 0; i--) {
      if (fraction >= zoneStartFractions[i]) return i + 1;
    }
    return 0; // not in a scoring zone
  }

  @override
  void render(Canvas canvas) {
    ShuffleboardTableRenderer.render(
      canvas: canvas,
      width: width,
      length: length,
      skin: _skin,
      surfaceTexture: _surfaceTexture,
    );
  }
}
