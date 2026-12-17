# Development

## Toolchain

Pinned in `rokit.toml` (Rojo, StyLua, Selene, Lune). Install with `rokit install`.

## Layout

| Path | In Roblox | Contents |
| --- | --- | --- |
| `src/shared` | ReplicatedStorage.Shared | Config (`Config/`), pure rules used by server and client (Rng, Collection, Progression, CombatRules, RateLimiter), Net |
| `src/server` | ServerScriptService.Server | `Main.server.luau` boots `Services/` in order; `Data/` holds pure data modules (Template, SessionLock) |
| `src/client` | StarterPlayerScripts.Client | `Main.client.luau`, `Controllers/`, `UI/` |
| `src/character` | StarterCharacterScripts | Replaces default health regeneration |
| `tests/Unit` | (Lune only) | Specs for every pure module |

Pure modules load their dependencies with a small `import` helper that works both in Roblox
(instances) and in Lune (file paths), so the same code is tested and shipped.

## Checks

```powershell
powershell -ExecutionPolicy Bypass -File scripts/check.ps1
```

Runs `rojo sourcemap`, `rojo build` (to `build/AnimeRNGArena.rbxl`), `stylua --check`, `selene` and
the Lune tests. CI runs the same script on every pull request.

Format with `stylua src tests`. Add a new spec to `SPEC_NAMES` in `tests/run.luau`.

## Branches

- `main`: protected; changes only through a pull request the owner approves and merges.
- `develop`: integration branch. Feature branches open pull requests into `develop` and merge once CI
  passes.
- Agents never work on the same branch at the same time (see `AGENT_HANDOFF.md`).

## Studio testing

Open `build/AnimeRNGArena.rbxl` (or `rojo serve` + the Rojo plugin) and press Play. An unpublished
place uses in-memory data: nothing persists. To test saving, publish to a **private test
experience** with "Enable Studio Access to API Services" on. Checklist: `docs/STUDIO_TESTS.md`.
