# Materials

"Materials" here means relief (normal maps) and reflections, drawn by the renderers on level textures and, where the port supports it, on the skins of characters, weapons and pickups. Every normal map is computed from the original's textures, so it can't ship with a release: you make them on your own computer, for your own use. **Don't commit them and don't share them**; they're derived from other people's art.

## How it works

`tools/gen_materials.py` reads the textures and sorts each one into a kind of material (fabric, metal, stone, plastic, painted, graphic and so on) from its colours and structure; the lists of textures and their kinds are in `src/materials/`. It then writes a normal map per texture, compressed as DXT5 (which both the 227 and 469 renderers read), plus the reflection values, and packs them into script packages the engine loads. `tools/material_maps.py` holds the recipes per kind, `tools/bcn.py` does the compression.

It needs python3 with NumPy, SciPy and Pillow:

```
sudo apt install python3-numpy python3-scipy python3-pil
```

## Making them

The Windows and Linux zips carry the generator, ready to run, in `UGoldMaterials-Tools`:

* **Windows:** double-click `UGoldMaterials-Tools\Make materials.bat` in the game's folder; Python comes with it. The same tools are also on the Releases page as `UGoldMaterials-Tools-<version>-windows.zip`.
* **Linux:** run `UGoldMaterials-Tools/make-materials.sh`. It asks for the game's folder if it isn't beside it, and asks before copying the result into its `System`.
* **From a clone of this repository:** `scripts/build-materials.sh --install "<your Unreal Gold folder>"` (the folder with `System`, `Maps` and `Textures`; `UNREAL_DIR` names it too). The packages go to `build/unreal/materials/System`, and with `--install` into `<folder>/System`.

A run takes a few minutes. It makes 24 `NabNrm_<package>.u` packages (about 120 MB) and the `UGoldMaterials` mod, and compiles them with the 227 `ucc` from a copy of your game's folder; the game itself is only read. `--only <texture package>` makes one package, `--no-generate` reuses the last images, `--script-only` makes just the mod.

## Installing them

* **Windows and Linux:** the `NabNrm_*.u` and `.int` files go into the game's `System` folder (in the 64-bit zips `System64` holds the engine, but the packages still belong in `System`). The tools above do it when you say yes.
* **macOS:** the app has the Mod > Materials page but not the generator (it needs 227's Linux `ucc`). Packages made on Linux or Windows should load from `~/Library/Application Support/UGold/System`; that hasn't been tested yet.
* **Android:** the same files go into `System` inside the app's data folder (`/sdcard/UnrealGold/System` by default).

Switch them on in the game under **Mod > Materials**; on the desktop that needs the XOpenGL renderer, and "Bump lighting for XOpenGL" gives the maps' lights what bump mapping needs. Run the generator again when a release's notes say so.
