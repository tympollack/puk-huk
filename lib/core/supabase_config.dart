// ─────────────────────────────────────────────────────────────────────────────
// Supabase project credentials for Puk Huk
//
// Find these in your Supabase dashboard:
//   https://supabase.com/dashboard/project/<your-project>/settings/api
//
// • SUPABASE_URL     → "Project URL"
// • SUPABASE_ANON_KEY → "anon public" key (safe to embed in mobile apps)
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class SupabaseConfig {
  static String get url =>
      (dotenv.isInitialized ? dotenv.env['SUPABASE_URL'] : null) ??
      'YOUR_SUPABASE_URL';

  static String get anonKey =>
      (dotenv.isInitialized ? dotenv.env['SUPABASE_ANON_KEY'] : null) ??
      'YOUR_SUPABASE_ANON_KEY';

  /// Parses an explicit boolean deployment override string (`true`/`1`/`yes`, `false`/`0`/`no`).
  static bool? parseAnonymousAuthValue(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
      return true;
    }
    if (normalized == 'false' || normalized == '0' || normalized == 'no') {
      return false;
    }
    return null;
  }

  /// Resolves the first non-empty guest/anonymous auth override from [env]
  /// (`ENABLE_GUEST_PLAY`, `ALLOW_GUEST_PLAY`, `SUPABASE_ANONYMOUS_AUTH`)
  /// or [dartDefineValue]. An unset or empty key never masks a configured alias.
  static bool? resolveAnonymousAuthOverride({
    Map<String, String>? env,
    String? dartDefineValue,
  }) {
    const envKeys = [
      'ENABLE_GUEST_PLAY',
      'ALLOW_GUEST_PLAY',
      'SUPABASE_ANONYMOUS_AUTH',
    ];
    if (env != null) {
      for (final key in envKeys) {
        final raw = env[key];
        if (raw != null && raw.trim().isNotEmpty) {
          final parsed = parseAnonymousAuthValue(raw);
          if (parsed != null) return parsed;
        }
      }
    }
    if (dartDefineValue != null && dartDefineValue.trim().isNotEmpty) {
      return parseAnonymousAuthValue(dartDefineValue);
    }
    return null;
  }

  /// Optional explicit deployment override for guest/anonymous play
  /// (`ENABLE_GUEST_PLAY`, `ALLOW_GUEST_PLAY`, or `SUPABASE_ANONYMOUS_AUTH`).
  static bool? get anonymousAuthOverride {
    const dartDefine = String.fromEnvironment('ENABLE_GUEST_PLAY');
    return resolveAnonymousAuthOverride(
      env: dotenv.isInitialized ? dotenv.env : null,
      dartDefineValue: dartDefine,
    );
  }
}
