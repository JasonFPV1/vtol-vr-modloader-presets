# VTOL VR Mod Loader Presets

Save, load and share sets of **Load on Start** mods for the VTOL VR Mod Loader, from one small file.

Every pack is a single `.cmd` file: the code is at the top, its mod list is at the bottom. No install, no other files.

[YouTube Tutorial](https://youtu.be/febhzMe_zTg)

[Short Mod Sync Tutorial](https://www.youtube.com/watch?v=j_QAqNRzO-o)

## Requirements
- Windows
- Steam running and logged in
- VTOL VR Mod Loader installed (any drive)
- Close the Mod Loader window and VTOL VR before running a pack

## Get started
1. Download `NewModloaderPreset.zip` from **Releases** and extract it anywhere (for example a `ModPresets` folder).
2. Tick the mods you want in the Mod Loader as usual, then close it.
3. Double-click `NewModloaderPreset.cmd`, press **O** (Overwrite) and type a name. This creates `<name>.cmd`, your pack.
   `NewModloaderPreset.cmd` itself always stays empty.

## Options
| Key | Option | What it does |
|---|---|---|
| U | Use | Enable only this pack's mods |
| S | Stack | Add this pack's mods to the ones enabled now |
| O | Overwrite | Save the mods enabled now as a pack (Enter = overwrite this pack) |
| P | Preset Update | Rebuild the other packs in the same folder with this file's (newer) code, keeping their mod lists |
| R | Rip | Enable exactly the mods of the last multiplayer lobby you clicked in VTOL VR (needs the mod **Mod Loader Queue Fix** 1.4.0+, which saves that list when you click a lobby). The list has the host's Host Enforced mods; if the host also runs Queue Fix 1.6.0+, it has all their other Workshop mods not tagged Client Side too, so mis-tagged aircraft and maps are included. It turns off your other mods (save them first with Overwrite) and asks before any download; the host is a stranger, so only download mods you trust |
| G | Generate | Save this pack's mod list as one line of text (`<name>.txt` + clipboard) to share |
| I | Import | Paste a shared mod list line: replaces this pack's list (from `NewModloaderPreset` it makes a new pack) |

After Use or Stack you can press **L** to open the Mod Loader and launch VTOL VR with mods.

When you Use a pack, it also:
- offers to subscribe to and download Workshop mods you don't have yet, with a progress bar each (only after you press Y),
- downloads their dependencies too (left unticked, the Mod Loader loads them automatically),
- offers to update installed mods that have a newer Workshop version,
- shows an error for local mods you don't have, or Workshop items that are removed, private, or friends-only from someone who is not your friend.

Every run checks GitHub for a newer version of this tool and shows one red line if there is one. Preset Update (P) installs it: it only takes NewModloaderPreset.zip from the latest release of this repository, checks the file (one plain-text .cmd, the same version number as the release) and replaces only the code part of your packs; every pack keeps its mod list.

## Sharing a mod list as text (safest)
1. Run your pack and press **G**. You get one line like `VTMP1: 3265689427 3311107928 ...`
   in `<name>.txt` and on your clipboard.
2. Post it anywhere: a mission workshop description, Discord, etc.
3. The other player runs their own `NewModloaderPreset.cmd`, presses **I**, pastes the line and names the pack.
   Then they run that pack with **U**.

Generate and Import only read and write pack files: they never touch Steam or the Mod Loader.
Import only accepts Workshop ids, so nothing in the pasted text can run.

## Sharing pack files
You can also send your pack's `.cmd` file to a friend. Because a `.cmd` file can run any code, **don't double-click a pack you received**:
put it in the same folder as your own `NewModloaderPreset.cmd`, run yours and press **P**.
The received pack is rebuilt with your trusted code and only its mod list is kept. Do not use files from sources you do not trust.

## What it touches
- Only the Mod Loader's own Load on Start setting (stored by Steam, the same way the Mod Loader saves it).
- Workshop subscriptions, only for VTOL VR Mod Loader items and only after you press Y. It never unsubscribes or deletes anything.
- It talks to Steam through the Mod Loader's own `steam_api64.dll` on your PC (nothing is included or installed).

## Windows warnings
Windows may show "Windows protected your PC" for a downloaded `.cmd` file. Click **More info > Run anyway**,
or right-click the file > Properties > tick **Unblock** > OK.

## Not official
This is a community tool. It is not made by or affiliated with the VTOL VR or VTOL VR Mod Loader developers.
