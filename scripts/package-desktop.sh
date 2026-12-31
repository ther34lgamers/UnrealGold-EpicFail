#!/usr/bin/env bash
# The Unreal Gold desktop zips: OldUnreal's 227k_15 patch for one platform with our additions, without any game data.
#
#   scripts/package-desktop.sh <tag> [--no-build] [platform...]
#     platforms: windows-x86 windows-x64 linux-x86 linux-x64 linux-arm64 (default: all five)
#   -> build/release/UnrealGold-<tag>-<platform>.zip, and for Linux also UnrealGold-<tag>-<platform>.AppImage
#      (scripts/make-appimage.sh: the zip's content in one file that finds the game files in its own folder, or asks)
#
# The zips hold none of OldUnreal's files (they may not be redistributed): the first start downloads the 227k_15 patch from OldUnreal's
# release page, checks its SHA-256 (packaging/setup/oldunreal.manifest), unpacks it, lays our files over it, takes OpenGLDrv out and
# deletes the download; the player's own Unreal Gold folder is asked for with a folder browser. Player instructions: src/desktop/README.txt
# (README.txt in the zip). There is no Windows ARM64 zip: OldUnreal publishes no ARM64 build of 227 for Windows (its engine source is
# not public); Windows on ARM runs the x64 zip under its x64 emulation (the README says so).
#
# What a zip contains (the files are our own; nothing of OldUnreal's: scripts/check-no-oldunreal.sh stops the build otherwise):
#   Windows: UnrealGold/Unreal Gold.exe (src/desktop/windows/launcher.c + packaging/setup/ousetup.c: the setup and the start),
#     UnrealGold/payload/ (what is laid over the engine), README.txt, recomplauncher.json
#   Linux: UnrealGold/UnrealGold.sh, "Unreal Gold.desktop", README.txt, recomplauncher.json (RecompLauncher's profile) and app/ (scripts/make-linux-package.sh: AppRun, game.conf,
#     setup library, game/ = the payload); the AppImage is app/ in one file
#   the payload:
#   System/UGoldPad.u, .int               Mod > Gamepad and the HUD page without a keyboard (scripts/build-gamepad.sh)
#   System/UGoldMenus.u, .int             Mod > Menu Style: the classic menus, their size and ENHANCEMENTS pages (build-gamepad.sh too)
#   Linux: <engine folder>/UGoldDpad.so   the gamepad (every pad in one layout, its D-pad, hot-plugging), preloaded by UnrealGold.sh (build-dpad.sh)
#   Linux: <engine folder>/UGoldRestart.so   the restart from the game's menus, preloaded by UnrealGold.sh (build-dpad.sh too)
#   windows-x64: System64/SoftDrv.dll   the software renderer port in place of 227k's, with SoftDrv-source.zip
#   <engine folder>/XOpenGLDrv.*, XOpenGLDrvEX.*   our builds of 227k's SDK source (scripts/build-xopengl227.sh, build-xopenglex.sh), over 227k's file
#   System/UGoldMaterials.u, .int, .txt   Mod > Materials (scripts/build-materials.sh --script-only; MOD_VERSION)
#   UGoldMaterials-Tools/                 the normal-map generator: Windows the tools zip's content (package-materials-windows.sh,
#                                         its own Python; TOOLS_VERSION), Linux the Python scripts with make-materials.sh (system python3)
#   Linux: <engine folder>/SoftDrv.so     the software renderer port for 227 (PKG=SoftDrv227 scripts/build-softdrv.sh, release
#                                         sysroots), SoftDrv-source.zip (its license: the source with every copy), UnrealGold.sh (the launcher
#                                         starts the engine with -NoForceSDLDrv), tools/drop-opengl.sh (run by the setup, then deleted)
#   UnrealGold-LICENSE.txt (ours), OldUnreal-LICENSE.md (the SDK's license text, which our builds of its source stay under)
# What the setup changes of OldUnreal's files, on the player's PC: OpenGLDrv is taken out (modules, texts, settings; Linux ARM64 keeps it),
# Linux x64/ARM64 drop the 32-bit engine from System, ARM64 gets the ini templates 227k's own SystemARM64 lacks. windows-x86 keeps 227k's own
# SoftDrv.dll (the reference the port matches).
#
# Build steps (skipped with --no-build): UGoldPad, UGoldMenus, UGoldDpad, UGoldMaterials, SoftDrv227 for each Linux platform, the Windows materials tools.
# They need the player-side install UNREAL_DIR (default ~/Games/UnrealGold: its 227 ucc compiles the mods) and from
# scripts/fetch-deps.sh --unreal-desktop: third_party/oldunreal-227k, build/tools/lld,
# build/sysroot-release-linux-{amd64,arm64,x86}.
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
MOD_VERSION="${MOD_VERSION:-v0.2.1}"; TOOLS_VERSION="${TOOLS_VERSION:-v0.3.2}"
tag=""; build=1; plats=()
for a in "$@"; do
  case "$a" in
    --no-build) build=0 ;;
    windows-x86|windows-x64|linux-x86|linux-x64|linux-arm64) plats+=("$a") ;;
    -h|--help) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    -*) echo "unknown option $a (see --help)" >&2; exit 2 ;;
    *) [[ -z "$tag" ]] || { echo "one tag only ($tag, $a)" >&2; exit 2; }; tag="$a" ;;
  esac
done
[[ -n "$tag" ]] || { echo "usage: $0 <tag> [--no-build] [platform...]" >&2; exit 2; }
[[ ${#plats[@]} -gt 0 ]] || plats=(windows-x86 windows-x64 linux-x86 linux-x64 linux-arm64)
want() { local p; for p in "${plats[@]}"; do [[ "$p" == "$1" ]] && return 0; done; return 1; }
wantos() { local p; for p in "${plats[@]}"; do [[ "$p" == "$1"-* || "$p" == "$1" ]] && return 0; done; return 1; }
tp="$repo/third_party/oldunreal-227k"; winzip="$tp/dl/OldUnreal-UnrealPatch227k-Windows.zip"; lnx="$tp/patch-linux"
[[ -f "$winzip" && -x "$lnx/System64/unreal-bin-amd64" && -f "$tp/sdk/LICENSE.md" ]] || { echo "227k missing: scripts/fetch-deps.sh --unreal-desktop" >&2; exit 2; }
for c in zip unzip readelf rsync python3; do command -v $c >/dev/null || { echo "$c is needed" >&2; exit 2; }; done
for p in "${plats[@]}"; do   # the Linux AppImages (made after each zip) need these: fail now, not after the build
  case "$p" in linux-x86) a=i686 ;; linux-x64) a=x86_64 ;; linux-arm64) a=aarch64 ;; *) continue ;; esac
  command -v mksquashfs >/dev/null || { echo "mksquashfs is needed for the AppImages (squashfs-tools)" >&2; exit 2; }
  [[ -f "$repo/build/tools/appimage-runtime/runtime-$a" ]] || { echo "no AppImage runtime for $p: scripts/fetch-deps.sh --unreal-desktop" >&2; exit 2; }
done
rel="$repo/build/release"; work="$repo/build/unreal/desktop"; mkdir -p "$rel" "$work"
pad="$repo/build/unreal/UGoldPad"; men="$repo/build/unreal/UGoldMenus"; mat="$repo/build/unreal/materials/System"; wintools="$repo/build/unreal/materials-windows/UGoldMaterials-Tools-$TOOLS_VERSION-windows"
# platform -> the build's name (scripts/build-softdrv.sh), the engine folder, the executable
linux_build() { case "$1" in linux-x86) echo linux-x86 ;; linux-x64) echo linux-amd64 ;; linux-arm64) echo linux-arm64 ;; esac; }
bindir_of() { case "$1" in windows-x86|linux-x86) echo System ;; windows-x64|linux-x64) echo System64 ;; linux-arm64) echo SystemARM64 ;; esac; }

if [[ $build == 1 ]]; then
  "$GAME_FOLDER/scripts/build-gamepad.sh"
  "$GAME_FOLDER/scripts/build-dpad.sh"
  "$GAME_FOLDER/scripts/build-materials.sh" --script-only
  for p in "${plats[@]}"; do
    [[ $p == linux-* ]] || continue
    b="$(linux_build "$p")"
    case "$b" in linux-amd64) sr="$repo/build/sysroot-release-linux-amd64" ;; *) sr="$repo/build/sysroot-release-$b" ;; esac
    [[ -d "$sr/usr/include" ]] || { echo "no sysroot $sr: scripts/fetch-deps.sh --unreal-desktop" >&2; exit 2; }
    SYSROOT="$sr" PKG=SoftDrv227 PLATFORM="$b" "$repo/scripts/build-softdrv.sh"
  done
  if want windows-x64; then PKG=SoftDrv227 PLATFORM=windows-x64 "$repo/scripts/build-softdrv.sh" 2>&1 | grep -v -e DllMain -e '^NOTE:'; fi
  if wantos windows; then "$GAME_FOLDER/scripts/package-materials-windows.sh" "$TOOLS_VERSION"; fi
  # 227k's XOpenGLDrv with the materials left out of mirrors
  for p in "${plats[@]}"; do
    case "$p" in windows-*) xs=("$p") ;; *) xs=("$(linux_build "$p")") ;; esac
    for x in "${xs[@]}"; do PLATFORM="$x" "$repo/scripts/build-xopengl227.sh"; "$repo/scripts/build-xopenglex.sh" 227 "$x" | grep -E '^built|rror'; done
  done
fi
for f in "$pad/UGoldPad.u" "$pad/UGoldPad.int" "$men/UGoldMenus.u" "$men/UGoldMenus.int" "$mat/UGoldMaterials.u" "$mat/UGoldMaterials.int"; do
  [[ -f "$f" ]] || { echo "missing $f: run without --no-build" >&2; exit 1; }
done

# README.txt for one platform (CRLF on Windows)
readme() {   # <platform> <out>
  python3 -I - "$GAME_FOLDER/src/desktop/README.txt" "$2" "$1" "$tag" "$MOD_VERSION" "$(bindir_of "$1")" <<'PY'
import sys
src, out, plat, tag, modv, bindir = sys.argv[1:7]
names = {"windows-x86": "Windows (32-bit x86)", "windows-x64": "Windows (x64)", "linux-x86": "Linux (32-bit x86)",
         "linux-x64": "Linux (x86-64)", "linux-arm64": "Linux (ARM64)"}
win = plat.startswith("windows")
if win:
    install = ("1. Extract the zip anywhere and double-click \"Unreal Gold.exe\" (a desktop shortcut to it is handy).\n"
               "2. The first start asks for your Unreal Gold folder, the one with Maps, Music, Sounds and Textures (the installed game, or a copy). Then it sets up, showing each step in a window:\n"
               "   - it downloads OldUnreal's 227k_15 patch from github.com/OldUnreal (about 118 MB) and checks it against its checksum,\n"
               "   - installs it into your Unreal Gold folder the way OldUnreal's own installer does (its newer Maps, Textures, Sounds and Music replace the retail ones, so copy the folder first if you want to keep the original),\n"
               "   - adds our files, takes OpenGLDrv out (XOpenGL replaces it) and deletes the download.\n"
               "That needs an internet connection, once. A newer package of ours only adds its own files again, without a new download. Settings from an earlier Unreal that name OpenGLDrv get corrected at each start.")
    if plat == "windows-x64":
        start = ("Double-click Unreal Gold.exe; it starts System64\\Unreal.exe in your game folder.\n"
                 "Windows on ARM: use this zip, it runs under Windows' x64 emulation (OldUnreal has no ARM64 build of 227 for Windows).")
    else:
        start = ("Double-click Unreal Gold.exe; it starts System\\Unreal.exe in your game folder.\n"
                 "On 64-bit Windows, take the windows-x64 zip instead: the same game on the 64-bit engine.")
else:
    glibc = "2.34" if plat == "linux-arm64" else "2.35"
    install = ("1. Extract the zip and run UnrealGold.sh (or double-click \"Unreal Gold.desktop\"; on GNOME right-click it > Allow Launching first). The AppImage is the same thing in one file: make it executable and run it.\n"
               "2. The first start asks for your Unreal Gold folder, the one with Maps, Music, Sounds and Textures (or put that folder beside the extracted one, or this zip's folder inside it). It's only read, and remembered.\n"
               "3. Then the setup runs, in a progress window (or in the terminal, if you started it from one):\n"
               "   - it downloads OldUnreal's 227k_15 patch from github.com/OldUnreal (about 125 MB) and checks it against its checksum,\n"
               "   - unpacks it into ~/.local/share/UnrealGold-227/package, adds our files, takes OpenGLDrv out (XOpenGL replaces it; ARM64 keeps both) and deletes the download.\n"
               "That needs curl (or wget), tar, bzip2, python3 and an internet connection, once; a newer package of ours runs it again. Settings and saves live in ~/.local/share/UnrealGold-227/game.")
    start = (f"./UnrealGold.sh in a terminal; a map or URL and engine options can follow (./UnrealGold.sh Vortex2, say). It starts the engine in {bindir}, which also holds the settings ({bindir}/UnrealLinux.ini and User.ini) and the log. "
             f"Needs glibc {glibc} or newer (Ubuntu 22.04, Debian 12, Fedora 36 or later); 227 brings its own SDL3 and OpenAL.")
soft = "" if plat == "windows-x86" else (
    "- The original Unreal software renderer, our port, in place of 227's (which draws no menu text on 64-bit Windows): Options > Preferences > Video > Video Driver: Software Rendering, then Restart.\n") if win else (
    "- The original Unreal software renderer, ported to 227 for Linux, which has none of its own: Options > Preferences > Video > Video Driver: Software Rendering, then Restart, or start with ./UnrealGold.sh --renderer=soft. "
    + ("--renderer=gl is OpenGL (the default), --renderer=xgl XOpenGL, which needs OpenGL 3.3.\n" if plat == "linux-arm64" else
       "--renderer=gl goes back to XOpenGL. Handy on machines without OpenGL 3.3, which XOpenGL needs, or if you like the look.\n"))
tools = ("Double-click UGoldMaterials-Tools\\Make materials.bat (64-bit Windows; the Python it needs is in that folder)."
         if win else "In a terminal, run UGoldMaterials-Tools/make-materials.sh (it needs python3 with NumPy, SciPy and Pillow; see its README.txt).")
note = ("" if win or plat == "linux-arm64" else
        "OpenGL (OpenGLDrv) is replaced by XOpenGL; settings that name it are changed at the start.\n")
lic = "" if plat == "windows-x86" else "SoftDrv-source.zip: the software renderer port's source and license (which asks for the source with every copy).\n"
t = open(src, encoding="utf-8").read()
for k, v in {"@VERSION@": tag, "@PLATFORM_NAME@": names[plat], "@MOD_VERSION@": modv, "@START@": start, "@INSTALL@": install, "@LINUX_SOFTDRV@": soft, "@OPENGL_NOTE@": note,
             "@TOOLS_HOW@": tools, "@LINUX_LICENCE@": lic,
             "@OLD_INI@": "System\\Unreal.ini and System\\User.ini" if win else f"{bindir}/UnrealLinux.ini and {bindir}/User.ini"}.items():
    t = t.replace(k, v)
import re
left = re.findall(r"@[A-Z_]+@", t)
if left: sys.exit(f"README placeholders left: {left}")
open(out, "w", encoding="utf-8", newline="\r\n" if win else "\n").write(t)
PY
}

# the Windows launcher (the setup library of packaging/setup and the start): clang-cl + lld-link + the xwin CRT/SDK, 32-bit, one per engine
winlauncher() {   # <windows-x86|windows-x64> <out exe>
  local xw="${XWIN_DIR:-$repo/build/tools/xwin-splat}" gen="$work/launcher-gen" def=""
  [[ $1 == windows-x64 ]] && def="/DUGOLD_X64"
  command -v clang-cl >/dev/null || export PATH="$repo/build/tools/clang-cl-bin:$PATH"
  rm -rf "$gen"; mkdir -p "$gen"; python3 -I "$repo/packaging/setup/gen-manifest-h.py" "$repo/packaging/setup/oldunreal.manifest" "$gen/ou-manifest.h" 227k-windows
  # what the program is, its icon and "no administrator rights" (llvm-rc: the llvm package, as llvm-dlltool)
  local rc; rc="$(command -v llvm-rc || ls /usr/lib/llvm-*/bin/llvm-rc 2>/dev/null | sort -V | tail -1)"
  [[ -n "$rc" ]] || { echo "no llvm-rc (package llvm)" >&2; exit 2; }
  python3 -I "$repo/packaging/setup/gen-win-rc.py" "$gen" "$tag" "Unreal Gold" "Unreal Gold.exe" "$repo/packaging/appimage/unreal.png"
  ( cd "$gen" && "$rc" /no-preprocess /fo launcher.res launcher.rc )
  local inc=(/imsvc "$xw/crt/include" /imsvc "$xw/sdk/include/ucrt" /imsvc "$xw/sdk/include/um" /imsvc "$xw/sdk/include/shared") o s
  for o in launcher ousetup; do
    s="$GAME_FOLDER/src/desktop/windows/launcher.c"; [[ $o == ousetup ]] && s="$repo/packaging/setup/ousetup.c"
    clang-cl --target=i686-pc-windows-msvc /c /TC /O1 /MT /W3 /DWIN32 $def /D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH "/DPORT_ID=L\"$tag $commit\"" \
      /I"$repo/packaging/setup" /I"$gen" "${inc[@]}" "/Fo$gen/$o.obj" "$s" 2>&1 | grep -E "error" || true
  done
  "$repo/build/tools/lld/lld-link" /nologo /machine:x86 /subsystem:windows /release /manifest:no "/out:$2" /libpath:"$xw/crt/lib/x86" /libpath:"$xw/sdk/lib/ucrt/x86" \
    /libpath:"$xw/sdk/lib/um/x86" "$gen/launcher.obj" "$gen/ousetup.obj" "$gen/launcher.res" user32.lib kernel32.lib gdi32.lib shell32.lib ole32.lib comctl32.lib winhttp.lib bcrypt.lib
  rm -rf "$gen"
}
commit="$(git -C "$repo" rev-parse --short HEAD 2>/dev/null || echo unknown)"; [[ -z "$(git -C "$repo" status --porcelain 2>/dev/null)" ]] || commit+="+changes"
glibc_max() { readelf -V --wide "$1" | grep -oE 'Name: GLIBC_[0-9.]+' | sed 's/.*_//' | sort -V | tail -1; }

for p in "${plats[@]}"; do
  echo "== $p"
  top="$work/$p"; rm -rf "$top"; bindir="$(bindir_of "$p")"
  st="$top/payload"; mkdir -p "$st/System" "$st/$bindir"           # our files only
  # --- XOpenGLDrv (227k's SDK source, no materials in mirrors: scripts/build-xopengl227.sh) over 227k's file, and XOpenGLDrvEX beside it
  case "$p" in windows-*) xp="$p"; xe=dll ;; *) xp="$(linux_build "$p")"; xe=so ;; esac
  f="$repo/build/xopengl227/$xp/XOpenGLDrv.$xe"; [[ -f "$f" ]] || { echo "missing $f: run without --no-build" >&2; exit 1; }
  cp -f "$f" "$st/$bindir/XOpenGLDrv.$xe"
  e="$repo/build/xopenglex/227/$xp"; [[ -f "$e/XOpenGLDrvEX.$xe" ]] || { echo "missing $e/XOpenGLDrvEX.$xe: run without --no-build" >&2; exit 1; }
  cp -f "$e/XOpenGLDrvEX.$xe" "$st/$bindir/"; cp -f "$e/XOpenGLDrvEX.int" "$st/System/"
  # --- the mods
  cp "$pad/UGoldPad.u" "$pad/UGoldPad.int" "$men/UGoldMenus.u" "$men/UGoldMenus.int" "$mat/UGoldMaterials.u" "$mat/UGoldMaterials.int" "$st/System/"
  sed "s/@VERSION@/$MOD_VERSION/" "$GAME_FOLDER/src/scripts/UGoldMaterials/README.txt" > "$st/System/UGoldMaterials.txt"
  # Windows: the window title is the [General] of Unreal.int (the engine's name: "Unreal"); ours names the game, as the Linux and macOS
  # windows do (UGoldDpad there: 227k leaves them untitled)
  [[ $p == windows* ]] && { mkdir -p "$st/SystemLocalized/int"
    printf '\xef\xbb\xbf[General]\r\nStart="Unreal Gold (Starting)"\r\nExit="Unreal Gold (Exiting)"\r\nRun="Unreal Gold"\r\nProduct="Unreal Gold"\r\n' > "$st/SystemLocalized/int/Unreal.int"; }
  # --- the materials tools
  t="$st/UGoldMaterials-Tools"
  if [[ $p == windows-* ]]; then
    [[ -d "$wintools/python" ]] || { echo "missing $wintools: run without --no-build" >&2; exit 1; }
    cp -a "$wintools" "$t"
  else
    mkdir -p "$t/tools/shims" "$t/src/materials" "$t/src/scripts"
    for f in gen_materials.py make_materials.py ucc227.py; do cp "$GAME_FOLDER/tools/$f" "$t/tools/"; done
    for f in material_maps.py bcn.py uepkg.py uepkg_assets.py; do cp "$repo/tools/$f" "$t/tools/"; done
    cp "$repo/tools/shims/ue227_nodeid.cpp" "$t/tools/shims/"
    cp "$GAME_FOLDER/src/materials/ugold-materials.txt" "$GAME_FOLDER/src/materials/ugold-features.json" "$t/src/materials/"
    cp -r "$GAME_FOLDER/src/scripts/UGoldMaterials" "$t/src/scripts/"
    cp "$GAME_FOLDER/src/desktop/linux/make-materials.sh" "$t/"; chmod 755 "$t/make-materials.sh"
    sed "s/@VERSION@/$TOOLS_VERSION/" "$GAME_FOLDER/src/desktop/linux/UGoldMaterials-Tools-README.txt" > "$t/README.txt"
    cp "$repo/LICENSE" "$t/LICENSE.txt"
  fi
  # --- Linux: the software renderer, its source, the launcher, the setup's patch tool
  if [[ $p == linux-* ]]; then
    so="$repo/build/softdrv227/$(linux_build "$p")/SoftDrv.so"
    [[ -f "$so" ]] || { echo "missing $so: run without --no-build" >&2; exit 1; }
    cp "$so" "$st/$bindir/SoftDrv.so"
    dpad="$repo/build/unreal/UGoldDpad/$(linux_build "$p")/UGoldDpad.so"; [[ -f "$dpad" ]] || { echo "missing $dpad: run without --no-build" >&2; exit 1; }
    cp "$dpad" "$st/$bindir/UGoldDpad.so"
    rst="$repo/build/unreal/UGoldRestart/$(linux_build "$p")/UGoldRestart.so"; [[ -f "$rst" ]] || { echo "missing $rst: run without --no-build" >&2; exit 1; }
    cp "$rst" "$st/$bindir/UGoldRestart.so"
    # our modules may not need a newer glibc than 227k's engine (checked against the engine of the patch in third_party; the player gets it by download)
    need="$(glibc_max "$st/$bindir/SoftDrv.so")"; limit="$(glibc_max "$lnx/$bindir/Core.so")"
    if [[ "$(printf '%s\n%s\n' "$need" "$limit" | sort -V | tail -1)" != "$limit" ]] || readelf -d "$st/$bindir/SoftDrv.so" | grep -q 'libstdc++'; then
      echo "SoftDrv.so needs glibc $need (engine: $limit) or libstdc++: build it with the release sysroot" >&2; exit 1
    fi
    readelf -h "$st/$bindir/SoftDrv.so" | grep -q "$(readelf -h "$lnx/$bindir/Core.so" | grep Machine)" || { echo "SoftDrv.so is not for $p" >&2; exit 1; }
    cp "$GAME_FOLDER/src/desktop/linux/UnrealGold.sh" "$st/"; chmod 755 "$st/UnrealGold.sh"
    mkdir -p "$st/tools"; install -m 755 "$repo/scripts/drop-opengl.sh" "$st/tools/"
  fi
  # --- windows-x64: the software renderer too, in place of 227k's SoftDrv.dll, which draws no menu text there (windows-x86 keeps 227k's)
  if [[ $p == windows-x64 ]]; then
    dll="$repo/build/softdrv227/windows-x64/SoftDrv.dll"; [[ -f "$dll" ]] || { echo "missing $dll: run without --no-build" >&2; exit 1; }
    cp "$dll" "$st/$bindir/SoftDrv.dll"
  fi
  if [[ $p == linux-* || $p == windows-x64 ]]; then                  # its license: the source with every copy
    rm -rf "$work/softdrv-source"; "$repo/scripts/softdrv-source.sh" "$work/softdrv-source/Unreal-SoftDrv" >/dev/null
    ( cd "$work/softdrv-source" && TZ=UTC find Unreal-SoftDrv -exec touch -h -d "2026-01-01 00:00" {} + && zip -X -q -r "$st/SoftDrv-source.zip" Unreal-SoftDrv )
  fi
  # --- read-me and licenses
  readme "$p" "$top/README.txt"
  if [[ $p == windows* ]]; then sed 's/$/\r/' "$repo/LICENSE" > "$st/UnrealGold-LICENSE.txt"; else cp "$repo/LICENSE" "$st/UnrealGold-LICENSE.txt"; fi
  cp "$tp/sdk/LICENSE.md" "$st/OldUnreal-LICENSE.md"
  "$repo/scripts/check-no-oldunreal.sh" "$st"
  "$repo/scripts/check-no-build-paths.sh" "$st"
  zip="$rel/UnrealGold-$tag-$p.zip"; rm -f "$zip"
  if [[ $p == linux-* ]]; then
    "$repo/scripts/make-linux-package.sh" --game unreal --arch "$(case $p in linux-x64) echo amd64 ;; linux-arm64) echo arm64 ;; *) echo x86 ;; esac)" --payload "$st" \
      --top UnrealGold --start UnrealGold.sh --desktop "Unreal Gold.desktop" --id "$tag $commit" --out "$zip" --readme "$top/README.txt" --extra "$GAME_FOLDER/recomplauncher.json"
    # Linux: the same as an AppImage (build/release/UnrealGold-<tag>-<platform>.AppImage)
    "$repo/scripts/make-appimage.sh" "$zip" | sed 1d
  else
    winlauncher "$p" "$top/Unreal Gold.exe"
    mkdir -p "$top/UnrealGold"; mv "$st" "$top/UnrealGold/payload"; mv "$top/Unreal Gold.exe" "$top/README.txt" "$top/UnrealGold/"
    cp "$GAME_FOLDER/recomplauncher.json" "$top/UnrealGold/"
    ( cd "$top" && zip -X -y -q -r -9 "$zip" UnrealGold )
    echo "$(basename "$zip"): $(du -h "$zip" | cut -f1)"
  fi
  rm -rf "$top"
done
