import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/player_model.dart';
import '../../services/player_repository.dart';
import '../services/sso_auth_helper.dart';
import '../services/sso_cookie.dart';
import '../supabase_config.dart';

part 'auth_provider.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Raw Supabase auth state — drives the go_router redirect guard.
// Emits the auth UID (String) when signed in, null when signed out.
// ─────────────────────────────────────────────────────────────────────────────
@Riverpod(keepAlive: true)
Stream<String?> authState(Ref ref) async* {
  final auth = Supabase.instance.client.auth;
  yield auth.currentSession?.user.id;
  yield* auth.onAuthStateChange.map((event) => event.session?.user.id);
}

// ─────────────────────────────────────────────────────────────────────────────
// Current authenticated player — composite of hub profile + game profile.
// Null when not signed in or profile not yet created.
// ─────────────────────────────────────────────────────────────────────────────
@Riverpod(keepAlive: true)
Future<PlayerModel?> currentPlayer(Ref ref) async {
  final authValue = ref.watch(authStateProvider).value;
  if (authValue == null) {
    return null;
  }

  // Ensure the player profile exists (will auto-create if missing) before fetching
  await ref.read(playerRepositoryProvider).getPlayer(authValue);

  return ref.read(playerRepositoryProvider).watchPlayer(authValue);
}

@riverpod
Stream<PlayerModel?> playerById(Ref ref, String uid) {
  if (uid == 'bot_pukhuk' || uid == '00000000-0000-0000-0000-000000000000') {
    return Stream.value(PlayerModel(
      uid: uid,
      displayName: 'PUK_HUK_BOT',
      elo: 1500,
      totalGames: 0,
      wins: 0,
    ));
  }
  return ref.watch(playerRepositoryProvider).watchPlayer(uid).asStream();
}

// ─────────────────────────────────────────────────────────────────────────────
// AuthService — SunShade Hub SSO, guest play, and sign out via Supabase Auth
// ─────────────────────────────────────────────────────────────────────────────
@riverpod
AuthService authService(Ref ref) =>
    AuthService(Supabase.instance.client, ref.watch(playerRepositoryProvider));

@riverpod
Future<bool> guestAuthEnabled(Ref ref) =>
    ref.watch(authServiceProvider).isGuestPlayEnabled();

class AuthService {
  final SupabaseClient _supabase;
  final PlayerRepository _playerRepo;
  final http.Client? _httpClient;
  final String? _supabaseUrl;
  final String? _supabaseAnonKey;
  final bool? Function()? _envOverrideReader;
  bool? _cachedGuestPlayEnabled;

  AuthService(
    this._supabase,
    this._playerRepo, {
    http.Client? httpClient,
    String? supabaseUrl,
    String? supabaseAnonKey,
    bool? Function()? envOverrideReader,
  })  : _httpClient = httpClient,
        _supabaseUrl = supabaseUrl,
        _supabaseAnonKey = supabaseAnonKey,
        _envOverrideReader = envOverrideReader;

  /// Checks deployment capability via explicit env override or Supabase Auth
  /// `GET /auth/v1/settings` (`external.anonymous_users`).
  Future<bool> isGuestPlayEnabled({bool forceRefresh = false}) async {
    final override =
        (_envOverrideReader ?? () => SupabaseConfig.anonymousAuthOverride)();
    if (override != null) {
      _cachedGuestPlayEnabled = override;
      return override;
    }

    if (!forceRefresh && _cachedGuestPlayEnabled != null) {
      return _cachedGuestPlayEnabled!;
    }

    final baseUrl = (_supabaseUrl ?? SupabaseConfig.url)
        .trim()
        .replaceAll(RegExp(r'/+$'), '');
    final anonKey = (_supabaseAnonKey ?? SupabaseConfig.anonKey).trim();
    final settingsUri = Uri.tryParse('$baseUrl/auth/v1/settings');
    if (settingsUri == null ||
        !settingsUri.hasScheme ||
        settingsUri.host.isEmpty ||
        baseUrl == 'YOUR_SUPABASE_URL' ||
        anonKey.isEmpty ||
        anonKey == 'YOUR_SUPABASE_ANON_KEY') {
      _cachedGuestPlayEnabled = false;
      return false;
    }

    final client = _httpClient ?? http.Client();
    final shouldCloseClient = _httpClient == null;
    try {
      final response = await client
          .get(
            settingsUri,
            headers: {
              'apikey': anonKey,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) {
        _cachedGuestPlayEnabled = false;
        return false;
      }

      final decoded = jsonDecode(response.body);
      final settings = decoded is Map<String, dynamic> ? decoded : null;
      final external = settings?['external'];
      final enabled = settings?['disable_signup'] != true &&
          external is Map<String, dynamic> &&
          external['anonymous_users'] == true;
      _cachedGuestPlayEnabled = enabled;
      return enabled;
    } catch (e) {
      debugPrint('[AuthService] Failed to probe guest auth settings: $e');
      _cachedGuestPlayEnabled = false;
      return false;
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }

  /// Routes the user through SunShade Hub Central SSO (`hub[-stag].sunshade.icu/login`).
  Future<void> signInWithSunShadeHub() async {
    final ssoState = SsoAuthHelper.generateSsoState();
    if (kIsWeb) {
      saveSsoLoginState(ssoState);
    }
    final targetUri = SsoAuthHelper.hubLoginUriFor(
      Uri.base,
      ssoState: kIsWeb ? ssoState : null,
    );
    if (kIsWeb) {
      redirectToUrl(targetUri.toString());
      return;
    }
    if (!await launchUrl(targetUri, mode: LaunchMode.externalApplication)) {
      throw Exception('Unable to open SunShade Hub SSO');
    }
  }

  /// Signs in anonymously as a guest and ensures a `pukhuk.players` row exists.
  Future<void> signInAsGuest() async {
    final guestEnabled = await isGuestPlayEnabled();
    if (!guestEnabled) {
      throw const AuthException(
        'Guest play is disabled in this environment. Please sign in via SunShade Hub.',
      );
    }

    try {
      final response = await _supabase.auth.signInAnonymously();
      final user = response.user;
      if (user == null) return;
      await _playerRepo.getPlayer(user.id);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (e.code == 'anonymous_provider_disabled' ||
          (msg.contains('anonymous') && msg.contains('disabled'))) {
        _cachedGuestPlayEnabled = false;
        throw const AuthException(
          'Guest play is disabled in this environment. Please sign in via SunShade Hub.',
        );
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
    if (kIsWeb) {
      clearSsoAuthCookies(SsoAuthHelper.projectRefFromUrl(SupabaseConfig.url));
    }
  }
}
