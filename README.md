# Zoop Unlocked

A mod for **Lightyear Frontier** (1.0) that makes building much faster.

**Download:** [Nexus Mods](https://www.nexusmods.com/lightyearfrontier/mods/66) or [GitHub releases](https://github.com/quinn-stack/zoop-unlocked/releases).

What it does:

- **Zoop (drag-build):** hold the place button and drag to place a whole line of floors or walls at once. This is the game's **own** zoop feature, which the developers built but left switched off. The mod turns on that one feature and changes nothing else.
- **Rectangles:** drag **diagonally** to fill a whole area.
  - **Floors / foundations:** rows are added sideways, so you can lay a whole floor in one go.
  - **Walls:** drag along the ground for the length, then raise your crosshair to stack rows upwards, so you get a whole wall in one go.
- **Live preview:** every row shows its ghost while you hold, and blocked spots turn red as usual.
- **Follows the game's rules:** spots blocked by terrain, objects, existing foundations or placed blueprints are left out. In normal mode everything is placed as **blueprints** for you to fill with resources, just like placing pieces one at a time. In free build mode it builds straight away.

## Requirements

- Lightyear Frontier 1.0 (tested on build **1.0.2587**, Steam).
- **UE4SS v4.0.0**: https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0 (the `UE4SS_v4.0.0.zip` file).
  - **UE4SS v3.0.1 crashed the game when loading a world** in our testing. Use v4.0.0.

## Install

1. Install UE4SS v4.0.0: extract `UE4SS_v4.0.0.zip` into
   `Lightyear Frontier\FarMech\Binaries\Win64\`
   You should end up with `dwmapi.dll` and a `ue4ss` folder next to `FarMech-Win64-Shipping.exe`.
2. In `Win64\ue4ss\UE4SS-settings.ini`, set:
   ```ini
   bUseUObjectArrayCache = false
   ```
   This is what we tested with. The other settings we used are listed under "Tested setup" below.
3. Extract this mod's zip into the same `Win64` folder. Its `ue4ss` folder merges with UE4SS's, so you end up with
   `Win64\ue4ss\Mods\ZoopUnlocked\`. It contains an `enabled.txt` file, so it switches on by itself.
4. **Linux / Steam Deck (Proton) only:** set the game's Steam launch options to
   ```
   WINEDLLOVERRIDES="dwmapi=n,b" %command%
   ```
5. Start the game, load a world and go into build mode.

To check it loaded, look in `Win64\ue4ss\UE4SS.log` for `[ZoopUnlocked] build hooks attached`.

## How to use

| You want | Do this |
|---|---|
| A line | Hold place, drag in a straight line, let go |
| A floor area | Hold place, drag **diagonally**, let go |
| A wall | Hold place on the ground, drag along for the length, then raise the crosshair for the height, let go |
| Cancel | Your usual cancel button while holding |

- Up to **20 pieces** along a line (the game's own limit) and up to **20 extra rows**, **200 pieces** in total.

## Multiplayer

Only the **host** needs the mod. Players who join need nothing installed and still see the ghost previews. If the host doesn't have the mod, it does nothing for anyone.

## Uninstall

Delete the `Win64\ue4ss\Mods\ZoopUnlocked` folder. To remove UE4SS too, delete `dwmapi.dll` and the `ue4ss` folder, and remove the launch option on Linux.

## Known limits

- The game's zoop was shelved by the developers, so it may have rough edges of its own.
- Game updates may break the mod. If that happens, zoop simply switches back off. If the game ever crashes on loading a world, remove the mod and tell us.
- The longer side of a rectangle follows whichever way you drag furthest.
- Only tested on Linux (Proton). It should work the same on Windows, but that hasn't been tested yet.

## Tested setup

- Lightyear Frontier 1.0.2587 (Steam), UE4SS v4.0.0, Linux (CachyOS) through Proton, singleplayer and multiplayer (as host).
- UE4SS settings changed from the defaults:
  - `bUseUObjectArrayCache = false`;
  - `EnableHotReloadSystem = 1`;
  - `MajorVersion = 4`, `MinorVersion = 27`;
  - hooks switched off: `HookInitGameState`, `HookLoadMap`, `HookBeginPlay`, `HookEndPlay`, `HookAActorTick`.

  The mod itself only needs UE4SS's normal script hooks.

## How it works (for modders)

- **Feature flag:** a hook on `FeatureFlagManager:HasFeatureFlag` answers true for `Features.Zoop` only. The game keeps its enabled feature groups in a cache, so editing `FeatureFlagSettings.EnabledGroups` or `Game.ini` doesn't work.
- **Rectangles:** a hook on `BP_ConstructorComponent_C:Server_ZoopLine` adds the extra rows' positions to the `Slots` array.
- **Walls:** a hook on `SnappingFunctionLibrary:FindZoopLine` stops the line going through the wall's thin side.
- **Blocked positions:** `SnappingFunctionLibrary:FindZoopSlotOverlaps` (with the ghost's collision briefly on) and the hologram's `IsBlockedByCollisions`.

## Credits and licence

Made by **Wade Quinn**, written with **Claude** (Anthropic).
Licensed under **GPL-3.0-or-later**; see `LICENSE`.
Not affiliated with Frame Break or Amplifier Studios. Lightyear Frontier belongs to its owners.
