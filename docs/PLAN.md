# Technical plan

## Architecture

- **Server-authoritative.** Clients send intents (roll, equip, attack with an aim direction). The
  server validates them with pure rule modules and owns every number: currency, inventory, odds,
  cooldowns, positions used for hits, damage and rewards.
- **Data-driven content.** Rarities (`Config/Rarities`) and powers (`Config/Powers`) are tables. The
  roll engine and combat read only those tables, so new powers need no code.
- **Persistence.** One DataStore record per player wrapped in a session lock (`Data/SessionLock`),
  autosave, save on leave and on shutdown, retries with backoff, migrations that refuse newer data,
  and `Template.reconcile` to repair and extend old saves.
- **Monetisation.** `ProcessReceipt` grants, records the purchase id in the player's data and saves
  before acknowledging; repeated receipts are refused. Product ids are configured, and a product with
  id 0 is shown as unavailable.
- **ForgeGUI.** Used to generate image assets (power icons, rarity frames, backgrounds) from the
  owner's account. Generated files are kept in `assets/forgegui/`, uploaded to Roblox, and referenced
  by id in config. All UI is built natively in code, so the game works without any ForgeGUI asset
  (icons fall back to a glyph on the rarity colour). ForgeGUI is never a runtime dependency.

## Services (server)

PlayerDataService, RemoteService, RollService (RNG), InventoryService, CombatService, ArenaService
(world, safe zone, spawns), RoundService, EconomyService (passive income, daily, milestones,
rebirth), MonetizationService, LeaderboardService.

## Controllers (client)

State, Hud, Roll (reel and reveal), Inventory, Combat (input on keyboard, mouse, touch), Effects,
Shop, Daily, Profile, Onboarding.

## Risks

| Risk | Mitigation |
| --- | --- |
| DataStore outages or two servers writing one player | Session lock, retries, never save after a failed load |
| Exploited remotes (free currency, impossible hits) | Rate limits, server-side positions and cooldowns, aim validation |
| Odds disclosure | Odds come from one table; the UI shows that table, and tests check the engine against it |
| ForgeGUI 3D generation needs a paid plan | Not used; images only. Native UI fallback everywhere |
| Assets need a Roblox upload by the owner | Config ids default to empty; the game is complete without them |
| No real Studio play-test by agents | `docs/STUDIO_TESTS.md` checklist for the owner; release only after it passes |

## Task list

See `AGENT_HANDOFF.md`.
