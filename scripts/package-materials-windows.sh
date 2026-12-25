#!/usr/bin/env bash
# The UGoldMaterials tools for Windows: the normal-map generator (tools/make_materials.py) with its own Python, so players
# without Linux can make the NabNrm packages from their Unreal Gold 227 for Windows (and copy them to the Android app).
#   scripts/package-materials-windows.sh <version>      -> build/release/UGoldMaterials-Tools-<version>-windows.zip
# Contents: Make materials.bat, README.txt, LICENSE.txt, tools/ (the generator), src/materials (the material list), src/scripts/
# UGoldMaterials (the mod, compiled by the player's own ucc), python/ (python.org's embeddable Python 3.14.4 for amd64 with the
# win_amd64 wheels of NumPy 2.3.5, SciPy 1.16.3 and Pillow 12.1.1 unpacked into Lib\site-packages: the versions the Linux build
# uses). Downloads go to build/dl/materials-windows and are checked against the sha256 sums below (the wheels' against PyPI's).
# Tested under Wine with a Windows 227 install (docs/MATERIALS.md, "Windows").
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"
ver="${1:?usage: $0 <version, e.g. v0.3.0>}"
dl="$repo/build/dl/materials-windows"; mkdir -p "$dl"
deps=(
  "https://www.python.org/ftp/python/3.14.4/python-3.14.4-embed-amd64.zip cda80a9b1e75c0f1b4f9872ca1b417f0d19bce32facc811aea9180e70fad5fb9"
  "https://files.pythonhosted.org/packages/cp314/n/numpy/numpy-2.3.5-cp314-cp314-win_amd64.whl e6a0bc88393d65807d751a614207b7129a310ca4fe76a74e5c7da5fa5671417e"
  "https://files.pythonhosted.org/packages/cp314/s/scipy/scipy-1.16.3-cp314-cp314-win_amd64.whl e5d42a9472e7579e473879a1990327830493a7047506d58d73fc429b84c1d49d"
  "https://files.pythonhosted.org/packages/cp314/p/pillow/pillow-12.1.1-cp314-cp314-win_amd64.whl 50480dcd74fa63b8e78235957d302d98d98d82ccbfac4c7e12108ba9ecbdba15"
)
for d in "${deps[@]}"; do
  read -r url sum <<< "$d"; f="$dl/$(basename "$url")"
  if [[ ! -f "$f" ]]; then curl -sSfL -o "$f.part" "$url"; mv "$f.part" "$f"; fi
  echo "$sum  $f" | sha256sum -c --quiet - || { echo "checksum mismatch: $f (delete it and run again)" >&2; exit 1; }
done
name="UGoldMaterials-Tools-$ver-windows"; stage="$repo/build/unreal/materials-windows/$name"
rm -rf "$stage"; mkdir -p "$stage/python" "$stage/tools" "$stage/src/materials" "$stage/src/scripts" "$repo/build/release"
( cd "$stage/python" && unzip -q "$dl/python-3.14.4-embed-amd64.zip" )
sp="$stage/python/Lib/site-packages"; mkdir -p "$sp"
for w in "$dl"/*.whl; do ( cd "$sp" && unzip -q -o "$w" ); done
pth=$(ls "$stage/python"/python*._pth); printf 'python314.zip\r\n.\r\nLib\\site-packages\r\n' > "$pth"
for t in gen_materials.py make_materials.py ucc227.py; do cp "$GAME_FOLDER/tools/$t" "$stage/tools/"; done
for t in material_maps.py bcn.py uepkg.py uepkg_assets.py; do cp "$repo/tools/$t" "$stage/tools/"; done
cp "$GAME_FOLDER/src/materials/ugold-materials.txt" "$GAME_FOLDER/src/materials/ugold-features.json" "$stage/src/materials/"
cp -r "$GAME_FOLDER/src/scripts/UGoldMaterials" "$stage/src/scripts/"
cp "$GAME_FOLDER/src/materials-windows/Make materials.bat" "$stage/"
sed "s/@VERSION@/$ver/" "$GAME_FOLDER/src/materials-windows/README.txt" | sed 's/$/\r/' > "$stage/README.txt"
sed 's/$/\r/' "$repo/LICENSE" > "$stage/LICENSE.txt"
zip="$repo/build/release/$name.zip"; rm -f "$zip"
( cd "$(dirname "$stage")" && TZ=UTC find "$name" -exec touch -h -d "2026-01-01 00:00" {} + && zip -X -D -q -r -9 "$zip" "$name" )
echo "$zip: $(du -h "$zip" | cut -f1), $(unzip -l "$zip" | tail -1 | awk '{print $2}') files"
