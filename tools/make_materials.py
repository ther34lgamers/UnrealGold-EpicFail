#!/usr/bin/env python3
"""Unreal Gold materials, made from the player's own install with its own 227 ucc, on Linux or Windows:

  make_materials.py --game <Unreal folder> [--out DIR] [--install] [--no-generate] [--only <texture package>] [--script-only]

1. gen_materials.py generate: each level texture's material (mesh skins: from the list only; their images come from the install's
   ucc batchexport) -> normal maps and reflection values -> <out>/NabNrm_<package> (package sources; --no-generate keeps the last).
2. compiles each NabNrm_<package> and UGoldMaterials (Mod > Materials: gives the textures their normal maps every map) with the
   install's ucc (ucc227.Sandbox: a copy of its folder; the install is only read), one package per ucc run
   -> <out>/System: NabNrm_*.u + .int, UGoldMaterials.u + .int. The NabNrm packages hold data derived from the game's textures: for
   the player's own use, never to be published.
--install also copies them into <Unreal folder>/System (227 on Linux or Windows). For Android: copy <out>/System's files into the
device's data folder's System folder (/sdcard/UnrealGold/System by default).
--script-only: UGoldMaterials alone (what scripts/package-materials.sh ships).
Default --out: build/unreal/materials (in the repository; in the Windows tools zip, the folder the tools were unpacked to).
"""
import argparse, os, shutil, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); GAME_FOLDER = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import ucc227
import gen_materials as gm


def compile_packages(game, src, out, pkgs, log):
    """Compile pkgs (folders under src, UGoldMaterials from the repository's scripts) one per ucc run into out."""
    work = os.path.join(os.path.dirname(os.path.abspath(out)), "make")
    S = ucc227.Sandbox(game, work); os.makedirs(out, exist_ok=True)
    for pkg in pkgs:                             # copies installed by an earlier run: ucc make would keep them instead of building
        for ext in (".u", ".int"):
            if os.path.exists(os.path.join(S.dir, pkg + ext)): os.remove(os.path.join(S.dir, pkg + ext))
    with open(log, "w", encoding="utf-8") as L:
        for pkg in pkgs:
            psrc = os.path.join(GAME_FOLDER, "src", "scripts", pkg) if pkg == "UGoldMaterials" else os.path.join(src, pkg)
            shutil.copytree(psrc, os.path.join(S.work, pkg))
            # one new package per ucc run: 227's ucc re-parses the base classes for a second one and crashes on their #exec imports
            S.edit_packages = [pkg]              # (the ones built before are found as files beside ucc)
            built = os.path.join(S.dir, pkg + ".u")
            for attempt in range(3):            # (retried: 227's ucc has crashed while saving)
                code, text = S.run(["make", "-silent"]); L.write(text); L.flush()
                if os.path.exists(built) or "Compilation failed" in text: break
            if not os.path.exists(built):
                lines = [l.strip() for l in open(log, encoding="utf-8").read().replace("\r", "\n").split("\n") if ".uc(" in l or "Error" in l]
                sys.exit(f"{pkg} did not compile (log: {log})\n" + "\n".join(lines[-20:]))
            size = os.path.getsize(built)
            if pkg.startswith("NabNrm_"):              # no package refers to a NabNrm one: moved, and its sources' copy dropped (HD sets: GBs)
                shutil.move(built, os.path.join(out, pkg + ".u")); shutil.rmtree(os.path.join(S.work, pkg), ignore_errors=True)
            else: shutil.copy2(built, os.path.join(out, pkg + ".u"))       # (stays in the sandbox: later packages compile with it, as the game runs)
            shutil.copy2(os.path.join(psrc, pkg + ".int"), os.path.join(out, pkg + ".int"))
            print(f"{pkg}: {size} bytes", flush=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--game", default=gm.default_game(), help="the Unreal Gold folder with OldUnreal's 227 (it holds System, Maps, Textures)")
    ap.add_argument("--out", default=os.path.join(gm.root, "build", "unreal", "materials"))
    ap.add_argument("--install", action="store_true", help="also copy the packages into <game>/System")
    ap.add_argument("--no-generate", action="store_true"); ap.add_argument("--only"); ap.add_argument("--script-only", action="store_true")
    a = ap.parse_args()
    game = os.path.abspath(a.game)
    if not os.path.exists(os.path.join(game, "System", "UnrealShare.u")): sys.exit(f"no Unreal Gold at {game} (no System/UnrealShare.u); give its folder with --game")
    ucc227.find_ucc(game)                                                   # fail early without 227
    src = os.path.abspath(a.out); out = os.path.join(src, "System"); t0 = time.time()
    if not a.script_only and not a.no_generate:
        print("generating normal maps (a few minutes) ...", flush=True)
        gm.generate(game, src, (a.only + ".") if a.only else None)
    pkgs = ["UGoldMaterials"]
    if not a.script_only:
        pkgs += ["NabNrm_" + a.only] if a.only else sorted(d for d in os.listdir(src) if d.startswith("NabNrm_") and os.path.isdir(os.path.join(src, d)))
    print(f"compiling {len(pkgs)} packages with the game's ucc ...", flush=True)
    compile_packages(game, src, out, pkgs, os.path.join(src, "make.log"))
    size = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out))
    print(f"materials: {out} ({size / 1e6:.0f} MB, {time.time() - t0:.0f} s)")
    if a.install:
        dst = os.path.join(game, "System")
        for p in pkgs:
            for ext in (".u", ".int"): shutil.copy2(os.path.join(out, p + ext), os.path.join(dst, p + ext))
        print(f"installed into {dst}")


if __name__ == "__main__":
    main()
