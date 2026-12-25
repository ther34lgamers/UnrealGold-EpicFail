#!/usr/bin/env bash
# The UGoldMaterials archive: the Materials mod (Mod > Materials) on its own, to drop into an Unreal Gold (227) data folder, for the
# Android port and for Linux/Windows installs alike. It holds no game data; the normal maps it hands out (NabNrm_*.u) are made from
# the player's own textures by scripts/build-materials.sh and go into the same System folder.
#   scripts/package-materials.sh <version>        -> build/release/UGoldMaterials-<version>.zip
# Layout: System/UGoldMaterials.u, System/UGoldMaterials.int, System/UGoldMaterials.txt (read me), System/UGoldMaterials-LICENSE.txt
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
ver="${1:?usage: $0 <version, e.g. v0.1.0>}"
"$GAME_FOLDER/scripts/build-materials.sh" --script-only
stage="$repo/build/unreal/materials-zip"; rm -rf "$stage"; mkdir -p "$stage/System" "$repo/build/release"
cp "$repo/build/unreal/materials/System/UGoldMaterials.u" "$repo/build/unreal/materials/System/UGoldMaterials.int" "$stage/System/"
sed "s/@VERSION@/$ver/" "$GAME_FOLDER/src/scripts/UGoldMaterials/README.txt" > "$stage/System/UGoldMaterials.txt"
cp "$repo/LICENSE" "$stage/System/UGoldMaterials-LICENSE.txt"
zip="$repo/build/release/UGoldMaterials-$ver.zip"; rm -f "$zip"
( cd "$stage" && TZ=UTC find System -type f -exec touch -d "2026-01-01 00:00" {} + && zip -X -D -q -r "$zip" System )
unzip -l "$zip"
