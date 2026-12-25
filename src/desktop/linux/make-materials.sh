#!/usr/bin/env bash
# Unreal Gold materials for Linux: makes the normal maps (NabNrm_*.u) for the Materials mod from your own Unreal Gold textures,
# with the game's own 227 ucc (from a copy of its folder: the game is only read).
#   ./make-materials.sh                       the game folder this tools folder sits in; asks before copying into its System
#   ./make-materials.sh <Unreal folder> [install|noinstall]
# Needs python3 with NumPy, SciPy and Pillow (Debian/Ubuntu: sudo apt install python3-numpy python3-scipy python3-pil).
set -uo pipefail
here="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
game="${1:-}"; mode="${2:-}"
[[ -z "$game" && -f "$here/../System/UnrealShare.u" ]] && game="$here/.."
if [[ -z "$game" ]]; then read -r -p "Your Unreal Gold folder (the one with System, Maps and Textures): " game; fi
[[ -n "$game" ]] || exit 1
game="$(cd "$game" && pwd)" || exit 1
command -v python3 >/dev/null || { echo "python3 is needed (sudo apt install python3)" >&2; exit 1; }
if ! python3 -c 'import numpy, scipy, PIL' 2>/dev/null; then
  echo "python3 needs NumPy, SciPy and Pillow:" >&2
  echo "  Debian/Ubuntu: sudo apt install python3-numpy python3-scipy python3-pil" >&2
  echo "  Fedora:        sudo dnf install python3-numpy python3-scipy python3-pillow" >&2
  echo "  Arch:          sudo pacman -S python-numpy python-scipy python-pillow" >&2
  exit 1
fi
python3 -I "$here/tools/make_materials.py" --game "$game" --out "$here/Output" || { echo; echo "The materials were not made: see the message above." >&2; exit 1; }
echo; echo "Made: $here/Output/System (for the Android app: copy its files into the System folder of the app's data folder)."
case "$mode" in
  install) ans=y ;; noinstall) ans=n ;;
  *) read -r -p "Also copy them into $game/System (for Unreal Gold on this PC)? [y/N] " ans ;;
esac
if [[ "$ans" == [yY]* ]]; then cp -f "$here/Output/System/"* "$game/System/" && echo "Copied into $game/System. Switch them on in the game: Mod > Materials."; fi
