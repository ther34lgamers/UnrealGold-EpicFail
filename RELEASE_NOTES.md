## Changes since v0.2.1

- **Android: the engine is downloaded on the device.** The app no longer carries OldUnreal's 227k engine, which only OldUnreal may distribute. Like the Windows, Linux and macOS versions, the first Play downloads OldUnreal's 227k_15 patch from OldUnreal's GitHub page (about 125 MB), checks it against the pinned SHA-256 and unpacks it into the app's own storage. It asks first, shows its progress, and continues where it stopped if the connection drops. The APK shrinks from about 30 MB to about 7 MB.
- **Android: a retail folder is enough.** Copy only Maps, Music, Sounds and Textures: 227's newer files come with the download and replace the retail ones inside the app, as OldUnreal's installer does. Your folder is only read, apart from `Save`. A folder with the 227k patch already applied works as before.
- **Android: after the update** the setup screen comes up once and asks for the download. Settings and saved games stay.
- **Android TV:** with a remote, the setup screen shows which button has the focus and starts on Play, and the download question opens on "Accept and download".
- **The APK of this release was replaced once,** with the Android TV changes (version code 36; the first one had 35). If you installed the first one, install this one over it: nothing is lost and nothing is downloaded again.
- **Windows, Linux and macOS:** new packages with this version number. The game itself is as in v0.2.1.

## Requirements

- Your own **Unreal Gold** (Unreal and Return to Na Pali; CD, GOG or Steam): the folder with Maps, Music, Sounds and Textures. No download contains game files or any of OldUnreal's files: the first start downloads OldUnreal's 227k_15 patch from OldUnreal (an internet connection, once).
- **Android:** an arm64 Android device with Android 10 or newer, or an Intel or AMD Chromebook with Android apps; an internet connection for the first Play, and about 450 MB of free storage while the engine is set up (about 250 MB afterwards).
- **windows-x64:** 64-bit Windows, also Windows on ARM under its x64 emulation. The game folder must be writable (not under `Program Files`).
- **linux-x64, linux-arm64, linux-x86:** Linux on x86-64, ARM64 or 32-bit x86 with glibc 2.35 or newer (2.34 on ARM64), and for the first start curl or wget, tar, bzip2 and python3.
- For the materials on the desktop: on Linux python3 with NumPy, SciPy and Pillow.
- **macOS:** macOS 11 or newer on Apple silicon or Intel, an internet connection for the first start, and your Unreal Gold folder (Maps, Music, Sounds and Textures; CD, GOG or Steam, copied from a PC).

## Installation

### RecompLauncher (Windows and Linux)

1. Install the game from RecompLauncher.
2. Choose your Unreal Gold folder. On Linux, leave that folder where it is: the game keeps reading it.
3. Tick "Download OldUnreal's 227k_15 patch" and start the setup. It needs an internet connection once.

This is a separate copy: it doesn't take over settings or saved games from a game you set up without the launcher.

### Windows

1. Download the Windows zip of this release.
2. Extract it anywhere and start `Unreal Gold.exe`.
3. Follow the steps in the window; it needs an internet connection once. Later starts go straight into the game. The zip's `README.txt` has the details.

### Linux

1. Download the zip or the AppImage for your CPU.
2. Extract the zip (or make the AppImage executable) and start it.
3. Follow the steps in the window (or the terminal); it needs an internet connection once. The AppImage without FUSE: `--appimage-extract-and-run`. The zip's `README.txt` has the details.

### macOS

1. Download the disk image (`UnrealGold-v0.2.2-macos.dmg`), open it and drag "Unreal Gold" to Applications (or anywhere).
2. The first time, macOS says it cannot check the app for malicious software (it is not signed by a registered Apple developer): open System Settings > Privacy & Security, scroll to the message about "Unreal Gold" and click "Open Anyway".
3. At the first start the app sets the game's engine up, once, in a window that shows each step: it needs an internet connection.
4. Then it asks for your Unreal Gold folder (Maps, Music, Sounds and Textures; CD, GOG or Steam, copied from a PC), unless that folder is beside the app, named "UnrealGold". The folder is only read. The materials generator is not in the Mac app: make the normal maps with UGoldMaterials-Tools of the Linux or Windows download and copy the NabNrm files into `~/Library/Application Support/UGold/System`.

The disk image's `README.txt` has the details; `open -a "Unreal Gold" --args --choose-game-dir` asks for the game folder again.

### Android

1. Copy your Unreal Gold's Maps, Music, Sounds and Textures folders to the device, by default to /sdcard/UnrealGold. (A folder that also has System and the 227k patch applied, as earlier versions needed, works too.)
2. If you have version 0.1.19 or older, uninstall it first: Android refuses the update because the signing key is new. Its settings are lost. Saved games are in the `Save` folder of your game folder (/sdcard/UnrealGold/Save by default) and stay; copy that folder somewhere safe before you uninstall.
3. Install UnrealGold-v0.2.2-android-arm64-x86_64.apk.
4. Start Unreal Gold. The setup screen asks for the data folder (Choose folder... opens a browser) and for "All files access", and checks the files.
5. Press Play. The first time, the app asks to download OldUnreal's 227k_15 patch (about 125 MB, under OldUnreal's license): choose "Accept and download" and leave the app open until it is done. It needs an internet connection once; the game then starts, and later starts go straight into it.

## Known issues

- **RecompLauncher support is new:** the setup was run by hand the way the launcher runs it, on Linux x64 and under Wine, not yet from the launcher on a real Windows PC. Reports are welcome.
- **The Mac app was tested on one Mac,** an M1 with macOS 27, natively (arm64), not on an Intel Mac or under Rosetta, nor on macOS 11 to 26. Its Cancel button and an update from one release to the next were not tried on a Mac. Reports are welcome.
- **A virus scanner may still flag the Windows zip:** the launcher is not signed and downloads OldUnreal's patch, which some scanners distrust. Everything in it can be built from this repository.
- **The engine download on Android is new:** it was run with this release's APK on an ARM64 tablet with Android 13 and on a Shield TV with Android 11 (with the remote's keys): a fresh install, the download, and the game on the GPU and the software renderer; on the tablet also Cancel, a download that continued, and a dedicated server starting (nobody joined it). The APK that replaced the first one was installed over it on both devices and started the game. Not tried: an update over version 0.2.1 or older, a folder without the 227k patch applied, and play beyond the intro. Reports are welcome.
- **The Android download is OldUnreal's, too:** if their release page moves or changes the file, the first Play stops at the checksum and says so; the app then needs an update.
- **Cloud saves on Android** were tried with RecompLauncher's copies on the device, not yet with the upload to its cloud.
- The Mac app is signed ad hoc, not notarized: macOS asks once (step 2 above).
- **The first start has not been run on a real Windows PC or on Linux ARM64 / 32-bit x86 hardware:** Windows was run under Wine, the Linux ARM64 and x86 packages are built the same way but were not started. The zenity and kdialog progress dialogs were not looked at (the terminal output was). Reports are welcome.
- **The download is OldUnreal's:** if their release page moves or changes a file, the first start stops at the checksum and says so; the package then needs an update.
- **Intel and AMD Chromebooks have not been tried:** earlier versions' x86-64 build was checked on Android's x86-64 emulator and on a PC, not on a real Chromebook, and the engine download has not been run on x86-64 at all. Reports are welcome.
- The Menus button was tried on one device; the UT-style menus were not looked at after switching back with it.
- Pixel lighting was looked at in a few levels and the creature tour, not through the whole game; the Linux ARM64 library has not been run on real hardware and the Windows libraries were run under Wine only.
- The pads were tried with a real pad on a Mac (the same code) and with virtual pads on Linux, not yet with a real pad on Linux or Windows.
- XOpenGL EX's relief and reflections were checked in a few levels on Linux x64 (and on a Mac), not yet with the Windows, Linux ARM64 and x86 libraries. In dark places the relief is faint at 100%.
- A mouse has not been tried on Android, and the on-screen buttons use a fixed layout.
- 227's XOpenGL (desktop) draws the materials with its own bump mapping; the software renderer ignores them.
- Not in the PC downloads: the Android app's GPU renderer and touch controls.
