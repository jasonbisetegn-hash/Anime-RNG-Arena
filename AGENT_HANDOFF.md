# Agent handoff

Read this before starting. Update it at the end of every task (in the same pull request).

## Current state

- **Phase:** MVP 0.1.0 merged to `main` (PR #4, merged by the owner before Studio testing).
  First Studio test found: player spawns in the sky and falls, map missing.
- **Branching:** `main` is the baseline. Bugfixes branch from `main` (`fix/...`) and merge only after
  the owner confirms in Studio. `develop` equals `main` at d24f96a's content.
- **Latest work:** branch `fix/world-before-spawn` (0.1.1): controlled spawning, map built first,
  isolated service startup, temporary boot logging, boot smoke test (`tests/Boot.luau`).
- **Tests:** `scripts/check.ps1`: 45 unit tests passed, boot smoke test passed; Rojo, StyLua, Selene clean.
- **Studio:** fix not yet verified in Studio. Owner runs `docs/STUDIO_TESTS.md` T0a-T0d, then T1+.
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
- Game scripts cannot write `Workspace.FallenPartsDestroyHeight` (PluginOrOpenCloud capability). This
  stopped the map from being built in 0.1.0. `SpawnService` enforces `World.KillY` instead;
  `tests/Boot.luau` fails if any source writes a property in its `RESTRICTED` list.
- Startup logging (`Debug.BootLog`) is temporary: turn it off after the Studio startup test passes.
- Character spawning is manual (`CharacterAutoLoads = false`): new respawn rules go in `SpawnService`.
- Combat animations are procedural arm poses; real animation assets can replace them later.
- No sound effects yet.

## Next recommended task

Wait for the owner's Studio results and icon ids; meanwhile: sound, more powers, polish.
