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

  /// Optional explicit deployment override for guest/anonymous play
  /// (`ENABLE_GUEST_PLAY`, `ALLOW_GUEST_PLAY`, or `SUPABASE_ANONYMOUS_AUTH`).
  static bool? get anonymousAuthOverride {
    const dartDefine = String.fromEnvironment('ENABLE_GUEST_PLAY');
    final raw = (dotenv.isInitialized
            ? (dotenv.env['ENABLE_GUEST_PLAY'] ??
                dotenv.env['ALLOW_GUEST_PLAY'] ??
                dotenv.env['SUPABASE_ANONYMOUS_AUTH'])
            : null) ??
        (dartDefine.isNotEmpty ? dartDefine : null);
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
      return true;
    }
    if (normalized == 'false' || normalized == '0' || normalized == 'no') {
      return false;
    }
    return null;
  }
}
