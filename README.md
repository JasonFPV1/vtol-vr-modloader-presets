# VTOL VR Mod Loader Presets

Save, load and share sets of **Load on Start** mods for the VTOL VR Mod Loader, from one small file.

Every pack is a single `.cmd` file: the code is at the top, its mod list is at the bottom. No install, no other files.

## Requirements
- Windows
- Steam running and logged in
- VTOL VR Mod Loader installed (any drive)
- Close the Mod Loader window and VTOL VR before running a pack

## Get started
1. Download `NewModloaderPreset.zip` from **Releases** and extract it anywhere (for example a `ModPresets` folder).
2. Tick the mods you want in the Mod Loader as usual, then close it.
3. Double-click `NewModloaderPreset.cmd`, press **O** (Overwrite) and type a name. This creates `<name>.cmd`, your pack. The pack will use the mods currently set to load on start in the VTOL VR Modloader.
   `NewModloaderPreset.cmd` itself always stays empty.

## Options
| Key | Option | What it does |
|---|---|---|
| U | Use | Enable only this pack's mods |
| S | Stack | Add this pack's mods to the ones enabled now |
| O | Overwrite | Save the mods enabled now as a pack (Enter = overwrite this pack) |
| P | Preset Update | Rebuild the other packs in the same folder with this file's (newer) code, keeping their mod lists |

After Use or Stack you can press **L** to open the Mod Loader and launch VTOL VR with mods.

When you Use a pack, it also:
- offers to subscribe to and download Workshop mods you don't have yet, with a progress bar each (only after you press Y),
- downloads their dependencies too (left unticked, the Mod Loader loads them automatically),
- offers to update installed mods that have a newer Workshop version,
- shows an error for local mods you don't have, or Workshop items that are removed, private, or friends-only from someone who is not your friend.

## Sharing packs safely
Send your pack's `.cmd` file to a friend. Because a `.cmd` file can run any code, **don't double-click a pack you received**:
put it in the same folder as your own `NewModloaderPreset.cmd`, run yours and press **P**.
The received pack is rebuilt with your trusted code and only its mod list is kept. Then it is safe to open.

## What it touches
- Only the Mod Loader's own Load on Start setting (stored by Steam, the same way the Mod Loader saves it).
- Workshop subscriptions, only for VTOL VR Mod Loader items and only after you press Y. It never unsubscribes or deletes anything.
- It talks to Steam through the Mod Loader's own `steam_api64.dll` on your PC (nothing is included or installed).

## Windows warnings
Windows may show "Windows protected your PC" for a downloaded `.cmd` file. Click **More info > Run anyway**,
or right-click the file > Properties > tick **Unblock** > OK.

## Not official
This is a community tool. It is not made by or affiliated with the VTOL VR or VTOL VR Mod Loader developers.
