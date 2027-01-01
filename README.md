# Unreal Gold - Release #1 of the EpicFail Collection

Unreal and Return to Na Pali (Unreal Gold) on OldUnreal's 227k engine, for Windows (x64), Linux (x86, x86-64, ARM64), macOS and Android. The desktop packages and the Android app share one version number. By the real gamers.

You need your own copy of Unreal and Return to Na Pali. Nothing of the original is in this repository or in any download, and nothing of OldUnreal's either: they don't allow redistributing their patch, so the first start downloads it straight from OldUnreal's GitHub page, checks it against a pinned SHA-256 and sets it up. That needs an internet connection, once.

<a href="https://recomplauncher.com"><picture><source media="(prefers-color-scheme: dark)" srcset="https://recomplauncher.com/assets/press/launcher/badge-light.svg"><img alt="Get it on RecompLauncher" src="https://recomplauncher.com/assets/press/launcher/badge-dark.svg" height="48"></picture></a>

## Downloads

On the Releases page; `RELEASE_NOTES.md` has the notes of the latest release.

* **Windows:** `UnrealGold-<version>-windows-x64.zip` (64-bit Windows, also Windows on ARM)
* **Linux:** `UnrealGold-<version>-linux-x64.zip`, `-linux-arm64.zip` or `-linux-x86.zip`, or the same as `.AppImage`
* **macOS:** `UnrealGold-<version>-macos.dmg` (Apple silicon and Intel)
* **Android:** `UnrealGold-<version>-android-arm64-x86_64.apk` (64-bit ARM, and Intel or AMD Chromebooks)
* **Materials generator for Windows:** `UGoldMaterials-Tools-<version>-windows.zip` (also inside the Windows zips)

## What it adds

* 227k on Android and Linux ARM64, with renderers for each: NabGpuDrv and AXOpenGLDrv (GPU, per-pixel mesh lighting) and a ported software renderer, which 227 for Linux lacks. On the desktop, **XOpenGL EX** adds per-pixel lighting and 469-style relief to 227's XOpenGL.
* **Mod > Gamepad:** stick sensitivity, dead zones, response curve, turn boost, console-style aim assist, and a HUD page you can use without a keyboard. The D-pad works on Linux and macOS too.
* **Mod > Menu Style:** the original's full-screen menus or UT-style ones, at any size, with an Enhancements page for the gamepad and materials.
* **Mod > Materials:** relief and reflections on level textures and on the skins of creatures, weapons and pickups, made from the original's textures on your computer (`MATERIALS.md`).
* Touch controls and a folder picker on Android.

## Installing

### Windows

Extract either zip anywhere and run `Unreal Gold.exe`. The first start asks for your Unreal Gold folder (the one with `Maps`, `Music`, `Sounds` and `Textures`), downloads OldUnreal's 227k_15 patch (about 118 MB) and installs it into that folder the way OldUnreal's own installer does: its newer `Maps`, `Textures`, `Sounds` and `Music` replace the retail ones, so work on a copy if you want to keep the original as it is. The folder has to be writable (not under `Program Files`).

### Linux

Needs a few things from your distribution (Debian and Ubuntu names):

```
sudo apt install curl bzip2
```

Extract the zip and run `UnrealGold.sh` (or double-click `Unreal Gold.desktop`; on GNOME right-click it > Allow Launching first), or make the AppImage executable and run that. The first start asks for your Unreal Gold folder (only read, and remembered), downloads OldUnreal's 227k_15 patch (about 125 MB) and sets it up. `--game-dir=DIR`, `--choose-game-dir` and `--where` work as on the other ports.

### macOS

macOS 11 or newer, Apple silicon or Intel. Open the disk image and drag "Unreal Gold" to Applications (or anywhere). The app isn't notarized, so the first time macOS refuses to open it: System Settings > Privacy & Security, scroll down to "Unreal Gold", **Open Anyway**. That's once.

The first start downloads OldUnreal's 227k_15 patch for macOS (about 153 MB), builds the game's app from it in `~/Library/Application Support/UGold Engine` and signs it there, in a window with a progress bar. It then asks for your Unreal Gold folder (not if it sits beside the app, named `UnrealGold`) and only reads it. Only `Maps`, `Music`, `Sounds` and `Textures` are needed from your copy. Settings, saves and logs are in `~/Library/Application Support/UGold`; `open -a "Unreal Gold" --args --choose-game-dir` asks for the folder again.

### Android

Android 10 or newer on 64-bit ARM, or an Intel or AMD Chromebook; OpenGL ES 3 for the GPU renderers. Install the APK, copy the original's `Maps`, `Music`, `Sounds` and `Textures` folders to the device (by default `/sdcard/UnrealGold`), start the app and point it at the folder (**Choose folder...**; it asks for "All files access" so it can read it). The first **Play** downloads OldUnreal's 227k_15 patch (about 125 MB) on the device, checks it and unpacks it into the app's own storage (about 250 MB), as the desktop packages do; it continues where it stopped if the connection drops. Your folder is only read, apart from `Save`, where the saved games go. A folder that already has the 227k patch applied works as before.

### RecompLauncher

On Windows and Linux, [RecompLauncher](https://recomplauncher.com) can set the game up (`recomplauncher.json` in the packages). It asks for your Unreal Gold folder, which is only read, and for a tick to download [OldUnreal's 227k_15 patch](https://github.com/OldUnreal/Unreal-testing/releases/tag/v227k_15) under OldUnreal's license. The patch is required: OldUnreal is the only one who distributes it, so it comes straight from their GitHub page and is checked against the same pinned SHA-256. Settings, saves and logs are then in `recompdata/game` inside the launcher's folder for the game. On Windows the maps, music, sounds and textures are copied there too, so your own folder stays as it is. The macOS app isn't set up by the launcher. RecompLauncher on Android can keep the app's saved games in its cloud saves, wherever your data folder is; no other app can ask for them. Phone and computer keep separate copies.

### Updating

Extract a newer zip over the old one, drag the newer app over the old one, or install the newer APK over the app. Settings and saves stay.

## Building and docs

* `BUILD.md`: every package from a fresh clone, with one command.
* `MATERIALS.md`: normal maps and reflections from your own textures, and where they go.
* `docs/RENDERERS.md`: the renderers the packages carry.

## Licences

The port's own work is under `LICENSE` (noncommercial, attribution). OldUnreal's patch keeps its own terms; its notices arrive with the download. The renderer and engine sources we build carry their own licenses, which travel with them. No game content belongs in this repository, ever: not the original's files, and not anything made from them.
