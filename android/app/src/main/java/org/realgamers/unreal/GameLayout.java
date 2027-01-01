package org.realgamers.unreal;

import android.content.Context;
import android.content.SharedPreferences;
import android.system.Os;
import java.io.*;
import java.nio.file.Files;
import java.util.*;

/**
 * Builds the folder tree Unreal 227 expects, in the app's private storage, as the desktop packages build theirs, from (a) the APK (our
 * render devices, glibc and libraries as extracted native libraries; our script packages as assets), (b) OldUnreal's 227k patch, which
 * the app downloaded and unpacked into files/engine (EngineSetup), and (c) the player's own Unreal Gold folder (Maps, Textures, Sounds,
 * Music; HDTextures, Meshes, SystemLocalized, Help and System's packages when present), chosen on the setup screen and only read.
 *
 *   files/glibc              symlinks: libc.so.6 ... -> native library folder     (the loader's --library-path)
 *   files/gconv              glibc charset converters                            (GCONV_PATH)
 *   files/game/SystemARM64   the engine for this device (symlinks into files/engine's SystemARM64 or System64) and our render devices
 *                            (symlinks into the native library folder); the engine's working folder; the .int files that put the app's
 *                            renderers in the game's Video Driver list (227 also reads *.int from its working folder)
 *   files/game/System64      UGoldPad.u, UGoldMenus.u, the Gamepad menu and the classic menus (227's ini also searches ../System64/*.u)
 *   files/game/{System,Maps,Textures,Sounds,Music,...}   real folders; their files are symlinks into files/engine, then into the player's
 *                            folder. A name taken once (compared without case) is not taken again: 227's newer maps and textures
 *                            replace the retail ones, as OldUnreal's own installer does, and the player's folder stays as it is.
 * The ini files live in files/config (EngineActivity), logs and saves under files/home/.Unreal (the engine's user folder).
 */
public final class GameLayout {
    public static final String PREFS = "unreal", KEY_DATA = "dataDir", DEFAULT_SHARED = "/sdcard/UnrealGold";
    public static final String[] DATA_DIRS = {"Maps", "Textures", "Sounds", "Music"}, OPTIONAL_DIRS = {"HDTextures", "Meshes", "SystemLocalized", "Help"};
    /** From the player's System only packages and their text (a mod, an older install's 227 files), never its ini files or programs. */
    static final String[] SYSTEM_FILES = {".u", ".int", ".utx", ".uax", ".umx", ".usx"};

    public static File dataRoot(Context c) {
        SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        return new File(p.getString(KEY_DATA, DEFAULT_SHARED));
    }
    public static void setDataRoot(Context c, String path) { c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_DATA, path).apply(); }

    static void clearDir(File d) { File[] fs = d.listFiles(); if (fs != null) for (File f : fs) f.delete(); }
    static void link(File target, File link) throws Exception {
        if (link.exists() || Files.isSymbolicLink(link.toPath())) link.delete();
        Os.symlink(target.getPath(), link.getPath());
    }
    static void copy(InputStream in, File d) throws IOException {
        try (InputStream i = in; OutputStream out = new FileOutputStream(d)) { byte[] buf = new byte[65536]; int k; while ((k = i.read(buf)) > 0) out.write(buf, 0, k); }
    }

    public static File game(Context c) { return new File(c.getFilesDir(), "game"); }
    public static File sysArm(Context c) { return new File(game(c), "SystemARM64"); }      // (the x86_64 engine lives there too)

    /** The installer extracted the x86_64 libraries (ChromeOS on Intel/AMD, the x86_64 emulator), not the arm64 ones. */
    public static boolean x86(Context c) { return c.getApplicationInfo().nativeLibraryDir.endsWith("x86_64"); }
    /** An engine executable's name for this ABI: unreal-bin -> unreal-bin-arm64 or unreal-bin-amd64. */
    public static String exe(Context c, String base) { return base + (x86(c) ? "-amd64" : "-arm64"); }

    static void writeInt(File f, String cls, String section, String caption) throws IOException {
        String t = "[Public]\r\nObject=(Name=" + cls + ",Class=Class,MetaClass=Engine.RenderDevice)\r\n"
            + "Preferences=(Caption=\"" + caption + "\",Parent=\"Rendering\",Class=" + cls + ",Immediate=True)\r\n\r\n[" + section + "]\r\nClassCaption=\"" + caption + "\"\r\n";
        try (OutputStream o = new FileOutputStream(f)) { o.write(t.getBytes("UTF-8")); }
    }

    /** The larger textures (docs/HD_TEXTURES.md), a folder HDTextures of packages named as the install's: 227 takes a package from the
     *  first of its Paths that has it and an .int from the last of its LangPaths. Without the folder the lines go. */
    static boolean hdPaths(Context c, IniFile ini) {
        boolean on = new File(game(c), "HDTextures").isDirectory();
        for (String key : new String[]{"Paths", "LangPaths"}) {
            List<String> v = ini.getAll("Core.System", key); if (v.isEmpty()) continue;
            v.removeIf(p -> p.replace('\\', '/').startsWith("../HDTextures/"));
            if (on && key.equals("Paths")) { v.add(0, "../HDTextures/*.utx"); v.add(0, "../HDTextures/*.u"); }
            else if (on) v.add("../HDTextures/*.<lang>");
            ini.setList("Core.System", key, v);
        }
        return on;
    }

    /** The saved games go to the player's folder: files/game/Save (the engine's ../Save) links to <data>/Save, which adb and file managers
     *  reach (the app's private storage is closed to them on a release build). Saves an earlier version left in the private folder are
     *  moved over first, never replacing a file already in <data>/Save (a differing one comes along as <name>.app-copy). If the data
     *  folder cannot be written, or anything is left behind that is not a plain file, the private folder stays as it is. */
    static void linkSaves(File data, File game, List<String> notes) {
        File priv = new File(game, "Save"), pub = new File(data, "Save");
        try {
            if (!pub.isDirectory() && !pub.mkdirs()) throw new IOException("cannot create " + pub);
            File probe = new File(pub, ".write-test");
            try (OutputStream o = new FileOutputStream(probe)) { o.write(0); }
            if (!probe.delete()) throw new IOException("cannot write in " + pub);
            if (!Files.isSymbolicLink(priv.toPath()) && priv.isDirectory()) {
                File[] fs = priv.listFiles(); int moved = 0;
                if (fs != null) for (File f : fs) {
                    if (!f.isFile()) continue;
                    File d = new File(pub, f.getName());
                    if (d.exists() && (d.length() != f.length() || !Arrays.equals(Files.readAllBytes(d.toPath()), Files.readAllBytes(f.toPath())))) d = new File(pub, f.getName() + ".app-copy");
                    if (!d.exists()) { Files.copy(f.toPath(), d.toPath()); if (d.length() != f.length()) { d.delete(); throw new IOException("copy of " + f + " is short"); } }
                    if (!f.delete()) throw new IOException("cannot remove " + f);
                    moved++;
                }
                if (!priv.delete()) throw new IOException(priv + " still holds something that is not a saved game");
                if (moved > 0) notes.add("saved games: " + moved + " moved from the app's private storage to " + pub);
            }
            link(pub, priv);
            notes.add("saved games: " + priv + " -> " + pub);
        } catch (Exception e) { notes.add("saved games stay in the app (" + e + ")"); }
    }

    /** Returns human-readable notes; throws only for hard errors. */
    /** Removes every symbolic link under d (never following one) and the folders that are then empty; real files stay. */
    static void unlinkTree(File d) {
        File[] fs = d.listFiles(); if (fs == null) return;
        for (File f : fs) {
            if (Files.isSymbolicLink(f.toPath())) f.delete();
            else if (f.isDirectory()) { unlinkTree(f); f.delete(); }                // (delete fails, as wanted, while something is in it)
        }
    }

    /** The folder named `name` in d, whatever its case (maps, MAPS, Maps), or null. */
    static File dirNoCase(File d, String name) {
        File f = new File(d, name); if (f.isDirectory()) return f;
        File[] l = d.listFiles(); if (l != null) for (File x : l) if (x.isDirectory() && x.getName().equalsIgnoreCase(name)) return x;
        return null;
    }

    /** Links every file under src into dst (folders are made; an existing one is used whatever its case). key: dst's path in the view,
     *  lower case. A name in `taken` is skipped, so is one where a real file lies; ends: only files ending so (null: all). */
    static int linkTree(File src, File dst, String key, Set<String> taken, String[] ends) throws Exception {
        File[] fs = src.listFiles(); if (fs == null) return 0;
        int n = 0; boolean made = dst.isDirectory();
        for (File f : fs) {
            String name = f.getName(), k = key + "/" + name.toLowerCase(Locale.ROOT);
            if (f.isDirectory()) {
                if (ends != null) continue;
                File sub = dirNoCase(dst, name);
                n += linkTree(f, sub != null ? sub : new File(dst, name), k, taken, null);
                continue;
            }
            if (ends != null) { boolean ok = false; for (String e : ends) if (k.endsWith(e)) ok = true; if (!ok) continue; }
            if (!taken.add(k)) continue;
            if (!made) { if (!dst.mkdirs() && !dst.isDirectory()) throw new IOException("cannot create " + dst); made = true; }
            File l = new File(dst, name);
            if (l.exists()) continue;                                                // a real file of the player's
            Os.symlink(f.getPath(), l.getPath()); n++;
        }
        return n;
    }

    /** Returns human-readable notes; throws only for hard errors. */
    public static List<String> prepare(Context c, File data) throws Exception {
        List<String> notes = new ArrayList<>();
        if (!EngineSetup.installed(c)) throw new IOException("the engine is not set up yet (the setup screen downloads " + EngineSetup.WHAT + ")");
        File nat = new File(c.getApplicationInfo().nativeLibraryDir), files = c.getFilesDir();
        File glibc = new File(files, "glibc"), gconv = new File(files, "gconv"), game = game(c), sys = sysArm(c), home = new File(files, "home");
        for (File d : new File[]{glibc, gconv, sys, new File(game, "System64"), home}) d.mkdirs();
        clearDir(glibc); clearDir(gconv); clearDir(sys);
        unlinkTree(game);                                                              // what earlier starts linked (an older app: whole folders)
        for (File d : new File[]{sys, new File(game, "System64")}) d.mkdirs();
        Set<String> taken = new HashSet<>(); final String sysKey = sys.getName().toLowerCase(Locale.ROOT);
        try (BufferedReader r = new BufferedReader(new InputStreamReader(c.getAssets().open(x86(c) ? "ue-payload-x86_64.txt" : "ue-payload.txt")))) {
            String l; int n = 0;
            while ((l = r.readLine()) != null) {
                String[] p = l.trim().split("\\s+"); if (p.length != 3) continue;
                link(new File(nat, p[1]), new File(p[0].equals("lib") ? glibc : p[0].equals("mod") ? sys : gconv, p[2])); n++;
                if (p[0].equals("mod")) taken.add(sysKey + "/" + p[2].toLowerCase(Locale.ROOT));
            }
            notes.add("payload: " + n + " files linked");
        }
        copy(c.getAssets().open("gconv-modules"), new File(gconv, "gconv-modules"));
        new File(sys, "Screenshots").mkdirs();                                                // 227 does not create it ("shot")
        // OldUnreal's patch: this device's engine into the working folder, its other folders under their own names
        int linked = 0; File engine = EngineSetup.dir(c); String arch = EngineSetup.archDir(c);
        linked += linkTree(new File(engine, arch), sys, sysKey, taken, null);
        File[] tops = engine.listFiles();
        if (tops != null) for (File t : tops) if (t.isDirectory() && !t.getName().equals(arch)) linked += linkTree(t, new File(game, t.getName()), t.getName().toLowerCase(Locale.ROOT), taken, null);
        notes.add("engine: " + linked + " files linked from " + engine);
        // the player's folder: what the patch did not bring
        linked = 0;
        for (String d : DATA_DIRS) {
            File src = dirNoCase(data, d);
            if (src != null) linked += linkTree(src, new File(game, d), d.toLowerCase(Locale.ROOT), taken, null); else notes.add("missing data folder: " + new File(data, d));
        }
        for (String d : OPTIONAL_DIRS) { File src = dirNoCase(data, d); if (src != null) linked += linkTree(src, new File(game, d), d.toLowerCase(Locale.ROOT), taken, null); }
        File psys = dirNoCase(data, "System");
        if (psys != null) linked += linkTree(psys, new File(game, "System"), "system", taken, SYSTEM_FILES);
        notes.add("data: " + linked + " files linked from " + data);
        linkSaves(data, game, notes);
        // The renderers the app runs, in the game's own list (Preferences > Video > Video Driver): NabGpuDrv has no .int of its own;
        // SoftDrv's ships with 227 (SystemLocalized/int), written here only when the player's data lacks it.
        writeInt(new File(sys, "NabGpuDrv.int"), "NabGpuDrv.NabGpuRenderDevice", "NabGpuRenderDevice", "GPU Rendering (NabGpuDrv)");
        // AXOpenGLDrv: the GPU renderer with per-pixel lighting (docs/RENDERERS.md); choosing it starts the game again in a new process
        writeInt(new File(sys, "AXOpenGLDrv.int"), "AXOpenGLDrv.NabGpuRenderDevice", "NabGpuRenderDevice", "GPU Rendering with pixel lighting (AXOpenGLDrv)");
        if (!new File(game, "SystemLocalized/int/SoftDrv.int").exists()) writeInt(new File(sys, "SoftDrv.int"), "SoftDrv.SoftwareRenderDevice", "SoftwareRenderDevice", "Software Rendering");
        // The Gamepad menu (Mod > Gamepad: sensitivity, dead zones, aim assist): the package where the ini's Paths=../System64/*.u
        // finds it, its .int (the Mod menu entry) in the working folder.
        copy(c.getAssets().open("engine/UGoldPad.u"), new File(game, "System64/UGoldPad.u"));
        copy(c.getAssets().open("engine/UGoldPad.int"), new File(sys, "UGoldPad.int"));
        // The classic menus (Mod > Menu Style; they build on UGoldPad)
        copy(c.getAssets().open("engine/UGoldMenus.u"), new File(game, "System64/UGoldMenus.u"));
        copy(c.getAssets().open("engine/UGoldMenus.int"), new File(sys, "UGoldMenus.int"));
        // what APKs 0.1.10 and 0.1.11 put here (Mod > Mesh Lighting, removed: the engine's own mesh lighting again)
        new File(game, "System64/UGoldLighting.u").delete(); new File(sys, "UGoldLighting.int").delete();
        return notes;
    }
}
