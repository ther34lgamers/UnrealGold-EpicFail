Unreal Gold @VERSION@ for @PLATFORM_NAME@: OldUnreal's 227 engine with the Gamepad and Materials mods
=====================================================================================================

Unreal Gold (Unreal and Return to Na Pali) on OldUnreal's 227k_15 engine, with the same engine and add-ons as the Android app. By the real gamers.

There's no game data in here and none of OldUnreal's files. The maps, textures, sounds and music come from your own copy (CD, GOG or Steam), and the first start downloads OldUnreal's engine.

What's in it
------------
- OldUnreal's 227k_15 patch for @PLATFORM_NAME@ (engine, renderers, the updated game packages), downloaded at the first start.
- Mod > Gamepad (UGoldPad): stick sensitivity, dead zones, response curve, turn boost and console-style aim assist (single player and botmatch). It also swaps Options > Preferences > HUD for a page you can use without a keyboard.
- Mod > Menu Style (UGoldMenus): Escape opens either the UT-style menus or the original full-screen ones, at a size you pick (Auto keeps the original proportions on any screen). The original menus get an Enhancements page (menu style and size, the gamepad's settings and buttons, materials), and they work with a gamepad.
- Mod > Materials (UGoldMaterials @MOD_VERSION@): relief (normal maps) and reflections on the level textures and on the skins of creatures, weapons and pickups, drawn by 227's XOpenGL renderer. The maps are made on your PC from your own textures, with the tools in UGoldMaterials-Tools (below).
@LINUX_SOFTDRV@
Installing and the first start
------------------------------
@INSTALL@
@OPENGL_NOTE@
Starting
--------
@START@
The engine's first start shows 227's settings; Options > Preferences has the rest.

Gamepad
-------
Plug the pad in, switch on Options > Preferences > Input > Joystick, then set it up in Mod > Gamepad. Buttons are under Enhancements > Gamepad Buttons in the original menus ("Reset to defaults" gives a console-style layout: triggers fire, A jumps, B ducks), or under Options > Customize Controls. In the original menus the D-pad and left stick move, A picks, B goes back.

Materials
---------
@TOOLS_HOW@
It reads your textures, makes the normal maps (24 NabNrm_* packages, about 120 MB, a few minutes) and, if you say yes, copies them into the game's System folder. Then switch them on in Mod > Materials (with the XOpenGL renderer; "Bump lighting for XOpenGL" gives the maps' lights what bump mapping needs). The NabNrm files are made from the original's textures: keep them to yourself. Run the tools again when a release's notes say so.
The same files work in the Android app: copy them into the System folder of its data folder.

Not in the PC version
---------------------
The Android app's own GPU renderer (NabGpuDrv) and its touch controls. On a PC, 227's XOpenGL draws the same materials and mirrors; it's the reference NabGpuDrv gets checked against.
XOpenGLDrv is OldUnreal 227k's, built from its SDK source with one change (materials left out of mirrors). It stays under OldUnreal's and Epic's SDK terms (OldUnreal-LICENSE.md).

Licences
--------
UnrealGold-LICENSE.txt: the Gamepad and Materials mods and the tools (noncommercial, attribution).
OldUnreal-LICENSE.md: Unreal and OldUnreal's 227 patch (Epic Games' terms of service; the third-party parts).
@LINUX_LICENCE@