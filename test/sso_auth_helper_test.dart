import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:puk_huk/core/services/sso_auth_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _makeJwt({required String sub, required int expSeconds}) {
  final header = base64Url.encode(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})));
  final payload = base64Url.encode(utf8.encode(jsonEncode({'sub': sub, 'exp': expSeconds})));
  return '$header.$payload.sig';
}

void main() {
  group('SsoAuthHelper.hubLoginUriFor', () {
    test('routes staging hosts to hub-stag.sunshade.icu with sso_state', () {
      final uri = SsoAuthHelper.hubLoginUriFor(
        Uri.parse('https://pukhuk-stag.sunshade.icu/#/lobby'),
        ssoState: 'state_123',
      );
      expect(uri.host, equals('hub-stag.sunshade.icu'));
      expect(uri.path, equals('/login'));
      expect(
        uri.queryParameters['redirectTo'],
        equals('https://pukhuk-stag.sunshade.icu?sso_state=state_123'),
      );
    });

    test('routes vercel previews and localhost to hub-stag.sunshade.icu', () {
      final vercelUri = SsoAuthHelper.hubLoginUriFor(
        Uri.parse('https://pukhuk-abc-sunshade-systems.vercel.app/#/login'),
      );
      expect(vercelUri.host, equals('hub-stag.sunshade.icu'));
      expect(
        vercelUri.queryParameters['redirectTo'],
        equals('https://pukhuk-abc-sunshade-systems.vercel.app'),
      );

      final localUri = SsoAuthHelper.hubLoginUriFor(
        Uri.parse('http://localhost:8080/#/lobby'),
      );
      expect(localUri.host, equals('hub-stag.sunshade.icu'));
      expect(localUri.queryParameters['redirectTo'], equals('http://localhost:8080'));
    });

    test('routes production host to hub.sunshade.icu', () {
      final uri = SsoAuthHelper.hubLoginUriFor(
        Uri.parse('https://pukhuk.sunshade.icu/#/lobby'),
      );
      expect(uri.host, equals('hub.sunshade.icu'));
      expect(uri.path, equals('/login'));
      expect(uri.queryParameters['redirectTo'], equals('https://pukhuk.sunshade.icu'));
    });
  });

  group('SsoAuthHelper.extractTokensFromUri & stripAuthTokensFromUri', () {
    test('extracts tokens from query parameters and strips them cleanly', () {
      final jwt = _makeJwt(sub: 'user-1', expSeconds: 9999999999);
      final raw = Uri.parse(
        'https://pukhuk.sunshade.icu/?access_token=$jwt&refresh_token=ref_123&sso_state=abc#/lobby',
      );
      final tokens = SsoAuthHelper.extractTokensFromUri(raw);
      expect(tokens, isNotNull);
      expect(tokens!.accessToken, equals(jwt));
      expect(tokens.refreshToken, equals('ref_123'));
      expect(tokens.userId, equals('user-1'));

      final cleaned = SsoAuthHelper.stripAuthTokensFromUri(raw);
      expect(cleaned.hasQuery, isFalse);
      expect(cleaned.fragment, equals('/lobby'));
    });

    test('extracts tokens from hash fragment callbacks and clears fragment completely', () {
      final jwt = _makeJwt(sub: 'user-2', expSeconds: 9999999999);
      final raw = Uri.parse(
        'https://pukhuk.vercel.app/auth/callback#access_token=$jwt&refresh_token=ref_456&next=%2F%3Fsso_state%3Dxyz',
      );
      final tokens = SsoAuthHelper.extractTokensFromUri(raw);
      expect(tokens, isNotNull);
      expect(tokens!.accessToken, equals(jwt));
      expect(tokens.refreshToken, equals('ref_456'));
      expect(tokens.userId, equals('user-2'));
      expect(SsoAuthHelper.extractSsoStateFromUri(raw), equals('xyz'));

      final cleaned = SsoAuthHelper.stripAuthTokensFromUri(raw);
      expect(cleaned.hasFragment, isFalse);
      expect(cleaned.fragment, isEmpty);
      expect(cleaned.toString(), equals('https://pukhuk.vercel.app/auth/callback'));
    });

    test('ignores go_router hash path fragments without tokens', () {
      final tokens = SsoAuthHelper.extractTokensFromUri(
        Uri.parse('https://pukhuk.sunshade.icu/#/lobby'),
      );
      expect(tokens, isNull);
    });
  });

  group('SsoAuthHelper.isTrustedHubReferrer', () {
    test('accepts Hub origins and rejects untrusted origins', () {
      expect(SsoAuthHelper.isTrustedHubReferrer('https://hub.sunshade.icu/login'), isTrue);
      expect(SsoAuthHelper.isTrustedHubReferrer('https://hub-stag.sunshade.icu/'), isTrue);
      expect(SsoAuthHelper.isTrustedHubReferrer('https://evil.example.com/'), isFalse);
      expect(SsoAuthHelper.isTrustedHubReferrer(''), isFalse);
    });
  });

  group('SsoAuthHelper.parseCookieSession', () {
    test('parses base64 chunked sb-<ref>-auth-token cookies and filters other refs', () {
      final jwt = _makeJwt(sub: 'user-3', expSeconds: 9999999999);
      final jsonStr = jsonEncode({
        'access_token': jwt,
        'refresh_token': 'ref_chunk',
        'user': {'id': 'user-3'},
      });
      final encoded = 'base64-${base64Url.encode(utf8.encode(jsonStr))}';
      final mid = encoded.length ~/ 2;
      final c0 = Uri.encodeComponent(encoded.substring(0, mid));
      final c1 = Uri.encodeComponent(encoded.substring(mid));

      final otherPayload = Uri.encodeComponent(jsonEncode({
        'access_token': 'wrong',
        'refresh_token': 'wrong_ref',
      }));

      final cookieHeader =
          'sb-otherproj-auth-token=$otherPayload; sb-tpbpmhscsxchnezukpev-auth-token.0=$c0; sb-tpbpmhscsxchnezukpev-auth-token.1=$c1';

      final session = SsoAuthHelper.parseCookieSession(
        cookieHeader,
        projectRef: 'tpbpmhscsxchnezukpev',
      );
      expect(session, isNotNull);
      expect(session!.accessToken, equals(jwt));
      expect(session.refreshToken, equals('ref_chunk'));
      expect(session.userId, equals('user-3'));
    });
  });

  group('SEC-0001: Startup SSO callback guard', () {
    SupabaseClient createTestSupabaseClient(String jwt) {
      final mockHttp = MockClient((request) async {
        if (request.url.path.endsWith('/auth/v1/token') ||
            request.url.path.endsWith('/auth/v1/user')) {
          return http.Response(
            jsonEncode({
              'access_token': jwt,
              'token_type': 'bearer',
              'expires_in': 3600,
              'refresh_token': 'ref_valid',
              'user': {
                'id': 'user-1',
                'aud': 'authenticated',
                'role': 'authenticated',
                'email': 'player@sunshade.icu',
                'created_at': '2026-01-01T00:00:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 200);
      });

      return SupabaseClient(
        'https://example.supabase.co',
        'anon-key',
        httpClient: mockHttp,
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
    }

    test('prepareStartupAuth disables detectSessionInUri and strips unsolicited callbacks', () {
      final jwt = _makeJwt(sub: 'attacker', expSeconds: 9999999999);
      var urlCleared = false;
      var savedStateCleared = false;

      final decision = SsoAuthHelper.prepareStartupAuth(
        currentUri: Uri.parse(
          'https://pukhuk.sunshade.icu/#access_token=$jwt&refresh_token=evil_ref',
        ),
        expectedState: 'expected_state_123',
        referrer: 'https://evil.example.com/',
        clearUrl: () => urlCleared = true,
        clearSavedState: () => savedStateCleared = true,
      );

      expect(decision.hasAuthCallback, isTrue);
      expect(decision.isAuthorizedCallback, isFalse);
      expect(decision.rejectedUnsolicitedCallback, isTrue);
      expect(decision.allowDetectSessionInUri, isFalse);
      expect(urlCleared, isTrue);
      expect(savedStateCleared, isTrue);
      expect(decision.initialUri.fragment, isEmpty);
    });

    test('prepareStartupAuth rejects PKCE code callback without matching sso_state', () {
      var urlCleared = false;
      final decision = SsoAuthHelper.prepareStartupAuth(
        currentUri: Uri.parse('https://pukhuk.sunshade.icu/?code=pkce_evil&sso_state=wrong'),
        expectedState: 'expected_state_123',
        referrer: '',
        clearUrl: () => urlCleared = true,
        clearSavedState: () {},
      );

      expect(decision.rejectedUnsolicitedCallback, isTrue);
      expect(decision.allowDetectSessionInUri, isFalse);
      expect(urlCleared, isTrue);
      expect(decision.initialUri.queryParameters.containsKey('code'), isFalse);
    });

    test('prepareStartupAuth permits authorized SSO callback and normal app loads', () {
      final normalDecision = SsoAuthHelper.prepareStartupAuth(
        currentUri: Uri.parse('https://pukhuk.sunshade.icu/#/lobby'),
      );
      expect(normalDecision.hasAuthCallback, isFalse);
      expect(normalDecision.rejectedUnsolicitedCallback, isFalse);
      expect(normalDecision.allowDetectSessionInUri, isFalse);

      final pkceDecision = SsoAuthHelper.prepareStartupAuth(
        currentUri: Uri.parse('https://pukhuk.sunshade.icu/?code=pkce_ok&sso_state=good_state'),
        expectedState: 'good_state',
        referrer: '',
      );
      expect(pkceDecision.hasAuthCallback, isTrue);
      expect(pkceDecision.isAuthorizedCallback, isTrue);
      expect(pkceDecision.rejectedUnsolicitedCallback, isFalse);
      expect(pkceDecision.allowDetectSessionInUri, isTrue);
    });

    test('hydrateOnStartup never admits a session when unsolicited callback arrives with no existing session', () async {
      final attackerJwt = _makeJwt(sub: 'attacker', expSeconds: 9999999999);
      final client = createTestSupabaseClient(attackerJwt);
      addTearDown(client.dispose);

      expect(client.auth.currentSession, isNull);

      var urlCleared = false;
      final decision = SsoAuthHelper.prepareStartupAuth(
        currentUri: Uri.parse(
          'https://pukhuk.sunshade.icu/?access_token=$attackerJwt&refresh_token=evil_ref&sso_state=invalid',
        ),
        expectedState: 'valid_state',
        referrer: 'https://evil.example.com/',
        clearUrl: () => urlCleared = true,
        clearSavedState: () {},
      );
      expect(decision.allowDetectSessionInUri, isFalse);
      expect(decision.rejectedUnsolicitedCallback, isTrue);

      final hydrated = await SsoAuthHelper.hydrateOnStartup(
        client: client,
        supabaseUrl: 'https://example.supabase.co',
        startupDecision: decision,
        clearUrl: () => urlCleared = true,
      );

      expect(hydrated, isFalse);
      expect(urlCleared, isTrue);
      expect(client.auth.currentSession, isNull);
    });

    test('hydrateOnStartup preserves an existing persisted session when startupDecision rejects an unsolicited callback', () async {
      final validJwt = _makeJwt(sub: 'user-1', expSeconds: 9999999999);
      final client = createTestSupabaseClient(validJwt);
      addTearDown(client.dispose);

      // Restore the player's own persisted session (URL detection was disabled by prepareStartupAuth)
      await client.auth.setSession('ref_valid');
      expect(client.auth.currentSession?.user.id, equals('user-1'));

      var urlCleared = false;
      final decision = SsoAuthHelper.prepareStartupAuth(
        currentUri: Uri.parse('https://pukhuk.sunshade.icu/?code=evil_code'),
        expectedState: 'expected_state',
        referrer: 'https://evil.example.com/',
        clearUrl: () => urlCleared = true,
        clearSavedState: () {},
      );
      expect(decision.allowDetectSessionInUri, isFalse);
      expect(decision.rejectedUnsolicitedCallback, isTrue);

      final hydrated = await SsoAuthHelper.hydrateOnStartup(
        client: client,
        supabaseUrl: 'https://example.supabase.co',
        startupDecision: decision,
        clearUrl: () => urlCleared = true,
      );

      expect(hydrated, isTrue);
      expect(urlCleared, isTrue);
      expect(client.auth.currentSession, isNotNull);
      expect(client.auth.currentSession!.user.id, equals('user-1'));
    });

    test('hydrateOnStartup signs out session if URI detection was enabled and callback is rejected', () async {
      final attackerJwt = _makeJwt(sub: 'attacker', expSeconds: 9999999999);
      final client = createTestSupabaseClient(attackerJwt);
      addTearDown(client.dispose);

      await client.auth.setSession('preinstalled_refresh_token');
      expect(client.auth.currentSession, isNotNull);

      final hydrated = await SsoAuthHelper.hydrateOnStartup(
        client: client,
        supabaseUrl: 'https://example.supabase.co',
        currentUri: Uri.parse(
          'https://pukhuk.sunshade.icu/?access_token=$attackerJwt&refresh_token=evil_ref&sso_state=invalid',
        ),
        expectedState: 'valid_state',
        referrer: 'https://evil.example.com/',
        clearUrl: () {},
        detectSessionInUriEnabled: true,
      );

      expect(hydrated, isFalse);
      expect(client.auth.currentSession, isNull);
    });

    test('hydrateOnStartup applies tokens when sso_state matches expected state', () async {
      final validJwt = _makeJwt(sub: 'user-1', expSeconds: 9999999999);
      final client = createTestSupabaseClient(validJwt);
      addTearDown(client.dispose);

      final uri = Uri.parse(
        'https://pukhuk.sunshade.icu/?access_token=$validJwt&refresh_token=ref_valid&sso_state=good_state',
      );
      final decision = SsoAuthHelper.prepareStartupAuth(
        currentUri: uri,
        expectedState: 'good_state',
        referrer: '',
      );

      final hydrated = await SsoAuthHelper.hydrateOnStartup(
        client: client,
        supabaseUrl: 'https://example.supabase.co',
        currentUri: uri,
        startupDecision: decision,
        expectedState: 'good_state',
        clearUrl: () {},
      );

      expect(hydrated, isTrue);
      expect(client.auth.currentSession, isNotNull);
      expect(client.auth.currentSession!.user.id, equals('user-1'));
    });
  });
}
