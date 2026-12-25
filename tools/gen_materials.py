#!/usr/bin/env python3
"""Unreal Gold materials: normal maps and reflectivity for the level textures, generated from the player's own install.

  gen_materials.py list     [--game DIR] [--meshes]           the level textures (Texture imports of every map from Textures/*.utx);
                                                              --meshes: the mesh textures (MESH_PACKAGES) instead
  gen_materials.py classes  [--game DIR]                      each texture's material class (listed, or identified: marked '?')
  gen_materials.py sheets   <outdir> [--game DIR] [--unlisted] [--meshes]
                                                              contact sheets (12 x 10, index + name) for identifying by eye
  gen_materials.py train    [--game DIR]                      features of the listed textures -> the fallback's table (committed)
  gen_materials.py generate [--game DIR] [--out DIR] [--only SUBSTR]
                                                              normal maps + package sources (default build/unreal/materials)

Identification: src/materials/ugold-materials.txt names the class of every texture the stock maps use (identified by
eye from `sheets`), and of the mesh textures (skins of creatures, players, weapons, pickups and decorations: MESH_PACKAGES, their
skin groups; effect sprites, icons and footprints are listed as none). Mesh textures are only ever taken from the list. A texture it does not list (custom maps) is identified from 17 colour and structure statistics: the 9 nearest
listed textures vote, weighted by how common each class is in the package's theme (THEMES; unknown packages use all of them).
Measured with each package held out in turn: 68% right (the theme's most common class alone: 61%).
The class picks a preset (tools/material_maps.py: relief strength and smoothing, reflection strength, gloss, metal tint); the
normal map is derived from the texture (material_maps.normal_field) and written as DXT5 that both kinds of renderer read
(tools/bcn.py, rgb=True): x in alpha and y in green for NAB's material shading (NabGpuDrv, NAB's patched XOpenGLDrv), and the
full normal in red/green/blue for stock XOpenGLDrv (469e and 227) and 227's bump mapping.

Output, one package per texture package P that has any: <out>/NabNrm_P/{Classes/NabNrm_P.uc, Textures/*.dds, NabNrm_P.int}
(compiled by scripts/build-materials.sh). In NabNrm_P the normal map of P.Group.Name is NabNrm_P.Group.Name, and
NabNrm_P.int has   [Materials]  Group.Name=<reflection strength>;<gloss exponent>;<metal tint>;<class>
which UGoldMaterials (src/scripts/UGoldMaterials) reads when it gives a texture its normal map.
The packages are made from the player's game data: built locally, never committed or published.
"""
import argparse, collections, itertools, json, os, re, shutil, subprocess, sys, tempfile
GAME_FOLDER = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
root = os.path.dirname(os.path.dirname(GAME_FOLDER))
if not (os.path.basename(os.path.dirname(GAME_FOLDER)) == "games" and os.path.exists(os.path.join(root, "tools/uepkg.py"))): root = GAME_FOLDER
sys.path.insert(0, os.path.join(root, "tools"))
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
import uepkg, bcn, material_maps as mm
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ucc227

LIST = os.path.join(GAME_FOLDER, "src/materials/ugold-materials.txt")
FEATURES = os.path.join(GAME_FOLDER, "src/materials/ugold-features.json")
# packages that are not lit surfaces: skies, effects, liquids, fire, skins, fonts, credits, palettes
EXCLUDE_PKG = re.compile(r"(?i)fx$|^skybox$|sky$|effects|fluid|liquid|skins$|credits|palettes|^render$|^detail$|fire|warp|shaneday")
THEMES = {"medieval": ["Ancient", "NaliCast", "SkyCity"], "nature": ["GenEarth", "GenTerra", "Castle1"],
          "tech": ["Starship", "PlayrShp", "DecayedS", "Skaarj", "Queen", "Crypt"], "industrial": ["Mine"], "interior": ["GenIn", "Langs"]}
THEME_OF = {p.lower(): t for t, ps in THEMES.items() for p in ps}
CLASSES = ["stone", "marble", "rock", "ground", "wood", "metal", "glass", "fabric", "organic", "hide", "plant", "graphic", "painted", "plastic", "none"]
# Mesh textures: the script packages' skin groups (and their ungrouped textures) and the player-skin packages, {file: groups or None = all}
MESH_PACKAGES = {"System/UnrealShare.u": ("Skins", "Skin", "HD", ""), "System/UnrealI.u": ("Skins", "HD", ""), "System/UPak.u": ("Skins", "HD", "Grenade", ""),
                 "Textures/Female1Skins.utx": None, "Textures/Female2Skins.utx": None, "Textures/Male1Skins.utx": None,
                 "Textures/Male2Skins.utx": None, "Textures/Male3Skins.utx": None, "Textures/SkTrooperSkins.utx": None}


def default_game():
    if os.environ.get("UNREAL_DIR"): return os.environ["UNREAL_DIR"]
    return r"C:\OldUnreal\Unreal" if sys.platform == "win32" else os.path.expanduser("~/Games/UnrealGold")


def utx_files(game):
    d = os.path.join(game, "Textures")
    return {f[:-4].lower(): os.path.join(d, f) for f in os.listdir(d) if f.lower().endswith(".utx")}


def map_files(game):
    out = []
    for dp, _, fs in os.walk(os.path.join(game, "Maps")):
        out += [os.path.join(dp, f) for f in fs if f.lower().endswith(".unr")]
    return sorted(out)


def full_name(p, im):
    parts = [im["name"]]; o = im["package"]
    while o < 0:
        x = p.imports[-o - 1]; parts.append(x["name"]); o = x["package"]
    return ".".join(reversed(parts))


def level_textures(game):
    """{lower name: (Package.Group.Name with the package spelled as its .utx file, utx path)} for every plain Texture a map
    imports from Textures/*.utx (procedural textures, skies and effects left out)."""
    utx = utx_files(game); out = {}
    for f in map_files(game):
        try: p = uepkg.Package(f)
        except uepkg.PackageError as e: print(f"note: {os.path.basename(f)}: {e}", file=sys.stderr); continue
        for im in p.imports:
            if im["class_name"] != "Texture": continue
            n = full_name(p, im); pk = n.split(".")[0]
            if pk.lower() not in utx or EXCLUDE_PKG.search(pk) or n.count(".") < 1: continue
            path = utx[pk.lower()]; n = os.path.basename(path)[:-4] + n[len(pk):]
            out.setdefault(n.lower(), (n, path))
    return dict(sorted(out.items()))


MESH_EXPORT = os.path.join(root, "build/unreal/materials-export")
_export_sandbox = None          # ucc227.Sandbox for batchexport, made at the first export
# effect sprites, decals, HUD and icon art that share those groups: never mesh skins
MESH_EXCLUDE = re.compile(r"(?i)^(blast|ballexplosion|belchproj|bigbiosplat|biosplat|bigblast|bigshockmark|shockmark|blood|boltmark|check$|dot$|"
                          r"directionalblast|energymark|ex$|fshadow|glblast|[hl]?pock\d|hud|i_hd_|hd_|hdlogo|impactcrack|listmenu|queenproj|rain|"
                          r"ripperblast|rocketblast|srocketblast|s_|snow|sticrack|wallcrack|tentacleproj|foot_|cs_letterbox|spinneracid|e7_a|"
                          r"translatorhud|bigwallcrack|errorcolor|slide\d|fan2_shadow|t_bpool|uipsparkskin|uipwaterringskin|raindropspark|snowflake|jsmlspark|asplash|drip$)")


def ucc_export(game, path):
    """{lower 'Group.Name' or 'Name': BMP file} of a package's textures, exported by the install's own 227 ucc (batchexport, run
    in a ucc227.Sandbox, Linux or Windows; cached in build/unreal/materials-export/<package>). The script packages need it: their skins
    include HD (true-colour) textures, and 227's re-saved UnrealShare.u has palette references tools/uepkg_assets.py resolves wrong."""
    pk = os.path.basename(path).rsplit(".", 1)[0]; dst = os.path.join(MESH_EXPORT, pk); stamp = os.path.join(dst, ".source")
    src_id = f"{os.path.realpath(path)} {os.path.getsize(path)} {int(os.path.getmtime(path))}"
    if not (os.path.exists(stamp) and open(stamp).read() == src_id):
        global _export_sandbox
        if _export_sandbox is None: _export_sandbox = ucc227.Sandbox(game, os.path.join(root, "build/unreal/materials-export-ucc"))
        shutil.rmtree(dst, ignore_errors=True); os.makedirs(dst)
        S = _export_sandbox
        code, log = S.run(["batchexport", S.host_path(path), "Texture", "bmp", S.host_path(dst)], timeout=900)
        if not any(f.lower().endswith(".bmp") for f in os.listdir(dst)):
            sys.exit(f"ucc batchexport of {path} wrote nothing (exit {code}):\n" + "\n".join(log.splitlines()[-15:]))
        open(stamp, "w").write(src_id)
    return {f[:-4].lower(): os.path.join(dst, f) for f in os.listdir(dst) if f.lower().endswith(".bmp")}


def mesh_textures(game):
    """{lower name: (Package.Group.Name, package path)} for the textures of MESH_PACKAGES in their skin groups."""
    out = {}
    for rel, groups in MESH_PACKAGES.items():
        path = os.path.join(game, rel)
        if not os.path.exists(path): continue
        pk = os.path.basename(path).rsplit(".", 1)[0]
        for f in sorted(ucc_export(game, path).values()):
            t = os.path.basename(f)[:-4]; g = t.rsplit(".", 1)[0] if "." in t else ""
            if (groups is not None and g not in groups) or MESH_EXCLUDE.search(t.rsplit(".", 1)[-1]): continue
            n = pk + "." + t; out.setdefault(n.lower(), (n, path))
    return dict(sorted(out.items()))


def read_list(path=LIST):
    out = {}
    for l in open(path, encoding="utf-8"):
        l = l.split("#")[0].strip()
        if not l: continue
        t = l.split(); opts = {}
        for x in t[2:]:
            k, _, v = x.partition("="); opts[k.lower()] = v
        if t[1] not in CLASSES: sys.exit(f"{path}: unknown class {t[1]} for {t[0]}")
        out[t[0].lower()] = (t[1], opts)
    return out


def export_package(utx, tmp):
    """{lower 'Group.Name' or 'Name': PIL image} of a texture package (tools/uepkg_assets.py, P8 textures)."""
    sub = os.path.join(tmp, os.path.basename(utx)[:-4])
    if not os.path.isdir(sub):
        subprocess.run([sys.executable, "-I", os.path.join(root, "tools/uepkg_assets.py"), "export", utx, sub, "--kind", "Texture"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return {f[:-4].lower(): os.path.join(sub, f) for f in os.listdir(sub)} if os.path.isdir(sub) else {}


def textures_with_images(game, only=None, meshes=False):
    """Yield (name, image) per level texture (meshes: per mesh texture), one package at a time."""
    tex = mesh_textures(game) if meshes else level_textures(game); bypkg = collections.defaultdict(list)
    for n, path in tex.values():
        if not only or only.lower() in n.lower(): bypkg[path].append(n)
    with tempfile.TemporaryDirectory() as tmp:
        for utx, names in sorted(bypkg.items()):
            files = ucc_export(game, utx) if meshes else export_package(utx, tmp)
            for n in names:
                f = files.get(n.split(".", 1)[1].lower())
                if not f: print(f"skip {n}: not exported (not 8-bit?)", file=sys.stderr); continue
                yield n, Image.open(f)
            shutil.rmtree(os.path.join(tmp, os.path.basename(utx)[:-4]), ignore_errors=True)


# --- identification fallback --------------------------------------------------------------------------------------------------

def features(img):
    """17 statistics: luminance level/spread, saturation, mean hue, shares of brown/green/blue texels, fine and medium grain,
    structure coherence (wood grain, panel lines), glowing/dark shares, horizontal vs vertical structure."""
    small = img.convert("RGB").resize((min(128, img.width), min(128, img.height)))
    a = np.asarray(small, np.float32) / 255; hsv = np.asarray(small.convert("HSV"), np.float32) / 255
    L = a @ mm.LUMA; h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    gx = nd.sobel(L, 1, mode="wrap"); gy = nd.sobel(L, 0, mode="wrap")
    jxx, jyy, jxy = (nd.gaussian_filter(x, 2, mode="wrap") for x in (gx * gx, gy * gy, gx * gy))
    coh = np.sqrt((jxx - jyy) ** 2 + 4 * jxy ** 2) / (jxx + jyy + 1e-6)
    hp = L - nd.gaussian_filter(L, 1.2, mode="wrap"); mid = L - nd.gaussian_filter(L, 6, mode="wrap")
    cs = s > 0.2; hc = np.cos(2 * np.pi * h); hs = np.sin(2 * np.pi * h)
    return [float(x) for x in (
        np.median(L), np.percentile(L, 95), np.percentile(L, 5), np.median(s), (hc * s).mean(), (hs * s).mean(),
        (cs & (h > 0.03) & (h < 0.14) & (v > 0.15)).mean(), (cs & (h > 0.18) & (h < 0.45)).mean(), (cs & (h > 0.5) & (h < 0.72)).mean(),
        np.median(np.abs(hp)), np.median(np.abs(mid)), np.median(coh), (L > 0.85).mean(), (L < 0.06).mean(), ((s > 0.6) & (v > 0.6)).mean(),
        np.std(L), np.mean(np.abs(gx) > np.abs(gy) * 2) - np.mean(np.abs(gy) > np.abs(gx) * 2))]


class Identifier:
    K = 9

    def __init__(self, path=FEATURES):
        d = json.load(open(path))
        self.mu = np.array(d["mean"]); self.sd = np.array(d["sd"])
        self.cls = np.array([r[0] for r in d["rows"]]); self.theme = np.array([r[1] for r in d["rows"]])
        self.Z = (np.array([r[2:] for r in d["rows"]]) - self.mu) / self.sd
        self.prior = {}
        for t in list(THEMES) + [None]:
            m = self.cls if t is None else self.cls[self.theme == t]
            c = np.array([(m == k).sum() for k in CLASSES]) + 1.0; self.prior[t] = np.log(c / c.sum())

    def __call__(self, img, pkg):
        z = (np.array(features(img)) - self.mu) / self.sd
        nn = np.argsort(((self.Z - z) ** 2).sum(1))[:self.K]
        votes = np.array([(self.cls[nn] == k).sum() for k in CLASSES]) + 0.5
        return CLASSES[int(np.argmax(np.log(votes / self.K) + self.prior[THEME_OF.get(pkg.lower())]))]


def train(game):
    listed = read_list(); rows = []
    for n, img in textures_with_images(game):
        if n.lower() in listed:
            rows.append([listed[n.lower()][0], THEME_OF.get(n.split(".")[0].lower(), "")] + [round(x, 5) for x in features(img)])
    X = np.array([r[2:] for r in rows])
    json.dump({"note": "colour/structure statistics of the listed Unreal Gold level textures (gen_materials.py train): the identification fallback",
               "mean": X.mean(0).round(5).tolist(), "sd": (X.std(0) + 1e-9).round(5).tolist(), "rows": rows},
              open(FEATURES, "w"), separators=(",", ":"))
    print(f"{len(rows)} textures -> {FEATURES}")


def identify(listed, ident, name, img, mesh=False):
    """(class, opts, identified-by-eye?); unlisted mesh textures get none."""
    if name.lower() in listed: return listed[name.lower()][0], listed[name.lower()][1], True
    if mesh: return "none", {}, False
    return ident(img, name.split(".")[0]), {}, False


# --- outputs --------------------------------------------------------------------------------------------------------------

# Unreal's values where NAB's presets (tuned for its bright, clean arenas) are too strong: its metal is mostly grimy, worn
# sci-fi panelling; at NAB's strength lit metal floors turned into wide white sheets under NabGpuDrv.
UNREAL_TUNING = {"metal": {"spec": 0.45, "gloss": 32}}


def material(kind, opts, img):
    m = mm.preset(kind) if kind in mm.PRESETS else mm.preset("painted")
    for k, v in UNREAL_TUNING.get(kind, {}).items(): setattr(m, k, v)
    if kind == "stone":                                     # polished stone: brighter, sharper highlights (as material_maps.classify)
        rough = mm.features(img)["rough"]; smooth = float(np.clip(1.0 - (rough - 0.017) / 0.04, 0.0, 1.0))
        m.spec, m.gloss = 0.08 + 0.40 * smooth, 12 + 32 * smooth
    for k in ("strength", "spec", "gloss", "metal"):
        if k in opts: setattr(m, k, float(opts[k]))
    if opts.get("mortar") == "light": m.mortar = True           # light joints: grooves (material_maps.mortar_height)
    elif "mortar" in opts: sys.exit(f"mortar={opts['mortar']}: only mortar=light is known")
    return m


def safe(n):
    return "".join(c if (c.isalnum() or c == "_") else "_" for c in n)


def generate(game, out, only=None):
    listed = read_list(); ident = Identifier()
    os.makedirs(out, exist_ok=True)
    for d in os.listdir(out):
        if d.startswith("NabNrm_"): shutil.rmtree(os.path.join(out, d))
    kinds = collections.Counter(); guessed = 0; per = collections.defaultdict(list)
    for name, img, mesh in itertools.chain(((n, img, False) for n, img in textures_with_images(game, only)),
                                           ((n, img, True) for n, img in textures_with_images(game, only, meshes=True))):
        kind, opts, seen = identify(listed, ident, name, img, mesh)
        kinds[kind] += 1; guessed += not seen
        if kind == "none" or img.width * img.height > 1024 * 1024 or min(img.width, img.height) < 4: continue
        m = material(kind, opts, img)
        up = 2 if img.width * img.height <= 128 * 128 else 1
        nx, ny = mm.normal_field(img, m, up)
        pkg, rest = name.split(".", 1); group, leaf = (rest.rsplit(".", 1) if "." in rest else ("", rest))
        pdir = os.path.join(out, "NabNrm_" + pkg); os.makedirs(os.path.join(pdir, "Textures"), exist_ok=True)
        fn = safe(rest) + ".dds"
        bcn.write_dds(os.path.join(pdir, "Textures", fn), nx.shape[1], nx.shape[0], bcn.normal_mips(nx, ny, rgb=True))
        per[pkg].append((group, leaf, fn, m))
    for pkg, items in per.items():
        pk = "NabNrm_" + pkg; pdir = os.path.join(out, pk); os.makedirs(os.path.join(pdir, "Classes"), exist_ok=True)
        lines = [f"// GENERATED by tools/gen_materials.py from the player's Unreal install: normal maps for {pkg}'s textures.",
                 "// Do not commit or distribute.", f"class {pk} extends Object;", ""]
        ints = ["[Materials]"]
        for group, leaf, fn, m in items:
            lines.append(f"#exec TEXTURE IMPORT NAME={leaf}" + (f" GROUP={group}" if group else "") + f" FILE=Textures\\{fn}")
            ints.append(f"{(group + '.') if group else ''}{leaf}={m.spec:.3f};{m.gloss:.1f};{m.metal:.2f};{m.kind}")
        open(os.path.join(pdir, "Classes", pk + ".uc"), "w", encoding="latin-1", newline="").write("\r\n".join(lines) + "\r\n")
        open(os.path.join(pdir, pk + ".int"), "w", encoding="latin-1", newline="").write("\r\n".join(ints) + "\r\n")
    print("classes:", dict(kinds.most_common()), f"({guessed} identified from statistics, the rest listed)")
    print(f"{sum(len(v) for v in per.values())} normal maps in {len(per)} packages -> {out}")


def sheets(game, outdir, unlisted=False, meshes=False):
    listed = read_list() if unlisted else {}; os.makedirs(outdir, exist_ok=True)
    cur = None; chunk = []
    def flush():
        if not chunk: return
        cols, T = 12, 96
        for s in range(0, len(chunk), 120):
            part = chunk[s:s + 120]
            im = Image.new("RGB", (cols * T, ((len(part) + cols - 1) // cols) * (T + 12)), (40, 40, 40)); dr = ImageDraw.Draw(im)
            for i, (n, img) in enumerate(part):
                x, y = (i % cols) * T, (i // cols) * (T + 12)
                im.paste(img.convert("RGB").resize((T - 2, T - 2)), (x, y)); dr.text((x + 1, y + T - 1), f"{s + i} {n.split('.')[-1][:11]}", fill=(255, 255, 0))
            im.save(os.path.join(outdir, f"{cur}_{s // 120}.png"))
        with open(os.path.join(outdir, f"{cur}.txt"), "w") as f: f.write("".join(f"{i}\t{n}\n" for i, (n, _) in enumerate(chunk)))
    for n, img in textures_with_images(game, meshes=meshes):
        if unlisted and n.lower() in listed: continue
        pkg = n.split(".")[0]
        if pkg != cur: flush(); cur, chunk = pkg, []
        chunk.append((n, img))
    flush()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    cmds = {c: sub.add_parser(c) for c in ("list", "classes", "sheets", "train", "generate")}
    for c in cmds.values(): c.add_argument("--game", default=default_game())
    cmds["sheets"].add_argument("outdir"); cmds["sheets"].add_argument("--unlisted", action="store_true")
    for c in ("list", "sheets", "classes"): cmds[c].add_argument("--meshes", action="store_true")
    cmds["generate"].add_argument("--out", default=os.path.join(root, "build/unreal/materials")); cmds["generate"].add_argument("--only")
    a = ap.parse_args()
    if a.cmd == "list": print("\n".join(n for n, _ in (mesh_textures(a.game) if a.meshes else level_textures(a.game)).values()))
    elif a.cmd == "classes":
        listed = read_list(); ident = Identifier()
        for n, img in textures_with_images(a.game, meshes=a.meshes):
            k, _, seen = identify(listed, ident, n, img, a.meshes); print(f"{k:8}{' ' if seen else '?'} {n}")
    elif a.cmd == "sheets": sheets(a.game, a.outdir, a.unlisted, a.meshes)
    elif a.cmd == "train": train(a.game)
    else: generate(a.game, a.out, a.only)


if __name__ == "__main__":
    main()
