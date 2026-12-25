#!/usr/bin/env bash
# Unreal Gold materials (normal maps and reflections on the level textures and mesh skins), made from the player's own install:
#   scripts/build-materials.sh [--no-generate] [--only <texture package>] [--script-only] [--install <Unreal folder>]...
#   UNREAL_DIR=<install> (default ~/Games/UnrealGold)
# The work is tools/make_materials.py (Linux and Windows; on Windows the tools zip from package-materials-windows.sh runs
# it): generate the normal maps (gen_materials.py) -> build/unreal/materials/NabNrm_<package>, compile them and UGoldMaterials with the
# install's own 227 ucc (a copy of its folder: the install is only read) -> build/unreal/materials/System. The NabNrm packages hold
# data derived from the game's textures: for the player's own use, never committed or published.
# --script-only: UGoldMaterials alone (what scripts/package-materials.sh ships).
# --install copies the packages into <Unreal folder>/System (227 on Linux or Windows; same files on Android, in its System folder).
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
installs=(); args=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --install) [[ -d "${2:-}/System" ]] || { echo "--install: no System folder in '${2:-}'" >&2; exit 2; }; installs+=("$2"); shift 2 ;;
    --no-generate|--script-only) args+=("$1"); shift ;;
    --only) args+=(--only "$2"); shift 2 ;;
    *) echo "usage: $0 [--no-generate] [--only <texture package>] [--script-only] [--install <Unreal folder>]..." >&2; exit 2 ;;
  esac
done
ug="${UNREAL_DIR:-$HOME/Games/UnrealGold}"
out="$repo/build/unreal/materials"
python3 -I "$GAME_FOLDER/tools/make_materials.py" --game "$ug" --out "$out" "${args[@]}"
for d in "${installs[@]}"; do cp "$out/System/"*.u "$out/System/"*.int "$d/System/"; echo "installed into $d/System"; done
