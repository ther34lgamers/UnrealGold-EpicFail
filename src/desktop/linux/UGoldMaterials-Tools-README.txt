UGoldMaterials tools @VERSION@ for Linux: the normal maps for Unreal Gold's materials
====================================================================================

The generator for the UGoldMaterials mod's normal maps: relief and reflections on Unreal's textures, creatures, weapons and so on. The maps are computed from YOUR OWN copy of the original's textures, so nobody can hand them out; this makes them on your PC, with the game's 227 ucc (from a copy of its engine folder; the game itself is only read). By the real gamers.

You need
--------
- python3 with NumPy, SciPy and Pillow:
    Debian/Ubuntu: sudo apt install python3-numpy python3-scipy python3-pil
    Fedora:        sudo dnf install python3-numpy python3-scipy python3-pillow
    Arch:          sudo pacman -S python-numpy python-scipy python-pillow
- About 300 MB free next to this folder, and a few minutes.

Making them
-----------
In a terminal, in this folder: ./make-materials.sh
Inside the game folder it finds the game by itself; anywhere else, give it the folder: ./make-materials.sh <your Unreal Gold folder>. Answer y to copy the result into the game's System folder, then switch it on in the game under Mod > Materials. The result also stays in Output/System (NabNrm_*.u and .int, UGoldMaterials.u and .int); for the Android app, copy those into the System folder of its data folder.

Keep them to yourself
---------------------
The NabNrm files are made from the original's textures: for your own use, don't share them.

Licence: LICENSE.txt (noncommercial, attribution).
