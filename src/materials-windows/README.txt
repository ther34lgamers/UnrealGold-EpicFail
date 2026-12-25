UGoldMaterials tools @VERSION@ for Windows: the normal maps for Unreal Gold's materials
======================================================================================

The generator for the UGoldMaterials mod's normal maps: relief and reflections on Unreal's textures, creatures, weapons and so on. The maps are computed from YOUR OWN copy of the original's textures, so nobody can hand them out; this makes them on your PC. Nothing to install: Python and its libraries come along in the python folder. By the real gamers.

You need
--------
- Windows 10 or 11, 64-bit.
- Unreal Gold with OldUnreal's 227 patch (227k or newer) on this PC, the folder with System, Maps and Textures.
- About 300 MB free next to this folder, and a few minutes.

Making them
-----------
1. Unpack this archive anywhere (or into your Unreal Gold folder).
2. Double-click "Make materials.bat" and give it your Unreal Gold folder when asked (or drop the folder onto the .bat). It reads the textures, makes the normal maps and compiles them with the game's UCC, from a copy of its System folder; the game itself is only read.
3. The result lands in Output\System: NabNrm_*.u and NabNrm_*.int (24 packages, about 120 MB), plus UGoldMaterials.u and .int.
   - Unreal Gold on this PC: answer Y and they're copied into the game's System folder.
   - The Android app: copy Output\System's files into the System folder of the app's data folder (/sdcard/UnrealGold/System by default).
Then switch them on in the game: Mod > Materials.

After an update
---------------
When a new version of the tools or the game says so, run it again and copy the files again.

Keep them to yourself
---------------------
The NabNrm files are made from the original's textures: for your own use, don't share them.

Licences
--------
The tools (tools, src): LICENSE.txt (noncommercial, attribution). Python (python\LICENSE.txt), NumPy, SciPy and Pillow (python\Lib\site-packages\*.dist-info) under their own licenses.
