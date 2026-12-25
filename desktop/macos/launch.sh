#!/bin/bash
# Unreal Gold (OldUnreal 227k) on macOS: the app's start script (Contents/Resources/launch.sh, run by the app's launcher stub
# tools/macos/launcher.c), packaged by scripts/package-macos.sh.
#
# The engine keeps the player's settings, saves and data in ~/Library/Application Support/UGold (the app's executables are
# patched to that name by package-macos.sh: OldUnreal's own app keeps "Unreal", and its settings would name renderers and mods
# that app does not have). The game's files come from the player's own Unreal Gold (Maps with UPak, Music, Sounds, Textures;
# CD, GOG or Steam, copied from a PC): remembered from an earlier start, found beside the app (a folder named UnrealGold), taken
# from OldUnreal's app's folder (~/Library/Application Support/Unreal, when the files were copied there), or asked for. They are
# linked into the folder above, never copied or changed; where the app has a file of the same name (227's newer maps and
# textures) the app's is kept. A player who copied the files into UGold by hand is not asked anything.
#
#   open "Unreal Gold.app" --args --choose-game-dir     forget the remembered folder and ask again
# Every other argument goes to the engine. The gamepad (UGoldDpad.dylib, src/native/UGoldDpad: every pad in the layout
# UGoldPad knows, its D-pad, a pad switched on later) is inserted into the engine, and joystick input is turned on; 227k's own restart (Preferences > Video) keeps it, as it passes the environment on.
contents="$(cd "$(dirname "$0")/.." && pwd)"
appdir="$(dirname "$(dirname "$contents")")"   # the folder the app is in (the setup app, scripts/macos/ou-setup.sh, names its own: --app-dir)
. "$contents/Resources/progress.sh"             # the first start's window (tools/macos/progress.sh)
engine="$contents/MacOS/Unreal"; res="$contents/Resources"
data="$HOME/Library/Application Support/UGold"; oldunreal="$HOME/Library/Application Support/Unreal"
stamp="$data/System/MacGameFolder.txt"

say() {
  [[ -n "${UEM_TEST_INSERT:-}" ]] && { echo "dialog: ${1:-choose folder}" >&2; return 1; }   # (tests: no dialogs on the screen)
  osascript - "$1" >/dev/null 2>&1 <<'EOF' || echo "$1" >&2
on run argv
  display dialog (item 1 of argv) buttons {"OK"} default button 1 with title "Unreal Gold" with icon caution
end run
EOF
}
# ask_choose <text>: true when the player wants to choose a folder
ask_choose() {
  [[ -n "${UEM_TEST_INSERT:-}" ]] && { echo "dialog: ${1:-choose folder}" >&2; return 1; }   # (tests: no dialogs on the screen)
  osascript - "$1" >/dev/null 2>&1 <<'EOF'
on run argv
  display dialog (item 1 of argv) buttons {"Quit", "Choose Folder…"} default button 2 cancel button 1 with title "Unreal Gold"
end run
EOF
}
choose_folder() {
  [[ -n "${UEM_TEST_INSERT:-}" ]] && { echo "dialog: ${1:-choose folder}" >&2; return 1; }   # (tests: no dialogs on the screen)
  osascript -e 'POSIX path of (choose folder with prompt "Choose your Unreal Gold folder (the one with Maps, Music, Sounds and Textures)")' 2>/dev/null
}
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
# ci <dir> <name>: every entry of <dir> named <name> in any case
ci() {
  local want e; want="$(lower "$2")"
  for e in "$1"/*; do [[ -e "$e" && "$(lower "$(basename "$e")")" == "$want" ]] && printf '%s\n' "$e"; done
}
# valid <dir>: an Unreal Gold folder: Maps with Vortex2.unr, Sounds with AmbAncient.uax, Music, Textures
valid() {
  local d="${1%/}" m s
  [[ -d "$d" && -n "$(ci "$d" music)" && -n "$(ci "$d" textures)" ]] || return 1
  m="$(ci "$d" maps | head -1)"; s="$(ci "$d" sounds | head -1)"
  [[ -n "$m" && -n "$s" && -n "$(ci "$m" vortex2.unr)" && -n "$(ci "$s" ambancient.uax)" ]]
}

choose=0; args=()
for a in "$@"; do
  case "$a" in
    --choose-game-dir) choose=1 ;;
    --app-dir=*) appdir="${a#--app-dir=}" ;;
    -psn_*) ;;                                     # (old Finder's process serial number)
    *) args+=("$a") ;;
  esac
done
mkdir -p "$data/System" "$data/Maps/UPak" "$data/Textures" "$data/Sounds" "$data/Music" || { say "Cannot create $data."; exit 1; }

# ---- the player's game folder
gamedir=""
[[ $choose == 0 && -f "$stamp" ]] && gamedir="$(head -1 "$stamp")"
if [[ -n "$gamedir" ]] && ! valid "$gamedir"; then gamedir=""; fi
manual=0
if [[ -z "$gamedir" && $choose == 0 ]]; then
  # files copied in by hand: sounds there that are not our links
  [[ -n "$(find "$data/Sounds" -maxdepth 1 -type f -iname '*.uax' 2>/dev/null | head -1)" ]] && manual=1
  if [[ $manual == 0 ]]; then
    beside="$appdir/UnrealGold"
    if valid "$beside"; then gamedir="$beside"; elif valid "$oldunreal"; then gamedir="$oldunreal"; fi
  fi
fi
if [[ -z "$gamedir" && $manual == 0 ]]; then
  ask_choose "This app needs your own Unreal Gold (it has no game files).

Choose the folder it is in: the one with Maps, Music, Sounds and Textures (from the CDs, GOG or Steam, copied from a PC).

Or put that folder beside this app, named UnrealGold." || exit 1
  while :; do
    pick="$(choose_folder)" || exit 1
    pick="${pick%/}"
    valid "$pick" && { gamedir="$pick"; break; }
    ask_choose "That folder has no Unreal Gold (Maps with Vortex2.unr, Sounds, Music, Textures). Choose another?" || exit 1
  done
fi

# ---- link its files (again when the folder or this app changed)
version="$(head -1 "$res/UGoldRelease.txt" 2>/dev/null)"
if [[ -n "$gamedir" && "$(cat "$stamp" 2>/dev/null)" != "$gamedir
$version" ]]; then
  prog 10 "Linking your game's files"
  for k in Textures Sounds Music Maps Maps/UPak; do find "$data/$k" -maxdepth 1 -type l -delete 2>/dev/null; done
  # link_dir <source folder> <target folder> <the app's folder of that kind> <extension>: the first file of a name wins
  link_dir() {
    local src="$1" dst="$2" app="$3" ext="$4" f b
    for f in "$src"/*; do
      [[ -f "$f" ]] || continue
      b="$(basename "$f")"
      [[ "$(lower "$b")" == *."$ext" ]] || continue
      [[ -n "$(ci "$app" "$b")" ]] && continue                     # 227's newer file in the app
      [[ -e "$dst/$b" || -L "$dst/$b" ]] || ln -s "$f" "$dst/$b"
    done
  }
  while IFS= read -r d; do link_dir "$d" "$data/Textures" "$res/Textures" utx; done < <(ci "$gamedir" textures)
  while IFS= read -r d; do link_dir "$d" "$data/Sounds" "$res/Sounds" uax; done < <(ci "$gamedir" sounds)
  while IFS= read -r d; do link_dir "$d" "$data/Music" "$res/Music" umx; done < <(ci "$gamedir" music)
  while IFS= read -r d; do
    link_dir "$d" "$data/Maps" "$res/Maps" unr
    while IFS= read -r u; do link_dir "$u" "$data/Maps/UPak" "$res/Maps/UPak" unr; done < <(ci "$d" upak)
  done < <(ci "$gamedir" maps)
  printf '%s\n%s\n' "$gamedir" "$version" > "$stamp"
fi

# ---- settings. The engine makes UnrealOSX.ini from the app's DefaultOSX.ini (UTF-16) at the first start and writes it back as plain
# text; this makes it the same way first, so the lines below count from the first start. Either encoding is kept.
#   the gamepad: 227k reads a joystick only with [SDLDrv.SDLClient] UseJoystick=True (its own default is False)
#   the larger textures: a folder HDTextures beside the game files (docs/HD_TEXTURES.md; the full packages of
#   scripts/make-full-packages.sh have one) is linked in and named first in Paths, last in LangPaths, as the Linux launcher does;
#   taken out again when the folder is gone
ini="$data/System/UnrealOSX.ini"
[[ -f "$ini" ]] || cp "$res/System/DefaultOSX.ini" "$ini" 2>/dev/null
hd=0; hddir="$(ci "${gamedir:-/nonexistent}" hdtextures | head -1)"
if [[ -n "$hddir" ]] && ls "$hddir"/*.utx >/dev/null 2>&1; then
  hd=1; [[ -d "$data/HDTextures" && ! -L "$data/HDTextures" ]] || ln -sfn "$hddir" "$data/HDTextures"
elif [[ -L "$data/HDTextures" ]]; then rm -f "$data/HDTextures"; fi
if [[ -f "$ini" ]] && tmp="$(mktemp)"; then
  bom=0; [[ "$(head -c 2 "$ini" | od -An -tx1 | tr -d ' \n')" == fffe ]] && bom=1
  { if (( bom )); then iconv -f UTF-16 -t UTF-8 "$ini"; else cat "$ini"; fi; } | awk -v hd=$hd '
    { cr = ""; if (sub(/\r$/, "")) cr = "\r" }
    /^\[/ { s = tolower($0) }
    s == "[sdldrv.sdlclient]" && /^UseJoystick=/ { next }
    { t = $0; gsub(/\\/, "/", t); if (index(t, "../HDTextures/")) next }
    { L[++n] = $0; C[n] = cr; if (!eol) eol = cr }
    s == "[sdldrv.sdlclient]" && /^\[/ { L[++n] = "UseJoystick=True"; C[n] = cr; sdl = 1 }
    { lo = tolower($0); if (!first && lo ~ /^paths=/) first = n; if (lo ~ /^langpaths=/) last = n }
    END {
      for (i = 1; i <= n; i++) {
        if (hd && i == first) { print "Paths=../HDTextures/*.u" C[i]; print "Paths=../HDTextures/*.utx" C[i] }
        print L[i] C[i]
        if (hd && i == last) print "LangPaths=../HDTextures/*.<lang>" C[i]
      }
      if (!sdl) printf "%s[SDLDrv.SDLClient]%sUseJoystick=True%s", eol "\n", eol "\n", eol "\n"
    }' > "$tmp.u"
  if (( bom )); then { printf '\xff\xfe'; iconv -f UTF-8 -t UTF-16LE "$tmp.u"; } > "$tmp"; else cat "$tmp.u" > "$tmp"; fi
  [[ -s "$tmp" ]] && ! cmp -s "$tmp" "$ini" && cat "$tmp" > "$ini"
  rm -f "$tmp" "$tmp.u"
fi

insert="$contents/MacOS/UGoldDpad.dylib"
[[ -n "${UEM_TEST_INSERT:-}" ]] && insert="$insert:$UEM_TEST_INSERT"   # (tests: /bin/bash drops DYLD_ variables)
export DYLD_INSERT_LIBRARIES="$insert" UGOLD_WINDOW_TITLE="Unreal Gold"   # (UGoldDpad: the D-pad and the window title)
prog_done
exec "$engine" "${args[@]}"
