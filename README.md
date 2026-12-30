# Puk Huk

*Puk Huk* is a real-time multiplayer digital shuffleboard game built with Flutter, Flame/Forge2D physics, and Supabase (`pukhuk` schema).

## Gameplay Loop

- **Regulation 3.66 m Portrait Table:** Players slide weighted pucks up a 12-foot (`3.66 m × 0.56 m`) digital lane with top-down Box2D damping and rail bounce.
- **Position & Aim:** Drag horizontally to position the puck on the launch line, then pull back past the drag threshold to preview velocity, angle, and lateral spin before releasing.
- **8-Puck Cancellation Scoring:** Each round consists of 8 total throws (4 pucks per player). Only the player with the single furthest valid puck scores, counting each of their pucks ahead of the opponent's best puck (`1`, `2`, `3`, or `4`-point hanger bonus). First to `15` points wins.
- **Live Telemetry:** Real-time HUD tracks score, remaining pucks, launch speed, trajectory angle, and session min/max speed and distance records.

## Local Setup (Offline Mock Mode)

Run these commands from the repository root to boot and test with zero live secrets:

```bash
flutter pub get
cp .env.example .env
dart run build_runner build --delete-conflicting-outputs
dart run tool/seed_mock.dart
flutter run -d chrome
flutter test
```

`.env.example` defaults to `PUKHUK_MOCK_MODE=true`. When mock mode is active, deterministic fixtures from `lib/mock/mock_pukhuk_fixtures.dart` drive offline previews and tests without touching production Supabase services.

Set `PUKHUK_MOCK_MODE=false` and supply your staging `SUPABASE_URL` and `SUPABASE_ANON_KEY` to connect to a live SunShade Supabase environment.

## Ecosystem Packages

*Puk Huk* integrates with the SunShade monorepo packages under the `@digitalcanopy/` scope:

- `@digitalcanopy/achievements` — Shared milestone IDs and cosmetic reward unlock schemas.
- `@digitalcanopy/assets` — R2 CDN catalog (`catalog.assets`) for lane textures, puck sprites, and audio packs (with bundled offline fallbacks).
- `@digitalcanopy/health` — Standardized `/api/health` (`api/health.json`) release telemetry emitted during web builds.
- `@digitalcanopy/reels-engine` — Match highlight clip hooks for high-speed knockouts and hanger shots.
- `@digitalcanopy/dramacast` — Live tournament bracket and spectator broadcast event payloads.

## Architecture & Contributing

- Read [ARCHITECTURE.md](./ARCHITECTURE.md) for the Movie + Photograph sync model, PKCE deep-link flow, and founder-only boundaries.
- Read [CONTRIBUTING.md](./CONTRIBUTING.md) before opening a pull request.
