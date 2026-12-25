## Requirements

- Your own **Unreal Gold** (Unreal and Return to Na Pali; CD, GOG or Steam): the folder with Maps, Music, Sounds and Textures. No download contains game files or any of OldUnreal's files: the first start downloads OldUnreal's 227k_15 patch from OldUnreal (an internet connection, once).
- **Android:** an arm64 Android device with Android 10 or newer, or an Intel or AMD Chromebook with Android apps (the app of v0.1.19, unchanged).
- **windows-x64:** 64-bit Windows, also Windows on ARM under its x64 emulation. **windows-x86:** 32-bit Windows. The game folder must be writable (not under `Program Files`).
- **linux-x64, linux-arm64, linux-x86:** Linux on x86-64, ARM64 or 32-bit x86 with glibc 2.35 or newer (2.34 on ARM64), and for the first start curl or wget, tar and bzip2.
- For the materials on the desktop: on Windows a 64-bit Windows; on Linux python3 with NumPy, SciPy and Pillow.
- **macOS:** macOS 11 or newer on Apple silicon or Intel, an internet connection for the first start, and your Unreal Gold folder (Maps, Music, Sounds and Textures; CD, GOG or Steam, copied from a PC).

## Installation

### Windows

1. Download the Windows zip of this release (windows-x64 on 64-bit Windows).
2. Extract either Windows zip (windows-x64 is the better choice on 64-bit Windows) anywhere and start `Unreal Gold.exe`.
3. Follow the steps in the window; it needs an internet connection once. Later starts go straight into the game. The zip's `README.txt` has the details.

### Linux

1. Download the zip or the AppImage for your CPU.
2. Extract the zip (or make the AppImage executable) and start it.
3. Follow the steps in the window (or the terminal); it needs an internet connection once. The AppImage without FUSE: `--appimage-extract-and-run`. The zip's `README.txt` has the details.

### macOS

1. Download the disk image (`-macos.dmg`), open it and drag "Unreal Gold" to Applications (or anywhere).
2. The first time, macOS says it cannot check the app for malicious software (it is not signed by a registered Apple developer): open System Settings > Privacy & Security, scroll to the message about "Unreal Gold" and click "Open Anyway".
3. At the first start the app sets the game's engine up, once, in a window that shows each step: it needs an internet connection.
4. Then it asks for your Unreal Gold folder (Maps, Music, Sounds and Textures; CD, GOG or Steam, copied from a PC), unless that folder is beside the app, named "UnrealGold". The folder is only read. The materials generator is not in the Mac app: make the normal maps with UGoldMaterials-Tools of the Linux or Windows download and copy the NabNrm files into `~/Library/Application Support/UGold/System`.

The disk image's `README.txt` has the details; `open -a "Unreal Gold" --args --choose-game-dir` asks for the game folder again.

### Android

1. Copy your Unreal Gold's System, Maps, Textures, Sounds and Music folders (and SystemLocalized and Help if you have them) to the device, by default to /sdcard/UnrealGold.
2. Install UnrealGold-v0.1.19-android-arm64-x86_64.apk (over 0.1.0 to 0.1.18: settings and saved games are kept).
3. Start Unreal Gold. The setup screen asks for the data folder (Choose folder... opens a browser) and for "All files access", checks the files, and starts the game with Play.

## Known issues

- **The Mac app was tested on one Mac,** an M1 with macOS 27, natively (arm64), not on an Intel Mac or under Rosetta, nor on macOS 11 to 26. Its Cancel button and an update from one release to the next were not tried on a Mac. Reports are welcome.
- The Mac app is signed ad hoc, not notarized: macOS asks once (step 2 above).
- **The first start has not been run on a real Windows PC or on Linux ARM64 / 32-bit x86 hardware:** Windows was run under Wine, the Linux ARM64 and x86 packages are built the same way but were not started. The zenity and kdialog progress dialogs were not looked at (the terminal output was). Reports are welcome.
- **This downloads from OldUnreal:** if their release page moves or changes a file, the first start stops at the checksum and says so; the package then needs an update.
- **Intel and AMD Chromebooks have not been tried:** the x86-64 build was checked on Android's x86-64 emulator and on a PC, not on a real Chromebook. Reports are welcome.
