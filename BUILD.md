# Building Unreal Gold

One command builds everything a release holds, from a fresh clone on a Linux x86-64 PC: the Windows and Linux packages, the Android app and, with a Mac at hand, the macOS disk image. Nothing from a development machine is needed. The build downloads the toolchains, SDKs and OldUnreal's patches it builds against, and checks each one against a recorded SHA-256.

## What you need

* A Linux x86-64 PC (developed on Ubuntu 24.04) with about 25 GB free. The first run downloads about 3 GB.
* These packages (Debian and Ubuntu names; `scripts/build-release.sh` prints this line if something is missing):

```
sudo apt install clang lld llvm binutils g++ file python3 python3-numpy python3-scipy python3-pil python3-capstone zip unzip rsync curl xz-utils bzip2 git squashfs-tools
```

* For the Android app, a JDK 21 and the Android SDK and NDK. The build installs them into `third_party/` when you accept Google's license (below).
* Your own copy of Unreal and Return to Na Pali. The build reads the ini templates, the icon and the data list, and its 227 `ucc` compiles the script packages. No file of the original ends up in a package. `--game-dir <folder>` points at it (default `~/Games/UnrealGold`, or `UNREAL_DIR`).
* For the macOS image, a Mac (Apple silicon or Intel) with Xcode's command line tools and python3, reachable over passwordless `ssh` (below).

## Build

```
git clone <this repository> && cd UnrealGold-Release
scripts/build-release.sh v0.1.22 --code 33 --game-dir "<your Unreal Gold folder>" --accept-microsoft-license --accept-android-sdk-license
```

* `<tag>` (here `v0.1.22`) names the packages and must look like `vX.Y.Z`; `--any-tag` takes any name (for test builds, say `ci-1`).
* `--code <N>`: the Android version code. It has to grow with every published app, or Android refuses the update. Only the app needs it.
* `--desktop`, `--android`, `--macos`: build only those parts. Without any of them you get the desktop packages and the app.
* `--accept-microsoft-license`: accepts Microsoft's terms for the C runtime and Windows SDK that `xwin` downloads. Without it there are no Windows packages.
* `--accept-android-sdk-license`: accepts Google's terms for the SDK and NDK (installed once; `ANDROID_HOME` and `ANDROID_NDK` point at your own instead).
* `--no-fetch` skips the downloads when `third_party/` and `build/` already hold them.
* `--debug` builds a debuggable app signed with Gradle's debug key (`...-debug.apk`; no release key and no `--code` needed).

The packages land in:

* `build/release/UnrealGold-<tag>-{windows-x64,linux-x86,linux-x64,linux-arm64}.zip` and the three `.AppImage`s (`scripts/package-desktop.sh <tag> windows-x86` still makes a 32-bit Windows zip; releases leave it out)
* `build/release/UnrealGold-<tag>-android-arm64-x86_64.apk`
* `build/release/UGoldMaterials-Tools-<version>-windows.zip`
* `build/macos/unreal/release/<tag>/UnrealGold-<tag>-macos.dmg` (with `--macos`)

with their SHA-256 sums printed at the end. The first run takes a while (every platform's native code); later runs reuse `build/` and `third_party/`.

## The macOS image

It's built on a Mac, driven from the Linux PC over SSH: `scripts/macos/remote.sh` copies what the build needs to the Mac (`MAC_DIR`, default `~/UEM`) and brings the image back. Set `MAC_HOST` to the Mac's ssh name (default `MacBookPro`) and add `--macos`:

```
MAC_HOST=<your Mac> scripts/build-release.sh v0.1.22 --desktop --macos --accept-microsoft-license
```

On the Mac the build makes the whole app from OldUnreal's macOS disk image (`scripts/fetch-deps.sh --macos`, SHA-256 checked) and signs it ad hoc. Then it turns it into a small setup app that carries our files and byte deltas of the files we change (our bytes only), and no file of OldUnreal's. Before the image is made, the build runs that setup from OldUnreal's image, fresh and as an update, and checks that it rebuilds the app file for file. `scripts/check-no-oldunreal.sh` checks the image once more. `scripts/check-no-build-paths.sh` stops every package whose files name a folder of the building computer. The Android app is checked the same way (`scripts/android-release.sh`): it carries our render devices and libraries, and downloads OldUnreal's Linux patch on the device at its first start (`EngineSetup.java`, pinned by `packaging/setup/oldunreal.manifest`). `scripts/package-macos.sh <tag>` is the step on its own and lists anything missing. The app isn't notarized.

## Signing the Android app

Android installs an update only when it's signed with the same key as the app it replaces. The key is `~/.config/unreal227-android/release.jks`, with its password in `release.pass` beside it (`UE_RELEASE_KEYSTORE` and `UE_RELEASE_PASSFILE` name another pair). **No key? The first build makes one** (`scripts/android-newkey.sh`), and its apps then can't update one signed by somebody else: players have to uninstall that first. Back the key and its password up, and never commit them.

## Step by step

`scripts/build-release.sh` just runs the repository's scripts in order. Each one runs on its own as well, and its header says how: `scripts/fetch-deps.sh` (patches, SDKs, sysroots, `xwin`), the packaging scripts (`scripts/package-*.sh`, `scripts/make-linux-package.sh`, `scripts/make-appimage.sh`), the native builds (`scripts/build-*.sh`), and for Android `scripts/fetch-android-sdk.sh`, `scripts/android-newkey.sh` and `scripts/android-release.sh <tag> <code>` (`APK_DEBUG=1` for a debug app).

## Materials

Normal maps and reflections are made from your own textures and are never part of a release; `MATERIALS.md` has the details.

## Licences

Our own work is under `LICENSE` (noncommercial, attribution). OldUnreal's patch keeps its own terms; its notices arrive with the download. The renderer and engine sources we build carry their own licenses, which travel with them. No game content belongs in this repository, ever: not the original's files, and not anything made from them.
