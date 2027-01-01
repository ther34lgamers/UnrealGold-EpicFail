#!/usr/bin/env bash
# Build everything an Unreal Gold release holds, from a clean clone, in one command (BUILD.md has the details):
#   scripts/build-release.sh <tag> [--code N] [--desktop] [--android] [--macos] [--game-dir DIR]
#                            [--accept-microsoft-license] [--accept-android-sdk-license] [--no-fetch] [--any-tag]
# -> build/release/UnrealGold-<tag>-{windows-x64,linux-x86,linux-x64,linux-arm64}.zip, UnrealGold-<tag>-linux-*.AppImage,
#    UnrealGold-<tag>-android-arm64-x86_64.apk, UGoldMaterials-Tools-*-windows.zip (the materials generator for Windows) and SHA256SUMS.
# --game-dir: your Unreal Gold install with OldUnreal's 227 patch for Linux (default ~/Games/UnrealGold, or UNREAL_DIR): its 227 script
#   compiler builds the mods, and the app takes the list of data files (names and sizes) and its icon from it. Nothing else of it is used.
# --code: the Android version code (required with --android). Without --accept-microsoft-license the Windows zips are left out.
# The app carries none of OldUnreal's files (it downloads the patch on the device); the build reads the patch only to find the libraries
# the engine needs, and scripts/android-release.sh checks the APK against it.
# The first run downloads about 2 GB (the engine patches, sysroots, the Microsoft C runtime and SDK, the Android SDK and NDK).
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
cd "$repo"; . scripts/lib-build.sh; build_args "$@"
export UNREAL_DIR="${game_dir:-${UNREAL_DIR:-$HOME/Games/UnrealGold}}"
[[ -d "$UNREAL_DIR/System" ]] || { echo "no Unreal Gold install at $UNREAL_DIR (--game-dir): the folder with System, Maps, Textures, Sounds, Music" >&2; exit 2; }
APT="clang lld llvm binutils g++ file python3 python3-numpy python3-scipy python3-pil python3-capstone zip unzip rsync curl xz-utils bzip2 git squashfs-tools"
host_check "$APT" clang g++ python3 zip unzip rsync curl xz ar file mksquashfs git; py_check "$APT" numpy scipy PIL
[[ $want_android == 0 ]] || { py_check "$APT" capstone; }

if [[ $do_fetch == 1 ]]; then
  step "fetching the engine patches, sysroots and tools"
  scripts/fetch-deps.sh --unreal-desktop $ms $( [[ $want_macos == 1 ]] && echo --macos )
  if [[ $want_android == 1 ]]; then scripts/fetch-deps.sh --unreal-android --android-x86_64; fi
fi
if [[ $want_desktop == 1 ]]; then
  step "desktop zips and AppImages (materials generator included)"
  plats=(windows-x64 linux-x86 linux-x64 linux-arm64)
  [[ -n "$ms" ]] || { echo "no --accept-microsoft-license: the Windows zips are left out" >&2; plats=(linux-x86 linux-x64 linux-arm64); }
  scripts/package-desktop.sh "$tag" "${plats[@]}"
fi
[[ $want_macos == 0 ]] || macos_image    # (scripts/lib-build.sh: scripts/package-macos.sh on MAC_HOST)
if [[ $want_android == 1 ]]; then
  android_sdk
  export ANDROID_NDK
  R64="$repo/build/sysroot-release-linux-arm64"; RAM="$repo/build/sysroot-release-linux-amd64"
  step "Android: render devices and the engine's side (arm64)"
  scripts/build-gpudrv.sh 227 linux-arm64; scripts/build-axopengl.sh 227 linux-arm64
  SYSROOT="$R64" PKG=SoftDrv227 PLATFORM=linux-arm64 scripts/build-softdrv.sh
  step "Android: the app's libraries, the mods and the payload (arm64)"
  scripts/android-libs.sh; scripts/build-gamepad.sh; python3 -I tools/android_payload.py
  step "Android: the x86-64 side (Intel and AMD Chromebooks)"
  scripts/build-gpudrv.sh 227 linux-amd64; scripts/build-axopengl.sh 227 linux-amd64
  SYSROOT="$RAM" PKG=SoftDrv227 PLATFORM=linux-amd64 scripts/build-softdrv.sh
  ANDROID_ABI=x86_64 scripts/android-libs.sh; python3 -I tools/android_payload.py --abi x86_64
  step "Android: the signed APK"
  scripts/android-release.sh "$tag" "$code"
fi
step "checksums"
( cd build/release && { ls UnrealGold-"$tag"-* 2> /dev/null || true; } | xargs -r sha256sum )
echo; echo "done: build/release/"
