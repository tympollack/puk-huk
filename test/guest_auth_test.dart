import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:puk_huk/core/providers/auth_provider.dart';
import 'package:puk_huk/core/supabase_config.dart';
import 'package:puk_huk/data/models/player_model.dart';
import 'package:puk_huk/features/auth/screens/login_screen.dart';
import 'package:puk_huk/services/player_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakePlayerRepository extends PlayerRepository {
  _FakePlayerRepository(super.supabase);

  final List<String> fetchedUids = [];

  @override
  Future<PlayerModel?> getPlayer(String authUid) async {
    fetchedUids.add(authUid);
    return PlayerModel(
      uid: authUid,
      displayName: 'Guest',
      elo: 1000,
      totalGames: 0,
      wins: 0,
    );
  }
}

void main() {
  group('BUG-0001: Guest play deployment capability gate', () {
    SupabaseClient createSupabaseClient(MockClient mockHttp) {
      return SupabaseClient(
        'https://proj.supabase.co',
        'anon-key-123',
        httpClient: mockHttp,
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
    }

    test('isGuestPlayEnabled returns true when /auth/v1/settings has external.anonymous_users: true', () async {
      final mockHttp = MockClient((request) async {
        expect(request.url.path, equals('/auth/v1/settings'));
        expect(request.headers['apikey'], equals('anon-key-123'));
        return http.Response(
          jsonEncode({
            'external': {'anonymous_users': true},
          }),
          200,
        );
      });
      final client = createSupabaseClient(mockHttp);
      addTearDown(client.dispose);

      final service = AuthService(
        client,
        _FakePlayerRepository(client),
        httpClient: mockHttp,
        supabaseUrl: 'https://proj.supabase.co',
        supabaseAnonKey: 'anon-key-123',
        envOverrideReader: () => null,
      );

      expect(await service.isGuestPlayEnabled(), isTrue);
    });

    test('isGuestPlayEnabled returns false and signInAsGuest throws when external.anonymous_users: false', () async {
      var signInAttempted = false;
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/auth/v1/settings') {
          return http.Response(
            jsonEncode({
              'external': {'anonymous_users': false},
            }),
            200,
          );
        }
        signInAttempted = true;
        return http.Response('{}', 422);
      });
      final client = createSupabaseClient(mockHttp);
      addTearDown(client.dispose);

      final service = AuthService(
        client,
        _FakePlayerRepository(client),
        httpClient: mockHttp,
        supabaseUrl: 'https://proj.supabase.co',
        supabaseAnonKey: 'anon-key-123',
        envOverrideReader: () => null,
      );

      expect(await service.isGuestPlayEnabled(), isFalse);
      await expectLater(
        service.signInAsGuest(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('Guest play is disabled'),
          ),
        ),
      );
      expect(signInAttempted, isFalse);
    });

    test('signInAsGuest succeeds and hydrates player row when anonymous auth is enabled', () async {
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/auth/v1/settings') {
          return http.Response(
            jsonEncode({
              'external': {'anonymous_users': true},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/auth/v1/signup')) {
          return http.Response(
            jsonEncode({
              'access_token': 'guest.jwt.token',
              'token_type': 'bearer',
              'expires_in': 3600,
              'refresh_token': 'guest_ref',
              'user': {
                'id': 'guest-uid-1',
                'aud': 'authenticated',
                'role': 'authenticated',
                'is_anonymous': true,
                'created_at': '2026-01-01T00:00:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 200);
      });
      final client = createSupabaseClient(mockHttp);
      addTearDown(client.dispose);
      final repo = _FakePlayerRepository(client);

      final service = AuthService(
        client,
        repo,
        httpClient: mockHttp,
        supabaseUrl: 'https://proj.supabase.co',
        supabaseAnonKey: 'anon-key-123',
        envOverrideReader: () => null,
      );

      await service.signInAsGuest();
      expect(repo.fetchedUids, equals(['guest-uid-1']));
      expect(client.auth.currentUser?.id, equals('guest-uid-1'));
    });

    test('explicit env override takes precedence over settings probe', () async {
      var probedNetwork = false;
      final mockHttp = MockClient((request) async {
        probedNetwork = true;
        return http.Response('{}', 500);
      });
      final client = createSupabaseClient(mockHttp);
      addTearDown(client.dispose);

      final disabledService = AuthService(
        client,
        _FakePlayerRepository(client),
        httpClient: mockHttp,
        supabaseUrl: 'https://proj.supabase.co',
        supabaseAnonKey: 'anon-key-123',
        envOverrideReader: () => false,
      );
      expect(await disabledService.isGuestPlayEnabled(), isFalse);
      expect(probedNetwork, isFalse);

      final enabledService = AuthService(
        client,
        _FakePlayerRepository(client),
        httpClient: mockHttp,
        supabaseUrl: 'https://proj.supabase.co',
        supabaseAnonKey: 'anon-key-123',
        envOverrideReader: () => true,
      );
      expect(await enabledService.isGuestPlayEnabled(), isTrue);
      expect(probedNetwork, isFalse);
    });

    test('isGuestPlayEnabled returns false when disable_signup is true even if anonymous_users is true', () async {
      var signInAttempted = false;
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/auth/v1/settings') {
          return http.Response(
            jsonEncode({
              'disable_signup': true,
              'external': {'anonymous_users': true},
            }),
            200,
          );
        }
        signInAttempted = true;
        return http.Response('{}', 422);
      });
      final client = createSupabaseClient(mockHttp);
      addTearDown(client.dispose);

      final service = AuthService(
        client,
        _FakePlayerRepository(client),
        httpClient: mockHttp,
        supabaseUrl: 'https://proj.supabase.co',
        supabaseAnonKey: 'anon-key-123',
        envOverrideReader: () => null,
      );

      expect(await service.isGuestPlayEnabled(), isFalse);
      await expectLater(
        service.signInAsGuest(),
        throwsA(isA<AuthException>()),
      );
      expect(signInAttempted, isFalse);
    });

    test('SupabaseConfig.resolveAnonymousAuthOverride handles false, true, empty fallback, and unset', () {
      expect(
        SupabaseConfig.resolveAnonymousAuthOverride(
          env: {'ENABLE_GUEST_PLAY': 'false'},
        ),
        isFalse,
      );
      expect(
        SupabaseConfig.resolveAnonymousAuthOverride(
          env: {'ENABLE_GUEST_PLAY': 'true'},
        ),
        isTrue,
      );
      // Empty/whitespace primary key must not mask a configured fallback alias
      expect(
        SupabaseConfig.resolveAnonymousAuthOverride(
          env: {
            'ENABLE_GUEST_PLAY': '   ',
            'ALLOW_GUEST_PLAY': 'false',
          },
        ),
        isFalse,
      );
      expect(
        SupabaseConfig.resolveAnonymousAuthOverride(
          env: {
            'ENABLE_GUEST_PLAY': '',
            'ALLOW_GUEST_PLAY': '',
            'SUPABASE_ANONYMOUS_AUTH': 'true',
          },
        ),
        isTrue,
      );
      expect(
        SupabaseConfig.resolveAnonymousAuthOverride(
          env: {'ENABLE_GUEST_PLAY': ''},
          dartDefineValue: 'false',
        ),
        isFalse,
      );
      expect(
        SupabaseConfig.resolveAnonymousAuthOverride(
          env: {},
          dartDefineValue: '',
        ),
        isNull,
      );
    });

    testWidgets('LoginScreen shows Play as Guest when anonymous auth is enabled', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            guestAuthEnabledProvider.overrideWith((ref) async => true),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SIGN IN VIA SUNSHADE HUB'), findsOneWidget);
      expect(find.text('PLAY AS GUEST'), findsOneWidget);
    });

    testWidgets('LoginScreen hides Play as Guest when anonymous auth is disabled', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            guestAuthEnabledProvider.overrideWith((ref) async => false),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SIGN IN VIA SUNSHADE HUB'), findsOneWidget);
      expect(find.text('PLAY AS GUEST'), findsNothing);
    });
  });
}
