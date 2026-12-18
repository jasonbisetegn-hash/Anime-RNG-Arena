# Studio test checklist

Agents cannot play-test in Studio. The owner runs these and reports results as `T1 pass, T2 fail: <Output text>`.

## Quick start (no saving)

1. `cd C:\Users\Jason\roblox-game\Anime-RNG-Arena`, `git switch <branch under test>`, `git pull`.
2. `powershell -ExecutionPolicy Bypass -File scripts/check.ps1` (builds `build/AnimeRNGArena.rbxl`).
3. Studio: **File → Open from File** → `build/AnimeRNGArena.rbxl`, then **Play**.
   An unpublished place uses in-memory data ("Studio test mode: progress is not saved" on the HUD).

Server command bar shortcuts (Test tab → switch to **Server**):

```lua
local s = game.ServerScriptService.Server.Services
local plr = game.Players:GetPlayers()[1]
local data = require(s.PlayerDataService).Get(plr)
data.Coins += 100000; data.Shards += 1000; data.RollTokens += 50
require(s.EconomyService).Publish(plr)
```

## Startup (run first)

Startup diagnostics are on while `Config/Game.luau` has `Debug.BootLog = true`. In **View → Output**
after pressing Play, the server prints, in this order:

1. `[Boot] starting Anime RNG Arena 0.1.1`, then `[Boot] require <Service> ok` for 11 services.
2. `[Boot] Init ArenaService...`, `[Arena] lighting done`, `[Arena] arena done (...)`,
   `[Arena] lobby, bridge and spawns done (...)`, three `[Arena] LobbySpawn at ... stands on LobbyFloor`,
   `[Arena] world ready in ... ms`, `[Boot] Init ArenaService ok`.
3. `[Boot] Init <Service> ok` for the other ten services (PlayerDataService may warn that DataStores
   are unavailable: expected in an unpublished place).
4. `[Boot] Start <Service> ok` for all 11, ending with `[Spawn] spawning enabled (...)`.
5. `[Anime RNG Arena] server ready`, then `[Spawn] loading character for <you>` and
   `[Spawn] <you> spawned at <x, y, z>` with y a few studs above 0 and z near -173.

| # | Check | Expected |
| --- | --- | --- |
| T0a | Press Play, watch Output | The lines above; no `[Boot] ... FAILED` and no red errors |
| T0b | Look around after spawning | You stand in the lobby at the back wall; stations, bridge and arena visible; Explorer shows `Workspace > World` with ~200 parts |
| T0c | Reset character (Esc → Reset) | Respawn in the lobby after ~4 s (respawns are handled by `SpawnService`) |
| T0d | Walk off the bridge into the void | Output shows `[Spawn] <you> fell below y -60`; you die and respawn in the lobby after ~4 s |

If a `[Boot] ... FAILED` warning appears, send its full text (it includes a stack trace).

Known harmless Output line: `rbxassetid://203785492 ... Asset type does not match requested type`. That asset is an audio clip ("Pop Close Sound") that this game never references; it comes from a Studio plugin or your avatar. To confirm, Play with plugins disabled (Plugins tab → Manage Plugins).

## Core loop (solo)

| # | Check | Expected |
| --- | --- | --- |
| T1 | Press Play | Spawn in the lobby; HUD shows 500 coins, level 1; objective "1/3" with a gold beam to the Roll Altar; no red errors in Output |
| T2 | Walk to the Roll Altar, press E | Roll window: odds list totals 100% (50, 25, 14, 7, 3, 0.9, 0.1) and pity lines |
| T3 | Roll once | Reel spins and stops on a card; coins −50; result appears in Recent; first power auto-equips on the bar |
| T4 | Roll x10 | Ten cards appear one by one; best highlighted; coins −500 |
| T5 | Turn on AUTO | Rolls repeat until coins run out, then stop with a message |
| T6 | Lucky Roll (give shards first) | Result is Rare or better; shards −40 |
| T7 | Open Powers | Collected count; owned powers first, locked ones as "?"; filter chips and sort work |
| T8 | Select a duplicate, Convert | Copies drop to 1; shards increase by copies × rarity value |
| T9 | Unequip and equip | Ability bar updates; a 4th equip is refused while 3 slots are full |
| T10 | Cross the bridge, press 1 at a training dummy | Effect plays, damage number, cooldown sweep on the slot; objective completes, +150 coins |
| T11 | Click (basic attack) on a dummy | Small slash and damage number |
| T12 | Press Q while moving | Quick dash; cooldown about 2 s |
| T13 | Try to attack in the lobby | Nothing happens; abilities show "No fighting in the safe zone" |
| T14 | Daily → Claim | Day 1 reward; the button then shows a countdown |
| T15 | Profile | Stats match; Rebirth button shows the level needed |
| T16 | Shop | Every item reads COMING SOON (no ids yet); buttons do nothing |
| T17 | Round timer | Counts down from 3:00, then "Next round in"; a "Round over" message |
| T18 | Leaderboard wall | Shows "This server (global board offline)" with your stats |
| T19 | Jump off the arena edge | Respawn in the lobby after about 4 s |

## Multiplayer (Test → Local Server, 2 players)

| # | Check | Expected |
| --- | --- | --- |
| M1 | Player 1 hits player 2 with powers in the arena | Damage, knockback, effects visible on both screens |
| M2 | Defeat player 2 | Killfeed on both; player 1 +30 coins, Kills +1; player 2 respawns in the lobby |
| M3 | Player 2 stands in the lobby | Cannot be damaged; health regenerates |
| M4 | Round ends with player 1 ahead | Both see the winner; player 1 Wins +1 |
| M5 | Player 1 dodges (Q) as player 2 attacks | "DODGED" shown, no damage |

## Mobile (Device emulator, phone)

| # | Check | Expected |
| --- | --- | --- |
| P1 | HUD | Currencies, menu, timer and ability bar visible without overlap |
| P2 | ATTACK, DODGE and tapping a power | All work |
| P3 | Roll and Powers windows | Fit the screen, buttons tappable |

## Saving (private test experience only, never production)

Publish to a private test experience with Studio API access on.

| # | Check | Expected |
| --- | --- | --- |
| S1 | Roll, equip, stop, Play again | Coins, powers, equipped slots and pity are kept |
| S2 | HUD | No "Studio test mode" line |
