import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:puk_huk/core/auth/pukhuk_auth_handler.dart';
import 'package:puk_huk/core/providers/auth_provider.dart';
import 'package:puk_huk/core/supabase_config.dart';
import 'package:puk_huk/data/models/game_session_model.dart';
import 'package:puk_huk/features/game/providers/game_providers.dart';
import 'package:puk_huk/features/lobby/screens/lobby_screen.dart';
import 'package:puk_huk/mock/mock_providers.dart';
import 'package:puk_huk/mock/mock_pukhuk_fixtures.dart';
import 'package:puk_huk/models/pukhuk_achievement.dart';
import 'package:puk_huk/models/shot_telemetry.dart';
import 'package:puk_huk/services/hub_bounty_bridge.dart';
import 'package:puk_huk/services/leaderboard_service.dart';
import 'package:puk_huk/services/pukhuk_audio_controller.dart';
import 'package:puk_huk/services/realtime_sync_service.dart';
import 'package:puk_huk/theme/pukhuk_board_skins.dart';

class _RecordingAudioBackend implements PukHukAudioBackend {
  double lastPitch = 0;
  double lastVolume = 0;
  int impactCalls = 0;
  int cheerCalls = 0;

  @override
  Future<void> setGlideState({required double pitch, required double volume}) async {
    lastPitch = pitch;
    lastVolume = volume;
  }

  @override
  Future<void> triggerImpact({
    required String kind,
    required double volume,
    required double pitch,
  }) async {
    impactCalls++;
  }

  @override
  Future<void> triggerCheer({required int points, required double volume}) async {
    cheerCalls++;
  }
}

void main() {
  test('ShotTelemetry tracks high/low values and formats placeholders', () {
    const empty = ShotTelemetry();
    expect(ShotTelemetry.formatSpeed(empty.highestSpeed), '--');
    expect(ShotTelemetry.formatDistance(empty.lowestDistance), '--');

    final t1 = empty.recordThrow(speed: 2.4, distance: 3.1);
    final t2 = t1.recordThrow(speed: 1.1, distance: 2.2);
    final t3 = t2.recordThrow(speed: 3.7, distance: 3.6);

    expect(t3.highestSpeed, 3.7);
    expect(t3.lowestSpeed, 1.1);
    expect(t3.highestDistance, 3.6);
    expect(t3.lowestDistance, 2.2);
    expect(t3.pucksRemainingInRound, 5);
  });

  test('PukHukAudioController modulates pitch 0.75-1.35 and respects mute', () async {
    final backend = _RecordingAudioBackend();
    final ctrl = PukHukAudioController(backend: backend);

    await ctrl.updateGlideLoop(0.0);
    expect(ctrl.glidePitch, closeTo(0.75, 1e-6));
    expect(ctrl.glideVolume, 0.0);

    await ctrl.updateGlideLoop(1.0);
    expect(ctrl.glidePitch, closeTo(1.35, 1e-6));
    expect(ctrl.glideVolume, greaterThan(0.5));

    await ctrl.playPuckCollision(1.5);
    await ctrl.playRailClang(1.2);
    await ctrl.playScoreCheer(3);
    expect(backend.impactCalls, 2);
    expect(backend.cheerCalls, 1);

    ctrl.setMuted(true);
    await ctrl.playPuckCollision(2.0);
    expect(backend.impactCalls, 2);
    expect(ctrl.glideVolume, 0.0);
  });

  test('PukHukBoardSkins resolves presets and aliases', () {
    expect(PukHukBoardSkins.all.length, 3);
    expect(PukHukBoardSkins.byId('cyber_neon').id, 'cyber_neon');
    expect(PukHukBoardSkins.byId('alpine_ice').id, 'alpine_ice');
    expect(PukHukBoardSkins.byId('maple').id, 'classic_maple');
    expect(PukHukBoardSkins.byId('unknown').id, 'classic_maple');
  });

  test('PukHukAchievement defines @digitalcanopy/achievements core milestones', () {
    final ids = PukHukAchievement.coreMilestones.map((m) => m.id).toList();
    expect(ids, containsAll([
      'FIRST_HUK',
      'RAZOR_EDGE_HANGER',
      'SHUTOUT_SWEEP',
      'PRECISION_SLOW_ROLL',
      'ELO_CONTENDER_1400',
    ]));
    for (final m in PukHukAchievement.coreMilestones) {
      expect(m.packageSchemaId.startsWith('@digitalcanopy/achievements:'), isTrue);
    }
  });

  test('PukHukAuthHandler parses pukhuk://auth?code=... PKCE deep links', () async {
    String? exchanged;
    final handler = PukHukAuthHandler(
      exchangeCode: (code) async => exchanged = code,
      signInAnonymously: () async {},
    );

    expect(
      PukHukAuthHandler.extractPkceCode(Uri.parse('https://evil.com/auth?code=abc')),
      isNull,
    );
    expect(
      PukHukAuthHandler.extractPkceCode(Uri.parse('pukhuk://auth?code=')),
      isNull,
    );

    final ok = await handler.handleDeepLink(
      Uri.parse('pukhuk://auth?code=one_time_pkce_123'),
    );
    expect(ok, isTrue);
    expect(exchanged, 'one_time_pkce_123');
    expect(await handler.signInWithGuestVoucher(), isTrue);
  });

  test('HubBountyBridge emits idempotent payload and degrades gracefully', () async {
    Map<String, String>? capturedHeaders;
    final mockClient = MockClient((req) async {
      capturedHeaders = req.headers;
      return http.Response('{"ok":true}', 200);
    });

    final bridge = HubBountyBridge(
      httpClient: mockClient,
      endpointUrl: 'https://hub-stag.sunshade.icu/api/v1/bounties/attest',
    );
    final ok = await bridge.attestMatchCompleted(
      matchId: 'm-1',
      userId: 'u-1',
      userScore: 15,
      opponentScore: 9,
      isRanked: true,
    );
    expect(ok, isTrue);
    expect(capturedHeaders?['Idempotency-Key'], 'ph:match:m-1:u-1');

    final failing = HubBountyBridge(
      httpClient: MockClient((_) async => throw Exception('offline')),
      endpointUrl: 'https://hub-stag.sunshade.icu/api/v1/bounties/attest',
    );
    expect(
      await failing.attestMatchCompleted(
        matchId: 'm-2',
        userId: 'u-1',
        userScore: 10,
        opponentScore: 15,
        isRanked: false,
      ),
      isFalse,
    );
  });

  test('RealtimeSyncService.shouldReplayOpponentAction detects fresh opponent shots', () {
    final t1 = DateTime.utc(2026, 12, 29, 1, 0, 0);
    final t2 = DateTime.utc(2026, 12, 29, 1, 0, 5);
    final prev = GameSessionState(
      status: 'active',
      turnNumber: 1,
      currentTurnPlayerId: 'p2',
      scores: const {'p1': 0, 'p2': 0},
      lastAction: ActionModel(
        playerId: 'p1',
        vectorX: 0.1,
        vectorY: -2.0,
        rotation: 0.5,
        force: 0.04,
        timestamp: t1,
      ),
    );
    final nextOpp = prev.copyWith(
      turnNumber: 2,
      currentTurnPlayerId: 'p1',
      lastAction: ActionModel(
        playerId: 'p2',
        vectorX: -0.2,
        vectorY: -2.3,
        rotation: -0.8,
        force: 0.05,
        timestamp: t2,
      ),
    );

    expect(
      RealtimeSyncService.shouldReplayOpponentAction(
        previous: prev,
        next: nextOpp,
        localPlayerId: 'p1',
      ),
      isTrue,
    );
    expect(
      RealtimeSyncService.shouldReplayOpponentAction(
        previous: prev,
        next: nextOpp,
        localPlayerId: 'p2',
      ),
      isFalse,
    );
  });

  test('HubBountyBridge routes prod vs staging and blocks plaintext HTTP tokens', () async {
    expect(
      HubBountyBridge.defaultEndpointFor(Uri.parse('https://pukhuk.sunshade.icu/lobby')),
      'https://hub.sunshade.icu/api/v1/bounties/attest',
    );
    expect(
      HubBountyBridge.defaultEndpointFor(Uri.parse('https://pukhuk-stag.sunshade.icu/lobby')),
      'https://hub-stag.sunshade.icu/api/v1/bounties/attest',
    );
    expect(
      HubBountyBridge.defaultEndpointFor(Uri.parse('https://puk-huk-preview.vercel.app')),
      'https://hub-stag.sunshade.icu/api/v1/bounties/attest',
    );

    expect(HubBountyBridge.isSecureEndpoint(Uri.parse('https://hub.sunshade.icu/x')), isTrue);
    expect(HubBountyBridge.isSecureEndpoint(Uri.parse('http://localhost:3000/x')), isTrue);
    expect(HubBountyBridge.isSecureEndpoint(Uri.parse('http://127.0.0.1:3000/x')), isTrue);
    expect(HubBountyBridge.isSecureEndpoint(Uri.parse('http://hub.sunshade.icu/x')), isFalse);

    var called = false;
    final insecure = HubBountyBridge(
      httpClient: MockClient((_) async {
        called = true;
        return http.Response('ok', 200);
      }),
      endpointUrl: 'http://hub.sunshade.icu/api/v1/bounties/attest',
    );
    final result = await insecure.attestMatchCompleted(
      matchId: 'm-3',
      userId: 'u-1',
      userScore: 15,
      opponentScore: 10,
      isRanked: true,
      accessToken: 'secret-token',
    );
    expect(result, isFalse);
    expect(called, isFalse);
  });

  test('Offline mock mode skips Supabase and serves sandbox fixtures via providers', () async {
    expect(
      shouldBootInOfflineMockMode(
        isMockMode: true,
        supabaseUrl: 'YOUR_SUPABASE_URL',
        supabaseAnonKey: 'YOUR_SUPABASE_ANON_KEY',
      ),
      isTrue,
    );
    expect(
      shouldBootInOfflineMockMode(
        isMockMode: true,
        supabaseUrl: 'https://live.supabase.co',
        supabaseAnonKey: 'real-anon-key',
      ),
      isFalse,
    );
    expect(
      shouldBootInOfflineMockMode(
        isMockMode: false,
        supabaseUrl: 'YOUR_SUPABASE_URL',
        supabaseAnonKey: 'YOUR_SUPABASE_ANON_KEY',
      ),
      isFalse,
    );

    final container = ProviderContainer(overrides: buildOfflineMockOverrides());
    addTearDown(container.dispose);

    final authId = container.read(authStateProvider).value;
    final player = await container.read(currentPlayerProvider.future);
    final board = await container.read(globalLeaderboardProvider.future);
    final speedBoard = await container.read(globalSpeedLeaderboardProvider.future);
    final tournaments = container.read(activeTournamentsProvider).value;
    final session = container
        .read(gameSessionProvider(MockPukHukFixtures.activeSessionId))
        .value;

    expect(authId, MockPukHukFixtures.localPlayerId);
    expect(player?.uid, MockPukHukFixtures.localPlayerId);
    expect(board.length, 3);
    expect(speedBoard.first.highestPuckSpeed, greaterThanOrEqualTo(speedBoard.last.highestPuckSpeed));
    expect(tournaments, isEmpty);
    expect(session?.boardState.length, 6);
  });

  test('MockPukHukFixtures & SupabaseConfig.resolveMockMode behave deterministically', () {
    expect(SupabaseConfig.resolveMockMode(env: {'PUKHUK_MOCK_MODE': 'true'}), isTrue);
    expect(SupabaseConfig.resolveMockMode(env: {'PUKHUK_MOCK_MODE': 'false'}), isFalse);
    expect(SupabaseConfig.resolveMockMode(env: const {}), isFalse);
    expect(MockPukHukFixtures.activeMidRoundSession.boardState.length, 6);
    expect(MockPukHukFixtures.players.length, 3);
  });
}
