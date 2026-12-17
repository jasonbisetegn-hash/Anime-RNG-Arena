# Assets

## How ForgeGUI is used

ForgeGUI (owner's account, free-plan credits) generates **images**: power icons now; rarity art,
the game icon and thumbnails later. Its 3D generation is locked on the free plan and is not used.
ForgeGUI does not create Roblox UI: every window is built natively in code (`src/client`), so the
game never depends on ForgeGUI at runtime.

Generated files live in `assets/forgegui/` (cropped, padded to square, 512×512 PNG with
transparency). Style identity on the ForgeGUI account: **ARA Power Icons** (v1).

## Power icons (25)

`assets/forgegui/icons/<PowerId>.png`, one per entry in `src/shared/Config/Powers.luau`.
Until an icon is uploaded, the game draws the power's glyph on its rarity colour, so nothing breaks.

### Uploading (owner)

Either:

1. **Studio:** View → Asset Manager → Bulk Import → select all 25 PNGs. Or
2. **Creator Dashboard:** Creations → Development Items → Decals → Upload, one by one. Or
3. **ForgeGUI direct publishing:** link your Roblox account in ForgeGUI (Forge MCP → connections);
   then Claude can publish the files and fill in the ids.

Then send Claude the list `PowerId = image id` (Asset Manager → right-click → Copy Asset ID), and the
ids go into `Icon = "rbxassetid://<id>"` in `Config/Powers.luau`.

### Ledger

| Power | File | ForgeGUI job | Roblox id |
| --- | --- | --- | --- |
| WindStrike | icons/WindStrike.png | 3d858486 | – |
| FlameBurst | icons/FlameBurst.png | 0952eb8d | – |
| StoneFist | icons/StoneFist.png | f06faea4 | – |
| QuickDash | icons/QuickDash.png | af0ece5b | – |
| SparkShot | icons/SparkShot.png | fbb91f65 | – |
| FrostBlade | icons/FrostBlade.png | 51958de2 | – |
| ShadowStep | icons/ShadowStep.png | 3d32312b | – |
| ThunderPalm | icons/ThunderPalm.png | 2a071b34 | – |
| FlameWheel | icons/FlameWheel.png | 27b4d8ee | – |
| WindCutter | icons/WindCutter.png | ef686885 | – |
| DragonSurge | icons/DragonSurge.png | 9c26e409 | – |
| PhantomSlash | icons/PhantomSlash.png | 54176e92 | – |
| StormBreaker | icons/StormBreaker.png | 78350343 | – |
| CrystalBarrage | icons/CrystalBarrage.png | 17a80fcc | – |
| TidalCrash | icons/TidalCrash.png | c577f639 | – |
| VoidExplosion | icons/VoidExplosion.png | ab2a2539 | – |
| CelestialSpear | icons/CelestialSpear.png | aee9fb45 | – |
| InfernoDomain | icons/InfernoDomain.png | 13f96025 | – |
| ThunderGod | icons/ThunderGod.png | 58b90b0e | – |
| EternalDragon | icons/EternalDragon.png | 25700c5e | – |
| AstralCollapse | icons/AstralCollapse.png | da796152 | – |
| SovereignFlame | icons/SovereignFlame.png | ee096327 | – |
| RealityBreaker | icons/RealityBreaker.png | 1521808e | – |
| DivineAscension | icons/DivineAscension.png | 9acfe081 | – |
| CosmicOverlord | icons/CosmicOverlord.png | 2565bf94 | – |

Review: original designs, no text, no franchise symbols, characters or look-alikes; one consistent
style. Checked by Claude on a dark contact sheet before committing.
