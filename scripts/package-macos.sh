#!/usr/bin/env bash
# The Unreal Gold package for macOS: OldUnreal's 227k app (universal: Apple silicon and Intel) with the gamepad, menu and
# materials mods, XOpenGLDrvEX (XOpenGL with per-pixel lighting, the default renderer), the D-pad fix and a launcher, without
# any game files (the player supplies their own Unreal Gold). Runs on a Mac; from Linux it runs there over SSH
# (scripts/macos/remote.sh, MAC_HOST) and the package comes back (docs/MACOS.md).
#
#   scripts/package-macos.sh <tag> [--no-build]
#   -> build/macos/unreal/release/<tag>/UnrealGold-<tag>-macos.dmg and its .sha256
#
# The disk image holds README.txt, a link to Applications and "Unreal Gold.app": 227k's app from OldUnreal's disk image
# (third_party/oldunreal-227k/dl, scripts/fetch-deps.sh --macos; SHA-256 of the image and of its executable checked) with:
#   Contents/MacOS/Unreal, UCC         keep the player's files in ~/Library/Application Support/UGold, not OldUnreal's "Unreal"
#                                      (tools/macos/mac_engine_patch.py --folder-only; 227k loads modules itself)
#   Contents/MacOS/Launcher            the app's executable (tools/macos/launcher.c): runs Contents/Resources/launch.sh
#   Contents/MacOS/UGoldDpad.dylib     the gamepad's D-pad (scripts/build-dpad.sh), inserted by launch.sh
#   Contents/Resources/System/UGoldPad.u, .int, UGoldMenus.u, .int     Mod > Gamepad, Mod > Menu Style (build-gamepad.sh)
#   Contents/Resources/System/UGoldMaterials.u, .int, .txt              Mod > Materials (build-materials.sh --script-only)
#   Contents/Resources/System/XOpenGLDrvEX.dylib, .int                  the renderer (EX=1 scripts/build-xopengl227.sh)
#   Contents/Resources/System/DefaultOSX.ini   GameRenderDevice and WindowedRenderDevice XOpenGLDrvEX; [SDLDrv.SDLClient] Brightness
#                                      0.4 as on Linux and Android (227k's macOS template: 1.0, the brightest)
#   Contents/Resources/launch.sh       desktop/macos/launch.sh: finds the player's Unreal Gold, links its files, starts
#   Contents/Resources/UGoldRelease.txt   tag and commit
#   Contents/Info.plist                CFBundleExecutable Launcher, identifier org.realgamers.unreal, version <tag>
# signed ad hoc (codesign -s -): players open it once with System Settings > Privacy & Security > Open Anyway (README.txt).
# The materials tools (the normal-map generator) are not in it: they run 227's Linux ucc; maps made with the Linux or Windows
# tools work (README.txt). No software renderer of ours: 227k's app has its own renderers (FruCoRe on Metal, XOpenGL, ...).
#
# --no-build takes build/macos/xopenglex/227/XOpenGLDrvEX.dylib and build/macos/unreal/UGoldDpad.dylib as they are. The script
# packages (build/unreal/UGoldPad, UGoldMenus, materials/System) and XOpenGLDrvEX.int (build/xopenglex/227/linux-amd64) are the
# ones built on Linux: packages and .int files are the same on every platform. The packager checks: nothing but the files named
# above is added to or changed in OldUnreal's app; the native files are universal; the app verifies, also out of the image.
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
tag=""; build=1
for a in "$@"; do
  case "$a" in
    --no-build) build=0 ;;
    -h|--help) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    -*) echo "unknown option $a" >&2; exit 2 ;;
    *) [[ -z "$tag" ]] || { echo "one tag only" >&2; exit 2; }; tag="$a" ;;
  esac
done
[[ -n "$tag" ]] || { echo "usage: $0 <tag> [--no-build]" >&2; exit 2; }
dmg=third_party/oldunreal-227k/dl/OldUnreal-UnrealPatch227k-macOS.dmg
DMG_SHA=58b98cf1b71901e706592d475ad3c92ac087ade2767f12da598c44aa219b9ab4
EXE_SHA=da140af05a8916a9276f593c0850ed3f96dbc145479e8895017425722acb2211
FOLDER=UGold
MOD_VERSION="${MOD_VERSION:-$(grep -o 'MOD_VERSION:-v[0-9.]*' "$GAME_FOLDER/scripts/package-desktop.sh" | head -1 | cut -d- -f2)}"   # (the desktop zips')
mods=(build/unreal/UGoldPad/UGoldPad.u build/unreal/UGoldPad/UGoldPad.int build/unreal/UGoldMenus/UGoldMenus.u
      build/unreal/UGoldMenus/UGoldMenus.int build/unreal/materials/System/UGoldMaterials.u build/unreal/materials/System/UGoldMaterials.int)
ICON=packaging/appimage/unreal.png   # the game's icon (the Android app's launcher icon, as the AppImage's)
inputs=("${mods[@]}" build/xopenglex/227/linux-amd64/XOpenGLDrvEX.int "$dmg")

if [[ $(uname) != Darwin ]]; then
  for f in "${inputs[@]}"; do
    [[ -f "$repo/$f" ]] || { echo "no $f (scripts/build-gamepad.sh, build-materials.sh --script-only, scripts/build-xopenglex.sh 227 linux-amd64, scripts/fetch-deps.sh --macos)" >&2; exit 2; }
  done
  commit="$(git -C "$repo" rev-parse --short HEAD)"; [[ -z "$(git -C "$repo" status --porcelain)" ]] || commit+="+changes"
  exec env MAC_SYNC="${inputs[*]} build/tools/sdl3/include build/tools/glm/glm" MAC_ENV="UEM_COMMIT=$commit MOD_VERSION=$MOD_VERSION" \
    "$repo/scripts/macos/remote.sh" scripts/package-macos.sh "$@"
fi

cd "$repo"; source scripts/macos/package.sh
for f in "${inputs[@]}"; do [[ -f "$f" ]] || { echo "no $f" >&2; exit 2; }; done
if [[ $build == 1 ]]; then
  EX=1 PLATFORM=macos scripts/build-xopengl227.sh | grep -E '^built|rror'
  PLATFORM=macos scripts/build-dpad.sh | grep -E '^UGoldDpad|rror'
fi
xgl=build/macos/xopenglex/227/XOpenGLDrvEX.dylib; dpad=build/macos/unreal/UGoldDpad.dylib
for f in "$xgl" "$dpad"; do
  [[ -f "$f" ]] || { echo "no $f" >&2; exit 2; }
  [[ "$(lipo -archs "$f")" == "x86_64 arm64" ]] || { echo "$f: $(lipo -archs "$f"), not x86_64 + arm64" >&2; exit 2; }
done
scripts/check-no-build-paths.sh "$xgl" "$dpad"
commit="${UEM_COMMIT:-$(git rev-parse --short HEAD 2>/dev/null || echo unknown)}"   # (from Linux: the Mac's copy has no .git)

out="build/macos/unreal/release/$tag"; stage="build/macos/unreal/stage-$tag"; top="$stage/UnrealGold"
rm -rf "$stage"; mkdir -p "$out" "$top"
app="$top/Unreal Gold.app"; C="$app/Contents"; S="$C/Resources/System"
mac_app_from_dmg "$dmg" "$DMG_SHA" Unreal.app Contents/MacOS/Unreal "$EXE_SHA" "$app"
mac_snapshot "$app" "$stage/stock"

python3 tools/macos/mac_engine_patch.py --folder-only --user-folder "$FOLDER" "$C/MacOS/Unreal"
python3 tools/macos/mac_engine_patch.py --folder-only --user-folder "$FOLDER" "$C/MacOS/UCC"

install -m 755 "$xgl" "$S/"; install -m 755 "$dpad" "$C/MacOS/"
install -m 644 "${mods[@]}" build/xopenglex/227/linux-amd64/XOpenGLDrvEX.int "$S/"
sed "s/@VERSION@/$MOD_VERSION/" src/scripts/UGoldMaterials/README.txt > "$S/UGoldMaterials.txt"
# the renderer: DefaultOSX.ini is UTF-16 (little-endian, BOM), as 227k writes it
python3 -I - "$S/DefaultOSX.ini" <<'PY'
import sys
p = sys.argv[1]; raw = open(p, "rb").read(); assert raw[:2] == b"\xff\xfe", "DefaultOSX.ini is not UTF-16LE"
t = raw.decode("utf-16"); nl = "\r\n" if "\r\n" in t else "\n"; out = []; sec = ""; n = 0
for l in t.split(nl):
    if l.startswith("["): sec = l.strip()
    if sec == "[Engine.Engine]" and l.split("=")[0] in ("GameRenderDevice", "WindowedRenderDevice"):
        l = l.split("=")[0] + "=XOpenGLDrvEX.XOpenGLRenderDevice"; n += 1
    if sec == "[SDLDrv.SDLClient]" and l.startswith("Brightness="):   # 227k's macOS template has 1.0 (the brightest); Linux's 0.4
        l = "Brightness=0.400000"; n += 1
    if sec == "[SDLDrv.SDLClient]" and l.startswith("UseJoystick="):
        continue
    out.append(l)
    if l.strip() == "[SDLDrv.SDLClient]":                              # the gamepad (UGoldPad reads the joystick through SDLDrv)
        out.append("UseJoystick=True"); n += 1
if n != 4: sys.exit(f"DefaultOSX.ini: {n} of the 4 lines (2 render devices, SDLClient brightness and joystick) found")
open(p, "wb").write(nl.join(out).encode("utf-16"))
PY

mac_launcher "$app"
install -m 755 desktop/macos/launch.sh "$C/Resources/launch.sh"
printf 'Unreal Gold for macOS %s (commit %s): 227k with UGoldPad, UGoldMenus, UGoldMaterials %s, XOpenGLDrvEX, UGoldDpad\n' \
  "$tag" "$commit" "$MOD_VERSION" > "$C/Resources/UGoldRelease.txt"
mac_plist "$app" org.realgamers.unreal "Unreal Gold" "$tag"
mac_icon "$app" "$ICON"

M=./Contents/MacOS; RS=./Contents/Resources/System
mac_check_changes "$app" "$stage/stock" \
  "$M/Launcher $M/UGoldDpad.dylib $RS/UGoldPad.u $RS/UGoldPad.int $RS/UGoldMenus.u $RS/UGoldMenus.int $RS/UGoldMaterials.u $RS/UGoldMaterials.int $RS/UGoldMaterials.txt $RS/XOpenGLDrvEX.dylib $RS/XOpenGLDrvEX.int ./Contents/Resources/UGoldRelease.txt ./Contents/Resources/launch.sh ./Contents/Resources/AppIcon.icns" \
  "./Contents/Info.plist $M/Unreal $M/UCC $RS/DefaultOSX.ini"
codesign --force -s - --identifier org.realgamers.unreal.ucc "$C/MacOS/UCC"
codesign --force -s - --identifier org.realgamers.unreal.engine "$C/MacOS/Unreal"
mac_sign "$app" "$C/MacOS/UGoldDpad.dylib" "$S/XOpenGLDrvEX.dylib"

cat > "$top/README.txt" <<EOF
Unreal Gold for macOS ($tag), with gamepad support, the classic menus, materials and per-pixel lighting
========================================================================================================

OldUnreal's Unreal 227k app (Apple silicon and Intel Macs, macOS 11 or newer) for Unreal Gold (Unreal and Return to Na Pali),
with the same additions as the Linux, Windows and Android versions:
  * Mod > Gamepad (UGoldPad): stick sensitivity, dead zones, response curve, turn boost and aim assist; a HUD page without a
    keyboard. The gamepad's D-pad works (227k's own build misses it).
  * Mod > Menu Style (UGoldMenus): the UT-style menus or Unreal's original full-screen ones, with an Enhancements page.
  * Mod > Materials (UGoldMaterials $MOD_VERSION): relief and reflections from normal maps. The maps are made from your own
    textures with UGoldMaterials-Tools of the Linux or Windows download; copy the NabNrm_*.u and .int files it makes into
    ~/Library/Application Support/UGold/System.
  * XOpenGL EX, XOpenGL with per-pixel lighting, as the renderer (Options > Preferences > Video; FruCoRe, 227k's Metal
    renderer, is there too).
It has no game files: you need your own Unreal Gold (CD, GOG or Steam), copied from a PC.

Installation
  1. Drag "Unreal Gold.app" to Applications (or anywhere).
  2. The first time, macOS says it cannot check the app for malicious software (it is not signed by a registered Apple
     developer). Open System Settings > Privacy & Security, scroll down to the message about "Unreal Gold" and click
     "Open Anyway". Later starts open normally.
  3. At the first start the app sets up the game's engine, once, in a window that shows each step and the progress: it
     downloads OldUnreal's Unreal patch 227k_15 for macOS from github.com/OldUnreal (about 153 MB) and checks it against its
     checksum (this disk image carries none of OldUnreal's files: they may not be redistributed), installs it with this
     app's files into ~/Library/Application Support/UGold Engine and deletes the download. It needs an internet connection,
     once; a newer version of this app adds its own files again without a new download.
  4. Then the app asks for your Unreal Gold folder: the one with Maps, Music, Sounds and Textures (nothing from
     its System folder is needed). It is not asked when that folder is beside the app, named UnrealGold, or when those folders
     were copied into ~/Library/Application Support/Unreal for OldUnreal's own app. The folder is only read.

Where things are
  Settings, saves, logs and screenshots: ~/Library/Application Support/UGold (not OldUnreal's "Unreal" folder, so OldUnreal's
  own app keeps its settings). The game's files are linked from your folder into it.
  To choose another game folder: open -a "Unreal Gold" --args --choose-game-dir

Built from commit $commit of the port source. OldUnreal's 227: https://www.oldunreal.com
EOF

# OldUnreal's files out: the image carries the setup app, which makes this app at the first start (scripts/macos/package.sh)
mac_ou_wrap "$app" "UGold Engine" "Unreal patch 227k_15"
dmg_out="$out/UnrealGold-$tag-macos.dmg"
mac_dmg "$top" "Unreal Gold" "$dmg_out"
rm -rf "$stage"   # (the image has it all)
echo "built $repo/$dmg_out ($(du -h "$dmg_out" | cut -f1))"
