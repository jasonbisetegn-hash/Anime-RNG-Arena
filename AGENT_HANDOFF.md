# Agent handoff

Read this before starting. Update it at the end of every task (in the same pull request).

## Current state

- **Phase:** playable MVP code complete (phases 3-8 in code); next: ForgeGUI icons, owner Studio test.
- **Integration branch:** `develop`. `main` holds only the initial commit and changes only through
  an owner-approved pull request.
- **Latest work:** branch `assets/power-icons` (25 ForgeGUI power icons, `docs/ASSETS.md`).
- **Tests:** `scripts/check.ps1`: 45 passed, 0 failed (Lune). Rojo build, StyLua and Selene clean.
- **Studio:** not yet play-tested. Checklist: `docs/STUDIO_TESTS.md`.
- **Files being modified right now:** none (between tasks).

## Done

- Repository, Rojo project, toolchain, CI (same checks as local), docs (`docs/DEVELOPMENT.md`,
  `docs/PLAN.md`).
- Config: 7 rarities with exact published odds, 25 original powers, game rules (`src/shared/Config`).
- Pure rules with tests: `Rng` (weighted roll, pity floors, odds display), `Collection` (own, equip,
  convert duplicates, list), `Progression` (XP, levels, rewards, daily streak, milestones, rebirth),
  `CombatRules` (aim validation, hit shapes, safe zone, cooldowns, knockback), `Data/Template`
  (shape, repair, migrations, receipts), `Data/SessionLock`.

- Server services: PlayerData (session lock, autosave, shutdown), Remote (rate limits), Roll,
  Inventory, Economy (snapshot, rewards, passive income, daily, milestones, rebirth, tutorial,
  leaderstats), Monetization (passes, ProcessReceipt with duplicate protection), Arena (world built in
  code: lobby safe zone, stations, bridge, arena, dummies, nameplates), Combat, Round, Leaderboard.
- Client: HUD, roll window (reel, reveal, odds, pity, history, auto, fast), Powers (filter, sort,
  inspect, equip, convert), Shop, Daily, Profile/Rebirth, combat input (keyboard, mouse, touch,
  gamepad), effects (11 styles), onboarding.

## Outstanding (in order)

1. Owner uploads the 25 power icons (`docs/ASSETS.md`); ids into `Config/Powers` (`Icon`).
2. Owner Studio test (`docs/STUDIO_TESTS.md`); fix what it finds.
3. Owner creates passes and products; ids into `Config/Monetization`.
4. Release checklist: description, icon, thumbnails, private then public test.

## Known issues

- Not play-tested in Studio yet (agents cannot run Studio).
- Combat animations are procedural arm poses; real animation assets can replace them later.
- No sound effects yet.

## Next recommended task

Wait for the owner's Studio results and icon ids; meanwhile: sound, more powers, polish.
