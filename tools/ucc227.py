#!/usr/bin/env python3
"""Run the player's own Unreal 227 ucc (Linux or Windows) without touching the install: the materials tools' engine steps
(gen_materials.py: `batchexport` of the mesh skins; make_materials.py: `make` of the normal-map packages).

  sandbox = Sandbox(game, work)    copies the ucc's folder (System64 or System: the executable, its libraries, its packages) and the
                                   install's System packages and .int files into <work>/<that folder>, and writes Make.ini /
                                   MakeUser.ini there: every *.u path points into that copy, the other folders (Maps, Textures,
                                   Sounds, Music, Meshes) at the install by absolute path. Nothing is linked: it works on Windows
                                   without symlink rights, and nothing ucc writes can reach the install.
  sandbox.run([args])              runs ucc with ini=Make.ini userini=MakeUser.ini <args> in that folder; returns the output

Which ucc: Linux System64/ucc-bin-amd64 (SystemARM64/ucc-bin-arm64 on ARM64, System/ucc-bin-x86 on 32-bit x86); Windows System64/UCC.exe (64-bit 227), else System/UCC.exe (32-bit). UCC227_WINE=1 runs the
Windows one under Wine on Linux (tests). On Linux the GUID shim (tools/shims/ue227_nodeid.cpp, LD_PRELOAD) is built when g++ is there:
227's own lookup of the machine's node crashed ucc now and then.
"""
import os, re, shutil, subprocess, sys

DATA_DIRS = ("Maps", "Textures", "Sounds", "Music", "Meshes")


def find_ucc(game):
    """(folder, executable name, ini template, kind) of the install's ucc; kind is 'linux' or 'windows'."""
    wine = os.environ.get("UCC227_WINE") == "1"
    if sys.platform != "win32" and not wine:
        # the host's own engine first (227k for Linux: System64 amd64, SystemARM64 arm64, System x86), then what else runs here;
        # SystemARM64 has no ini templates of its own: they are in System64 / System
        m = os.uname().machine.lower()
        cands = [("System64", "ucc-bin-amd64"), ("System", "ucc-bin-x86")] if m in ("x86_64", "amd64") else \
                [("SystemARM64", "ucc-bin-arm64")] if m in ("aarch64", "arm64") else [("System", "ucc-bin-x86")]
        for sub, exe in cands:
            d = os.path.join(game, sub)
            if not os.access(os.path.join(d, exe), os.X_OK): continue
            for t in (d, os.path.join(game, "System64"), os.path.join(game, "System")):
                if os.path.exists(os.path.join(t, "DefaultLinux.ini")):
                    return d, exe, os.path.relpath(os.path.join(t, "DefaultLinux.ini"), d), "linux"
        raise SystemExit(f"no Linux Unreal 227 ucc for this computer ({m}) in {game}: " + ", ".join(f"{s}/{e}" for s, e in cands) +
                         " (the 227 patch for Linux; on Windows use the Windows tools)")
    for sub in ("System64", "System"):
        d = os.path.join(game, sub)
        if os.path.exists(os.path.join(d, "UCC.exe")) and os.path.exists(os.path.join(d, "Default.ini")):
            return d, "UCC.exe", "Default.ini", "windows"
    raise SystemExit(f"no Unreal 227 UCC.exe in {game}\\System64 or {game}\\System (install OldUnreal's 227 patch)")


def _repo_root():
    here = os.path.dirname(os.path.abspath(__file__)); game_folder = os.path.dirname(here)
    root = os.path.dirname(os.path.dirname(game_folder))
    return root if os.path.exists(os.path.join(root, "tools", "uepkg.py")) else game_folder


class Sandbox:
    def __init__(self, game, work):
        self.game = os.path.abspath(game); self.work = os.path.abspath(work)
        src, self.exe, template, self.kind = find_ucc(self.game)
        self.sub = os.path.basename(src); self.dir = os.path.join(self.work, self.sub)
        if os.path.isdir(self.work): shutil.rmtree(self.work)
        os.makedirs(self.dir); os.makedirs(os.path.join(self.work, "home"))
        for f in os.listdir(src):                                              # the ucc's folder (files only)
            p = os.path.join(src, f)
            if os.path.isfile(p): shutil.copy2(p, os.path.join(self.dir, f))
        sysdir = os.path.join(self.game, "System")
        if os.path.normcase(os.path.abspath(sysdir)) != os.path.normcase(os.path.abspath(src)):
            for f in os.listdir(sysdir):                                       # the game's packages and their .int beside ucc
                if f.lower().endswith((".u", ".int")) and not os.path.exists(os.path.join(self.dir, f)):
                    shutil.copy2(os.path.join(sysdir, f), os.path.join(self.dir, f))
        self._write_ini(os.path.join(src, template))
        user = os.path.join(os.path.dirname(os.path.join(src, template)), "DefUser.ini")
        if os.path.exists(user): shutil.copy2(user, os.path.join(self.dir, "MakeUser.ini"))
        else: open(os.path.join(self.dir, "MakeUser.ini"), "w").close()
        self.env = dict(os.environ)
        if self.kind == "linux":
            self.env["HOME"] = os.path.join(self.work, "home")
            shim = self._shim()
            if shim: self.env["LD_PRELOAD"] = shim
        self.edit_packages = []

    def _write_ini(self, template):
        # Paths / LangPaths: ../System and ../System64 entries become the sandbox folder (once per pattern), other ../<folder> entries
        # the install's folder by absolute path; entries without .. stay (relative to the sandbox folder already).
        lines = open(template, encoding="latin-1").read().splitlines(); out = []; seen = set()
        sep = "\\" if self.kind == "windows" else "/"
        for l in lines:
            m = re.match(r"(?i)^(Paths|LangPaths)=(.*)$", l.strip())
            if m:
                key, v = m.group(1), m.group(2).replace("\\", "/"); parts = v.split("/")
                if parts[0] == ".." and len(parts) >= 3:
                    if parts[1].lower() in ("system", "system64", "systemarm64"):
                        e = f"{key}={parts[-1]}"
                        if e.lower() not in seen: seen.add(e.lower()); out.append(e)
                        continue
                    real = [x for x in parts[1:-1] if "<" not in x]                    # (<lang>: a placeholder 227 fills in)
                    if os.path.isdir(os.path.join(self.game, *real)):
                        out.append(f"{key}={self.host_path(self.game)}{sep}{sep.join(parts[1:])}")
                    continue
                e = f"{key}={v.replace('/', sep)}"
                if e.lower() not in seen: seen.add(e.lower()); out.append(e)
                continue
            out.append(l)
        self.ini_lines = out

    def add_edit_package(self, name):
        self.edit_packages.append(name)

    def _flush_ini(self):
        lines = list(self.ini_lines)
        last = max((i for i, l in enumerate(lines) if l.startswith("EditPackages=")), default=None)
        if last is not None:
            for k, p in enumerate(self.edit_packages): lines.insert(last + 1 + k, "EditPackages=" + p)
        with open(os.path.join(self.dir, "Make.ini"), "w", encoding="latin-1", newline="") as f: f.write("\r\n".join(lines) + "\r\n")

    def _shim(self):
        root = _repo_root(); src = os.path.join(root, "tools", "shims", "ue227_nodeid.cpp")
        out = os.path.join(self.work, "ue227_nodeid.so")
        if not os.path.exists(src) or not shutil.which("g++"): return None
        m32 = ["-m32"] if self.exe == "ucc-bin-x86" else []                   # (a 32-bit ucc: fails without multilib, then no shim)
        r = subprocess.run(["g++", *m32, "-shared", "-fPIC", "-O2", src, "-o", out], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return out if r.returncode == 0 else None

    def run(self, args, timeout=1800):
        """ucc <args> with the sandbox's ini; returns (exit code, output)."""
        self._flush_ini()
        exe = os.path.join(self.dir, self.exe)
        # the commandlet and its arguments first (batchexport reads them by position), the ini switches last
        cmd = ([exe] if self.kind == "linux" or sys.platform == "win32" else ["wine", exe]) + list(args) + ["ini=Make.ini", "userini=MakeUser.ini"]
        try:
            r = subprocess.run(cmd, cwd=self.dir, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
            return r.returncode, r.stdout.decode("latin-1", "replace")
        except subprocess.TimeoutExpired as e:
            return -1, (e.stdout or b"").decode("latin-1", "replace") + "\n(timed out)"

    def host_path(self, path):
        """A path as ucc sees it (Wine: Z:\\...)."""
        if self.kind == "windows" and sys.platform != "win32": return "Z:" + os.path.abspath(path).replace("/", "\\")
        return os.path.abspath(path)
