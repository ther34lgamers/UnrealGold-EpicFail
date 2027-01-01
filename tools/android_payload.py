#!/usr/bin/env python3
"""Stage the Android app's own native files (arm64): every ELF becomes an extracted native library, listed in assets/ue-payload.txt:

    lib <packaged> <real name>    -> files/glibc/<real name>              glibc, libstdc++, libgcc... (the loader's --library-path)
    mod <packaged> <real name>    -> files/game/SystemARM64/<real name>   our render devices (symlinks)
    gconv <packaged> <real name>  -> files/gconv/<real name>              glibc charset converters (GCONV_PATH)

The APK carries none of OldUnreal's files: the app downloads OldUnreal's 227k patch for Linux at its first start (EngineSetup.java;
assets/oldunreal.txt is its pinned line of packaging/setup/oldunreal.manifest). What it carries: NabGpuDrv and AXOpenGLDrv
(scripts/build-gpudrv.sh, scripts/build-axopengl.sh 227 linux-arm64), the software renderer SoftDrv227 (PKG=SoftDrv227
PLATFORM=linux-arm64 scripts/build-softdrv.sh), whose license requires its source with every copy: assets/SoftDrv-source.zip
(scripts/softdrv-source.sh --tree), and the sysroot's libraries the engine needs beyond the ones in OldUnreal's download (found by
following the engine's dependencies in third_party/oldunreal-227k, scripts/fetch-deps.sh; none of those files is staged). The player
supplies the game data: an Unreal Gold folder.
Also staged: assets/engine (our script packages), assets/expected-data.txt (size and path of every data file the player's folder has to
bring, from UNREAL_DIR less what OldUnreal's patch brings: names and sizes only, no content) and the launcher icon (from the
install's Help/Unreal.ico into android/app/src/unreal-res, git-ignored like all game-derived files).
Run scripts/android-libs.sh first (patched glibc, shim, GPU executor).
  android_payload.py [--engine DIR] [--sysroot DIR]
"""
import argparse, os, re, shutil, subprocess, sys

GAME_FOLDER = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
root = os.path.dirname(os.path.dirname(GAME_FOLDER))                  # the shared part: two levels up in this repository (.) ...
if not (os.path.basename(os.path.dirname(GAME_FOLDER)) == "games" and os.path.exists(os.path.join(root, "tools/uepkg.py"))): root = GAME_FOLDER   # ... the root in the flat release repo
SKIP = {"OpenGLDrv.so", "XOpenGLDrv.so", "Editor.so"}                    # GL devices cannot run in the glibc process; no editor (EngineSetup.java leaves them out too)
OWN = {"libc.so.6", "libm.so.6", "ld-linux-aarch64.so.1", "ld-linux-x86-64.so.2"}                # patched copies from android-libs.sh
DATA_DIRS = ("Maps", "Textures", "Sounds", "Music")                       # what the data check expects of the player's folder


GCONV = {"ANSI_X3.110.so", "CP1252.so", "ISO8859-1.so", "ISO8859-15.so", "UNICODE.so", "UTF-16.so", "UTF-32.so", "UTF-7.so"}   # the converters the app carries (all build/sysroot-arm64 has)
ABIS = {  # abi: (227k engine folder, build platform, multiarch triple, executable suffix, manifest)
    "arm64-v8a": ("SystemARM64", "linux-arm64", "aarch64-linux-gnu", "arm64", "ue-payload.txt"),
    "x86_64": ("System64", "linux-amd64", "x86_64-linux-gnu", "amd64", "ue-payload-x86_64.txt")}


def needed(p):
    out = subprocess.run(["readelf", "-d", p], capture_output=True, text=True).stdout
    return re.findall(r"NEEDED.*\[(.+)\]", out)


def stage_assets(assets, game):
    for d in ("engine",):
        shutil.rmtree(os.path.join(assets, d), ignore_errors=True); os.makedirs(os.path.join(assets, d))
    # the download the app makes at its first start: the manifest's line, pinned in the APK
    pin = [l for l in open(os.path.join(root, "packaging/setup/oldunreal.manifest")) if l.split()[:1] == ["227k-linux"]]
    if len(pin) != 1: sys.exit("packaging/setup/oldunreal.manifest: no 227k-linux line")
    open(os.path.join(assets, "oldunreal.txt"), "w").write(pin[0])
    patch = os.path.join(root, "third_party/oldunreal-227k/patch-linux"); brings = set()     # what the patch brings, the player need not
    for dp, _, fs in os.walk(patch): brings.update(os.path.relpath(os.path.join(dp, f), patch).lower() for f in fs)
    if not brings: sys.exit(f"no {patch} (scripts/fetch-deps.sh --unreal-android)")
    # the Gamepad menu (Mod > Gamepad; UnrealScript, scripts/build-gamepad.sh): GameLayout puts it in the engine's folders
    pad = os.path.join(root, "build/unreal/UGoldPad")
    for f in ("UGoldPad.u", "UGoldPad.int"):
        if not os.path.exists(os.path.join(pad, f)): sys.exit(f"no {pad}/{f} (scripts/build-gamepad.sh)")
        shutil.copy2(os.path.join(pad, f), os.path.join(assets, "engine", f))
    # the classic menus (Mod > Menu Style; made by build-gamepad.sh too)
    men = os.path.join(root, "build/unreal/UGoldMenus")
    for f in ("UGoldMenus.u", "UGoldMenus.int"):
        if not os.path.exists(os.path.join(men, f)): sys.exit(f"no {men}/{f} (scripts/build-gamepad.sh)")
        shutil.copy2(os.path.join(men, f), os.path.join(assets, "engine", f))
    lines = []
    for d in DATA_DIRS:
        for dp, _, fs in os.walk(os.path.join(game, d)):
            for f in fs:
                full = os.path.join(dp, f)
                if os.path.islink(full) or re.search(r"\.so(\.\d+)*$", f) or f.startswith(("ucc-bin", "unreal-bin")): continue      # binaries: the APK has its own
                if re.match(r"(?i)(NabNrm_|UGold|UnrealGold-Materials|NabViewTour)", f): continue                     # made or added here, not part of an Unreal Gold install
                if os.path.relpath(full, game).lower() in brings: continue                                           # OldUnreal's newer file replaces it
                lines.append(f"{os.path.getsize(full)}\t{os.path.relpath(full, game)}")
    if not lines: sys.exit(f"no Unreal install at {game} (set UNREAL_DIR): the data check needs its file list")
    open(os.path.join(assets, "expected-data.txt"), "w").write("\n".join(sorted(lines, key=lambda l: l.split("\t", 1)[1])) + "\n")
    print(f"assets: the pinned download, UGoldPad (Gamepad menu), UGoldMenus (classic menus), {len(lines)} expected data files (from {game})")


def stage_icon(game):
    """Launcher icon: the largest image of the install's Help/Unreal.ico, as adaptive-icon foreground and legacy icon."""
    from PIL import Image
    ico = os.path.join(game, "Help", "Unreal.ico"); res = os.path.join(GAME_FOLDER, "android/app/src/unreal-res")
    shutil.rmtree(res, ignore_errors=True)
    if not os.path.exists(ico): print("no", ico, "- the app gets no icon", file=sys.stderr); return
    im = Image.open(ico); sizes = sorted(im.info.get("sizes", {im.size}), key=lambda s: s[0] * s[1]); im.size = sizes[-1]; im = im.convert("RGBA")
    for dens, k in {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}.items():
        d = os.path.join(res, f"mipmap-{dens}"); os.makedirs(d)
        fg = Image.new("RGBA", (round(108 * k),) * 2, (0, 0, 0, 0)); s = round(60 * k)
        fg.alpha_composite(im.resize((s, s), Image.LANCZOS), ((fg.width - s) // 2,) * 2); fg.save(os.path.join(d, "ic_launcher_foreground.png"))
        im.resize((round(48 * k),) * 2, Image.LANCZOS).save(os.path.join(d, "ic_launcher.png"))
    sys.path.insert(0, os.path.join(root, "tools")); import android_banner; android_banner.banner(im, res)    # Android TV's launcher banner
    print(f"icon: {im.size[0]}x{im.size[1]} from {ico}")


def softdrv_source(out):
    """The SoftDrv port's complete source and license as a zip (the Unreal-SoftDrv tree, scripts/softdrv-source.sh), as NAB's APK
    carries it."""
    import tempfile, zipfile
    with tempfile.TemporaryDirectory() as tmp:
        tree = os.path.join(tmp, "Unreal-SoftDrv")
        subprocess.run([os.path.join(root, "scripts/softdrv-source.sh"), tree], check=True)
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
            for d, _, files in sorted(os.walk(tree)):
                for f in sorted(files):
                    full = os.path.join(d, f); z.write(full, os.path.relpath(full, tmp))
    print(f"assets: SoftDrv-source.zip ({os.path.getsize(out) // 1024} KB, the software renderer's source and license)")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--abi", default="arm64-v8a", choices=sorted(ABIS),
                    help="x86_64: ChromeOS on Intel/AMD and the x86_64 emulator (227k's linux-amd64 build, build/sysroot-x86_64, jniLibs/x86_64, "
                         "assets/ue-payload-x86_64.txt; only the libraries and their manifest, the shared assets come from the arm64 run)")
    ap.add_argument("--engine")
    sr0 = os.path.join(root, "build/sysroot-arm64")
    ap.add_argument("--sysroot", default=sr0 if os.path.isdir(sr0) else os.path.join(root, "build/sysroot-arm64"))
    a = ap.parse_args(); sysdir, plat, tri, sfx, manifest_name = ABIS[a.abi]; x86 = a.abi == "x86_64"
    a.engine = a.engine or os.path.join(root, "third_party/oldunreal-227k/patch-linux", sysdir)
    if x86 and a.sysroot.endswith("sysroot-arm64"): a.sysroot = os.path.join(root, "build/sysroot-x86_64")
    jni = os.path.join(GAME_FOLDER, "android/app/src/main/jniLibs", a.abi); assets = os.path.join(GAME_FOLDER, "android/app/src/main/assets")
    os.makedirs(jni, exist_ok=True); os.makedirs(assets, exist_ok=True)
    if not os.path.exists(os.path.join(jni, "libue227exe.so")): sys.exit(f"run ANDROID_ABI={a.abi} scripts/android-libs.sh first")
    for f in os.listdir(jni):                                              # keep android-libs.sh's files, replace an earlier engine payload
        if re.match(r"lib(ue\d+|dep\d+|gconv\d+)\.so$", f): os.remove(os.path.join(jni, f))
    gpu = os.path.join(root, f"build/nabgpudrv/227/{plat}/NabGpuDrv.so")
    if not os.path.exists(gpu): sys.exit("no " + gpu + f" (scripts/build-gpudrv.sh 227 {plat})")
    sr = a.sysroot; deps = os.path.join(root, "build/unreal/android-deps/lib")                 # (libatomic: 227k's ARM64 build only)
    dirs = [a.engine] + ([] if x86 else [deps]) + [f"{sr}/lib/{tri}", f"{sr}/usr/lib/{tri}"]
    find = lambda n: next((os.path.realpath(os.path.join(d, n)) for d in dirs if os.path.exists(os.path.join(d, n))), None)
    # OldUnreal's engine: only read here, to find the sysroot libraries it needs. None of its files is staged.
    theirs = {f: os.path.join(a.engine, f) for f in os.listdir(a.engine) if f.endswith(".so") and not f.startswith("lib") and f not in SKIP}
    mods = {"NabGpuDrv.so": gpu}
    ax = os.path.join(root, f"build/axopengl/227/{plat}/AXOpenGLDrv.so")      # the GPU renderer with per-pixel lighting (docs/RENDERERS.md)
    if not os.path.exists(ax): sys.exit("no " + ax + f" (scripts/build-axopengl.sh 227 {plat})")
    mods["AXOpenGLDrv.so"] = ax
    soft = os.path.join(root, f"build/softdrv227/{plat}/SoftDrv.so")
    if not os.path.exists(soft): sys.exit("no " + soft + f" (PKG=SoftDrv227 PLATFORM={plat} scripts/build-softdrv.sh)")
    mods["SoftDrv.so"] = soft
    theirs.update({f: os.path.join(a.engine, f) for f in (f"unreal-bin-{sfx}", f"ucc-bin-{sfx}")})
    for f, q in theirs.items():
        if not os.path.exists(q): sys.exit(f"no {q} (scripts/fetch-deps.sh --unreal-android)")
    manifest = []; n = 0; eng = os.path.realpath(a.engine) + os.sep
    def put(kind, src, real, prefix):
        nonlocal n; n += 1; name = f"lib{prefix}{n}.so"
        shutil.copy2(src, os.path.join(jni, name)); os.chmod(os.path.join(jni, name), 0o755); manifest.append(f"{kind} {name} {real}")
    for f, p in sorted(mods.items()): put("mod", p, f, "ue")
    seen = {}; todo = list(theirs.values()) + list(mods.values())
    while todo:
        p = todo.pop()
        for d in needed(p):
            if d in seen or d in OWN or d in mods or d in theirs: continue
            src = find(d)
            if not src: print("MISSING dependency", d, "of", os.path.basename(p), file=sys.stderr); continue
            seen[d] = src; todo.append(src)
    ours = {d: src for d, src in seen.items() if not src.startswith(eng)}     # (the ones in the engine's folder arrive with the download)
    for d, src in sorted(ours.items()): put("lib", src, d, "dep")
    gdir = f"{sr}/usr/lib/{tri}/gconv"
    for f in sorted(os.listdir(gdir)):
        if f in GCONV: put("gconv", os.path.join(gdir, f), f, "gconv")
    if not x86: shutil.copy2(os.path.join(gdir, "gconv-modules"), os.path.join(assets, "gconv-modules"))   # the same text for both ABIs
    for packaged, real in (("libc_so_6.so", "libc.so.6"), ("libm_so_6.so", "libm.so.6")): manifest.append(f"lib {packaged} {real}")
    open(os.path.join(assets, manifest_name), "w").write("\n".join(manifest) + "\n")
    if x86:                                                              # the shared assets are the arm64 run's
        tot = sum(os.path.getsize(os.path.join(jni, f)) for f in os.listdir(jni))
        print(f"{len(manifest)} files in {manifest_name}: {len(mods)} modules + {len(ours)} libraries; jniLibs/{a.abi} {tot / 1048576:.1f} MB")
        return
    game = os.environ.get("UNREAL_DIR", os.path.expanduser("~/Games/UnrealGold"))
    stage_assets(assets, game); stage_icon(game); softdrv_source(os.path.join(assets, "SoftDrv-source.zip"))
    tot = sum(os.path.getsize(os.path.join(jni, f)) for f in os.listdir(jni))
    print(f"{len(manifest)} files in the manifest: {len(mods)} modules + {len(ours)} libraries; jniLibs {tot / 1048576:.1f} MB")


if __name__ == "__main__":
    main()
