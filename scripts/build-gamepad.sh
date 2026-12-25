#!/usr/bin/env bash
# UGoldPad, the Gamepad menu (Mod > Gamepad: stick sensitivity, dead zones, response curve, turn boost, console-style aim assist;
# src/scripts/UGoldPad), compiled with the install's 227 ucc (Linux amd64) into build/unreal/UGoldPad:
#   UGoldPad.u, UGoldPad.int     UnrealScript only, so the same two files serve Linux, Windows and Android
# and then UGoldMenus (Mod > Menu Style: the classic menus, their size and their ENHANCEMENTS pages) into build/unreal/UGoldMenus; it
# needs UGoldPad.u beside it. Both, unless PKG names one package.
#   scripts/build-gamepad.sh [--install <Unreal folder>]...      UNREAL_DIR=<install> (default ~/Games/UnrealGold)
# --install copies them into <Unreal folder>/System (a 227 install on Linux or Windows; Paths=../System/*.u loads them there).
# The Android app carries them as assets (tools/android_payload.py) and puts them in its engine folders.
# The install is only read: ucc runs from a copy of its System64 in build/unreal/ugoldpad-make.
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
installs=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --install) [[ -d "${2:-}/System" ]] || { echo "--install: no System folder in '${2:-}'" >&2; exit 2; }; installs+=("$2"); shift 2 ;;
    *) echo "usage: $0 [--install <Unreal folder>]..." >&2; exit 2 ;;
  esac
done
ug="${UNREAL_DIR:-$HOME/Games/UnrealGold}"; pkg="${PKG:-UGoldPad}"      # PKG=UGoldMenus: the classic menus
[[ -x "$ug/System64/ucc-bin-amd64" && -f "$ug/System/UnrealShare.u" ]] || { echo "no Unreal 227 install at $ug (set UNREAL_DIR)" >&2; exit 2; }
work="$repo/build/unreal/${pkg,,}-make"; out="$repo/build/unreal/$pkg"
rm -rf "$work"; mkdir -p "$work/home" "$out" "$repo/build/tools"
cp -a "$ug/System64" "$work/System64"
for d in System SystemLocalized Maps Textures Sounds Music Meshes; do [[ -e "$ug/$d" ]] && ln -s "$ug/$d" "$work/$d"; done
cp -r "$GAME_FOLDER/src/scripts/$pkg" "$work/$pkg"
# 227's ucc make looks for the packages it builds on next to itself; the new package goes last in EditPackages
for f in "$ug/System"/*.u; do   # (not an installed $pkg.u: ucc make would keep it instead of building)
  [[ -e "$work/System64/$(basename "$f")" || "$(basename "$f")" == "$pkg.u" ]] || ln -s "$f" "$work/System64/"; done
# the packages of ours it builds on, as built here (UGoldMenus: UGoldPad)
deps=(); [[ "$pkg" == UGoldMenus ]] && deps=(UGoldPad)
for d in "${deps[@]}"; do
  [[ -f "$repo/build/unreal/$d/$d.u" ]] || { echo "build $d first (PKG=$d scripts/build-gamepad.sh)" >&2; exit 2; }
  rm -f "$work/System64/$d.u"; cp "$repo/build/unreal/$d/$d.u" "$work/System64/"
done
ini="$work/System64/Make.ini"; cp "$ug/System64/DefaultLinux.ini" "$ini"
python3 -I - "$ini" "${deps[@]}" "$pkg" <<'PYEOF'
import sys
p = sys.argv[1]; lines = open(p, encoding="latin-1").read().split("\n")
last = max(i for i, l in enumerate(lines) if l.startswith("EditPackages="))
lines[last + 1:last + 1] = ["EditPackages=" + k for k in sys.argv[2:]]
open(p, "w", encoding="latin-1").write("\n".join(lines))
PYEOF
cp "$ug/System64/DefUser.ini" "$work/System64/MakeUser.ini"
# a fixed UUID node for ucc's package GUIDs (tools/shims/ue227_nodeid.cpp: 227's own lookup crashed now and then)
shim="$repo/build/tools/ue227_nodeid.so"; g++ -shared -fPIC -O2 "$repo/tools/shims/ue227_nodeid.cpp" -o "$shim"
log="$work/make.log"; : > "$log"
for try in 1 2 3; do      # (retried: 227's ucc has crashed while saving)
  ( cd "$work/System64" && HOME="$work/home" LD_PRELOAD="$shim" ./ucc-bin-amd64 make ini=Make.ini userini=MakeUser.ini -silent >> "$log" 2>&1 ) || true
  [[ -f "$work/System64/$pkg.u" ]] && break
  grep -q "Compilation failed" "$log" && break
done
[[ -f "$work/System64/$pkg.u" ]] || { echo "$pkg did not compile: $log" >&2; tr '\r' '\n' < "$log" | grep -E "\.uc\([0-9]+\)" | sed 's/^ *//' >&2; exit 1; }
tr '\r' '\n' < "$log" | grep -E "\.uc\([0-9]+\)" | sed 's/^ *//' || true      # warnings
cp "$work/System64/$pkg.u" "$out/$pkg.u"; cp "$GAME_FOLDER/src/scripts/$pkg/$pkg.int" "$out/$pkg.int"
echo "$pkg: $out ($(stat -c %s "$out/$pkg.u") bytes)"
for d in "${installs[@]}"; do cp "$out/$pkg.u" "$out/$pkg.int" "$d/System/"; echo "installed into $d/System"; done
# the classic menus go with it (they build on UGoldPad)
if [[ -z "${PKG:-}" ]]; then args=(); for d in "${installs[@]}"; do args+=(--install "$d"); done; PKG=UGoldMenus "${BASH_SOURCE[0]}" "${args[@]}"; fi
