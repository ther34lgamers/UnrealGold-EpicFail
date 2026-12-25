UGoldMaterials @VERSION@: normal maps and reflections for Unreal Gold (227)
==========================================================================

Relief (normal maps) and reflections on Unreal's level textures and on the skins of its creatures, players, weapons, pickups and decorations: stone, wood, metal, rock, marble, glass, hide, plants and the rest each get their own. The mod adds Mod > Materials to the menu bar (on/off, relief strength for the GPU, software and XOpenGLDrvEX renderers, reflection strength, bump lighting for XOpenGL). By the real gamers.

Installing
----------
Drop this archive's System folder into your Unreal Gold folder (the one with Maps, Textures, Sounds and Music), merging it with the System folder already there. That's all, for:
  - the Android app: the data folder you picked on its setup screen, /sdcard/UnrealGold by default;
  - Unreal Gold with OldUnreal's 227 patch on Linux or Windows.

The normal maps
---------------
This archive holds only the mod. The normal maps are made from your own copy of the original's textures (they're never distributed), on a PC with Unreal Gold and OldUnreal's 227 patch:
  - Windows: UGoldMaterials-Tools-<version>-windows.zip from the Unreal Gold releases (also inside the Windows zips): unpack it, double-click "Make materials.bat", give it your Unreal Gold folder. Its read-me has the details.
  - Linux: UGoldMaterials-Tools/make-materials.sh in the Linux zips, or scripts/build-materials.sh in the Unreal Gold source repository (its MATERIALS.md says where the packages go).
Then copy the NabNrm_*.u and NabNrm_*.int files into the same System folder (on Android too). Without them the mod does nothing.

Renderers
---------
GPU (NabGpuDrv, the Android app's default): relief and reflections lit by the map's lights, on walls and meshes alike.
XOpenGL (227's own): its own bump mapping; the mod gives the map's lights the NormalLightRadius it needs ("Bump lighting for XOpenGL").
XOpenGLDrvEX, the XOpenGL in our Unreal Gold packages: relief and reflections the way NAB RePumped's XOpenGL draws them, with a relief strength.
Software renderers: no change.

Removing it
-----------
Delete System/UGoldMaterials.* (and System/NabNrm_*), or switch it off in Mod > Materials.

Licence: UGoldMaterials-LICENSE.txt (noncommercial, attribution).
