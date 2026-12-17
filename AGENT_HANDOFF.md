# Agent handoff

Read this before starting. Update it at the end of every task (in the same pull request).

## Current state

- **Phase:** 2 (RNG engine) done in pure modules; next is the playable MVP (services, arena, UI).
- **Integration branch:** `develop`. `main` holds only the initial commit and changes only through
  an owner-approved pull request.
- **Latest work:** branch `phase1/foundation` (foundation and RNG engine).
- **Tests:** `scripts/check.ps1`: 45 passed, 0 failed (Lune). Rojo build, StyLua and Selene clean.
- **Studio:** not yet play-tested.
- **Files being modified right now:** none (between tasks).

## Done

- Repository, Rojo project, toolchain, CI (same checks as local), docs (`docs/DEVELOPMENT.md`,
  `docs/PLAN.md`).
- Config: 7 rarities with exact published odds, 25 original powers, game rules (`src/shared/Config`).
- Pure rules with tests: `Rng` (weighted roll, pity floors, odds display), `Collection` (own, equip,
  convert duplicates, list), `Progression` (XP, levels, rewards, daily streak, milestones, rebirth),
  `CombatRules` (aim validation, hit shapes, safe zone, cooldowns, knockback), `Data/Template`
  (shape, repair, migrations, receipts), `Data/SessionLock`.

## Outstanding (in order)

1. Server: PlayerDataService, RemoteService, RollService, InventoryService, EconomyService.
2. Arena world (lobby safe zone, stations, arena, boundaries), CombatService, RoundService,
   respawning, kill tracking, LeaderboardService.
3. Client: HUD, roll window (reel and reveal), inventory, combat input (keyboard, mouse, touch),
   effects, daily reward, profile and rebirth, onboarding.
4. Monetisation: passes and products config, ProcessReceipt, shop UI.
5. ForgeGUI image assets (power icons, rarity frames); owner uploads; ids into config.
6. Studio checklist (`docs/STUDIO_TESTS.md`), owner play-test, release checklist.

## Known issues

- None yet.

## Next recommended task

Outstanding item 1.
