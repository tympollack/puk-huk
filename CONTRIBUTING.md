# Contributing to Puk Huk

Thank you for contributing to *Puk Huk*. These guidelines keep collaboration fast, fair, and safe for both core maintainers and public bounty contributors.

## 20-Hour Sovereign Baseline

SunShade operates on an asynchronous, self-scheduled **20-hour weekly sovereign baseline**. We do not reward crunch or late-night ping loops. Ship crisp, well-tested pull requests at a sustainable pace.

## Bounty Claim Lifecycle

Work items live on `track.sunshade.icu` under project `puk-huk`.

1. **Pick a task:** Choose an unclaimed `bounty-candidate` issue matching your skills.
2. **Respect claim leases:**
   - Micro-chores (docs, copy, minor styling): **4-hour lease**.
   - Standard tasks (widgets, VFX, audio, tests): **24-hour lease**.
   - Post a progress note or release the lease early if blocked so others can continue.
3. **Branch off `staging`:** Create `feat/<TASK-REF-ID>` (or `fix/<TASK-REF-ID>`). Never commit directly to `master` or `staging`.
4. **Target `staging`:** Open pull requests against `staging` and link the exact `external_ref_id` (for example, `TASK-PH-BOARD-PUCK-SKINS`) in both the commit message and PR description.

## Commit Format & DCO Sign-Off

Every commit must include a Developer Certificate of Origin (DCO) sign-off using `git commit -s`:

```bash
git commit -s -m "feat(puk-huk): [TASK-PH-EXAMPLE] add brief summary"
```

Adding `-s` appends `Signed-off-by: Your Name <you@example.com>`, certifying that you authored or have the right to contribute the patch.

## Code & Data Hygiene

- **Package naming:** Always use the `@digitalcanopy/` scope when referencing SunShade ecosystem packages.
- **Zero fake data:** Never hardcode mock players, fake ELO standings, or dummy tournaments outside `PUKHUK_MOCK_MODE=true`. Empty queries must render honest empty states.
- **Zero secrets:** Never commit `.env`, API keys, or service tokens. Copy `.env.example` locally.
- **Competitive fairness:** Visual skins and VFX must never modify Forge2D physics constants.
- **Boundary respect:** Do not touch founder-only paths listed in [ARCHITECTURE.md](./ARCHITECTURE.md#founder-only-off-limits-directories).

## Pre-PR Checks

Run both checks locally before requesting review:

```bash
flutter analyze
flutter test
```

If you modify models or Riverpod providers (`*.dart` annotated with `@freezed` or `@riverpod`), regenerate generated files first:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Confirm offline fixtures validate cleanly when editing sandbox data:

```bash
dart run tool/seed_mock.dart
```
