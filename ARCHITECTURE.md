# Puk Huk Architecture

This document explains how *Puk Huk* synchronizes multiplayer matches, handles SunShade Hub authentication, and separates contributor-safe modules from founder-only boundaries.

## High-Level Stack

- **Client:** Flutter (Web, Android, Windows) with Riverpod state management and `go_router` navigation.
- **Physics:** Flame + `flame_forge2d` (Box2D) simulating a `3.66 m × 0.56 m` table with `linearDamping`, rail restitution, angular spin, and gutter drop detection.
- **Backend:** Shared SunShade Supabase PostgreSQL instance using the isolated `pukhuk` schema (`sunshade-db-platform/supabase/migrations/`).
- **Ecosystem Packages:** `@digitalcanopy/achievements`, `@digitalcanopy/assets`, `@digitalcanopy/health`, `@digitalcanopy/reels-engine`, and `@digitalcanopy/dramacast`.

## Movie + Photograph Turn Sync Model

*Puk Huk* avoids continuous 20 Hz coordinate streaming by combining deterministic vector replay (**Movie**) with exact final state snapping (**Photograph**):

```mermaid
sequenceDiagram
    participant P1 as Active Player Client
    participant DB as Postgres (pukhuk.game_sessions)
    participant RT as Supabase Realtime
    participant P2 as Opponent Client

    P1->>P1: Simulate shot in Flame/Forge2D
    P1->>P1: Wait for puck settlement
    P1->>DB: RPC submit_turn(match_id, player_id, expected_turn, new_state)
    Note over DB: SELECT ... FOR UPDATE locks row<br/>Verifies turn owner & expected_turn
    DB->>RT: Publish UPDATE on pukhuk.game_sessions
    RT-->>P2: Deliver new GameSessionState JSONB
    P2->>P2: Movie: replay last_action (vector_x, vector_y, rotation, force)
    P2->>P2: Photograph: snap all pucks to exact board_state (x, y) coordinates
```

- `last_action` carries `{ player_id, vector_x, vector_y, rotation, force, timestamp }` so opponents watch a smooth slide animation.
- `board_state` carries the authoritative settled `(x, y, status)` array for every puck, eliminating floating-point drift across devices.
- Turn progression is guarded server-side with `FOR UPDATE` row locking and `p_expected_turn_number` checks.
- Match completion calls `resolve_match` (ranked) or `resolve_unranked_match` (bot) and emits a non-blocking `PUKHUK_MATCH_COMPLETED` attestation to SunShade Hub's `/api/v1/bounties/attest` endpoint using idempotency key `ph:match:{matchId}:{userId}`.

## Database Schema (`pukhuk`)

All migrations live exclusively in `sunshade-db-platform/supabase/migrations/`.

| Table | Purpose |
| :--- | :--- |
| `pukhuk.players` | Player ratings (`elo`, `unranked_elo`), record, speed/distance bests, equipped skins, achievements. |
| `pukhuk.matchmaking_queue` | Active ELO queue rows published via `supabase_realtime`. |
| `pukhuk.game_sessions` | Authoritative JSONB turn state (`last_action`, `board_state`, `scores`) published via `supabase_realtime`. |
| `pukhuk.matches` | Immutable completed match archive with score and ELO deltas. |
| `pukhuk.tournaments` | Active 4-player and 8-player knockout bracket definitions. |
| `pukhuk.private_rooms` | 6-character table invite codes linking friends to a `game_sessions` row. |

## Authentication & PKCE Deep Linking

- **Web SSO:** `SsoAuthHelper` routes logins through SunShade Hub (`hub-stag.sunshade.icu` for staging/previews/localhost, `hub.sunshade.icu` for production) with an anti-CSRF `sso_state` nonce validated before `Supabase.initialize` runs.
- **Native Deep Links:** `PukHukAuthHandler` accepts `pukhuk://auth?code=<one_time_code>` redirects and calls Supabase PKCE code exchange to hydrate a persistent session.
- **Guest Vouchers:** Anonymous play (`signInAnonymously`) is gated behind deployment capability checks (`ENABLE_GUEST_PLAY`, `ALLOW_GUEST_PLAY`, `SUPABASE_ANONYMOUS_AUTH`, or `/auth/v1/settings`).

## Skin & Physics Fairness Boundary

Table and puck themes (`classic_maple`, `cyber_neon`, `alpine_ice`) live under `lib/theme/pukhuk_board_skins.dart` and `lib/game/components/shuffleboard_table_renderer.dart`. Skins alter canvas visuals only and never modify friction, restitution, damping, or collision shapes.

## Founder-Only Off-Limits Directories

External bounty contributors must not modify the following paths without explicit founder sign-off:

- `supabase/migrations/*` (and all migrations in `sunshade-db-platform/supabase/migrations/`)
- `lib/core/auth/*` (and `lib/core/services/sso_*`)
- `lib/repositories/supabase_*` (and `lib/services/player_repository.dart`, `lib/services/matchmaking_service.dart`, `lib/services/realtime_sync_service.dart`)
- `.github/workflows/*`
