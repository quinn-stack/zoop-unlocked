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
2. Extract this mod's zip into the same `Win64` folder. Its `ue4ss` folder merges with UE4SS's, so you end up with
   `Win64\ue4ss\Mods\ZoopUnlocked\`.
3. **Linux / Steam Deck (Proton) only:** set the game's Steam launch options to
   ```
   WINEDLLOVERRIDES="dwmapi=n,b" %command%
   ```
4. Start the game, load a world and go into build mode.

UE4SS's default settings are fine; nothing needs changing. To check it loaded, look in `Win64\ue4ss\UE4SS.log` for `[ZoopUnlocked] build hooks attached`.

### Windows, step by step

Tested on Windows 11. No launch option is needed on Windows. In more detail:

1. **Find the game folder:** in Steam, right-click **Lightyear Frontier** → **Manage** → **Browse local files**. Open `FarMech\Binaries\Win64`. This is the folder that contains `FarMech-Win64-Shipping.exe`.
2. **Install UE4SS:** download `UE4SS_v4.0.0.zip` from the [official UE4SS releases page](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). Right-click it → **Extract All**. Windows puts the files in a new `UE4SS_v4.0.0` folder; open it and copy **what's inside** (`dwmapi.dll` and the `ue4ss` folder) into `Win64`. Afterwards `dwmapi.dll` and the `ue4ss` folder must sit directly next to `FarMech-Win64-Shipping.exe`, not inside an extra subfolder.
3. **Install the mod:** extract the Zoop Unlocked zip and copy its `ue4ss` folder into `Win64`. If Windows asks about files with the same names, choose **Replace the files in the destination**.
4. **Play:** start the game from Steam as normal.

If Windows asks for administrator permission while copying (Steam games are often under `Program Files`), click **Continue**.

If it doesn't work:

- **Check the mod's files are in place:** you should have `Win64\ue4ss\Mods\ZoopUnlocked\enabled.txt`. If it's missing, the mod's `ue4ss` folder was copied to the wrong place; redo step 3.
- **Check the log:** `Win64\ue4ss\UE4SS.log` should contain `[ZoopUnlocked] build hooks attached` once you load a world. If the `ue4ss` folder has no `UE4SS.log` at all, UE4SS itself isn't loading; redo step 2.
- **Check one setting:** open `Win64\ue4ss\UE4SS-settings.ini` in Notepad and make sure `bUseUObjectArrayCache = false`. That's the v4.0.0 default, but the game may crash on loading a world if it's `true`.
- **Antivirus:** some antivirus programs can flag or quarantine UE4SS's `dwmapi.dll`, because it loads code into the game. This is common for UE4SS. Only download it from the official GitHub page above. If it was removed, restore it and allow it in your antivirus.
- **Hidden file extensions:** Windows hides extensions by default, so `enabled.txt` shows as `enabled` and `UE4SS.log` as `UE4SS`. That's fine. Don't rename them.
- **Mod managers:** install manually as above. A mod manager may not put the files in the right place.

## How to use

| You want | Do this |
|---|---|
| A line | Hold place, drag in a straight line, let go |
| A floor area | Hold place, drag **diagonally**, let go |
| A wall area | Hold place on the ground, drag **diagonally** (along for the length, up with the crosshair for the height), let go |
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

## Tested setup

- Lightyear Frontier 1.0.2587 (Steam), UE4SS v4.0.0, Linux (CachyOS) through Proton, singleplayer and multiplayer (as host).
- Windows 11 (Steam), UE4SS v4.0.0 with default settings: install steps followed as written above.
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
