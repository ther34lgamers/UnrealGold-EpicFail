package org.realgamers.unreal;

import android.content.Context;
import android.util.Log;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.security.MessageDigest;

/**
 * The engine, as on the desktop: the app carries none of OldUnreal's files. The first start downloads OldUnreal's 227k patch for Linux
 * from OldUnreal's release page, checks its SHA-256 against the pinned value (assets/oldunreal.txt: the 227k-linux line of
 * packaging/setup/oldunreal.manifest), and unpacks what this device needs into the app's private storage:
 *
 *   files/engine/SystemARM64 (or System64)   the engine for this device's CPU (the other one is left out but for System64's ini templates;
 *                                            so are the editor and the OpenGL devices, which cannot run inside the app)
 *   files/engine/System, Maps, Textures ...  227k's packages, ini templates and newer data files (System without the 32-bit engine)
 *   files/engine/.ou-stamp                   what was installed: "<key> <sha256>"
 *
 * GameLayout lays the game's folder out from it, the app's own libraries and the player's Unreal Gold folder. The download continues
 * where it stopped; nothing of it is used before the checksum matches; the archive is deleted after unpacking.
 * One run at a time, on its own thread; the setup screen polls step, percent, detail and error.
 */
final class EngineSetup {
    static final String TAG = "UESETUP", WHAT = "OldUnreal's Unreal 227k_15 patch", LICENSE_URL = "https://github.com/OldUnreal/Unreal-testing/blob/master/LICENSE.md";
    static final String[] SKIP = {"OpenGLDrv.so", "XOpenGLDrv.so", "Editor.so"};      // GL devices cannot run in the glibc process; no editor

    static volatile boolean running, cancel;
    static volatile String step = "", detail = "", error;
    static volatile int percent;

    String key, file, sha, url; long size;

    static EngineSetup pinned(Context c) throws IOException {
        try (BufferedReader r = new BufferedReader(new InputStreamReader(c.getAssets().open("oldunreal.txt"), StandardCharsets.UTF_8))) {
            String l;
            while ((l = r.readLine()) != null) {
                String[] p = l.trim().split("\\s+"); if (p.length != 6 || l.startsWith("#")) continue;
                EngineSetup e = new EngineSetup(); e.key = p[0]; e.file = p[1]; e.sha = p[2]; e.size = Long.parseLong(p[3]); e.url = p[5];
                if (!e.url.startsWith("https://")) throw new IOException("the pinned download is not https");
                return e;
            }
        }
        throw new IOException("assets/oldunreal.txt names no download");
    }

    static File dir(Context c) { return new File(c.getFilesDir(), "engine"); }
    /** The patch's folder with this device's engine. */
    static String archDir(Context c) { return GameLayout.x86(c) ? "System64" : "SystemARM64"; }
    static File archFolder(Context c) { return new File(dir(c), archDir(c)); }
    /** An ini template of 227k: System64's on every device (227k's SystemARM64 has none, and System's is the 32-bit engine's, without
     *  the ../System64/*.u path our script packages are found by), else System's. */
    static File template(Context c, String name) { File f = new File(dir(c), "System64/" + name); return f.isFile() ? f : new File(dir(c), "System/" + name); }
    static long megabytes(Context c) { try { return pinned(c).size / 1048576; } catch (IOException e) { return 125; } }

    /** The pinned patch is unpacked for this device. */
    static boolean installed(Context c) {
        try {
            EngineSetup e = pinned(c); File stamp = new File(dir(c), ".ou-stamp");
            return stamp.isFile() && new String(Files.readAllBytes(stamp.toPath()), StandardCharsets.UTF_8).trim().equals(e.key + " " + e.sha)
                && new File(archFolder(c), GameLayout.exe(c, "unreal-bin")).isFile() && template(c, "DefaultLinux.ini").isFile();
        } catch (IOException e) { return false; }
    }

    /** Starts the download and setup unless one is running. */
    static synchronized void start(Context context) {
        if (running) return;
        final Context c = context.getApplicationContext();
        running = true; cancel = false; error = null; step = "Starting"; detail = ""; percent = 0;
        new Thread(() -> {
            try { pinned(c).run(c); }
            catch (Cancelled e) { error = "Cancelled. The download continues where it stopped."; }
            catch (Throwable t) { Log.e(TAG, "setup failed", t); error = t instanceof IOException && t.getMessage() != null ? t.getMessage() : t.toString(); }
            finally { running = false; }
        }, "ue-engine-setup").start();
    }

    static final class Cancelled extends IOException { }
    static void check() throws Cancelled { if (cancel) throw new Cancelled(); }
    static void at(String s) { step = s; detail = ""; percent = 0; Log.i(TAG, s); }
    static String mb(long b) { return String.format(java.util.Locale.US, "%.1f", b / 1048576.0); }

    void run(Context c) throws IOException {
        File files = c.getFilesDir(), cache = new File(files, "download"), archive = new File(cache, file), part = new File(cache, file + ".part");
        File fresh = new File(files, "engine.new"), engine = dir(c);
        if (!cache.isDirectory() && !cache.mkdirs()) throw new IOException("Cannot create " + cache);
        long need = size * 7 / 2 - (part.isFile() ? part.length() : 0);                 // the archive and what is unpacked from it
        if (files.getUsableSpace() < need) throw new IOException("Not enough free storage: the engine needs about " + need / 1048576 + " MB while it is set up (about 250 MB afterwards).");
        at("Step 1 of 3: downloading " + WHAT);
        if (!(archive.isFile() && archive.length() == size)) { download(part); if (!part.renameTo(archive)) throw new IOException("Cannot rename " + part); }
        at("Step 2 of 3: checking the download");
        String got = sha256(archive);
        if (!got.equals(sha)) { archive.delete(); throw new IOException("The download does not match OldUnreal's published checksum (got " + got + "). Try again; if it stays, the app needs an update."); }
        at("Step 3 of 3: unpacking");
        deleteTree(fresh);
        final String other = GameLayout.x86(c) ? "SystemARM64" : "System64", mine = archDir(c);
        TarBz2.Filter filter = name -> {
            int s = name.indexOf('/'); String top = s < 0 ? name : name.substring(0, s), base = name.substring(name.lastIndexOf('/') + 1);
            if (top.equals(other)) return s < 0 || (other.equals("System64") && base.endsWith(".ini"));   // of the other CPU's engine only the ini templates
            if (top.equals("System") && s >= 0 && isBinary(base)) return false;         // the 32-bit engine
            if (top.equals(mine)) for (String x : SKIP) if (base.equals(x)) return false;
            return true;
        };
        int n;
        try (InputStream in = new FileInputStream(archive)) {
            n = TarBz2.extract(in, fresh, filter, (bytes, entries) -> { check(); percent = (int) (bytes * 100 / size); detail = entries + " files"; });
        } catch (Cancelled e) { deleteTree(fresh); throw e; }
        catch (IOException e) { deleteTree(fresh); archive.delete(); throw new IOException("Could not unpack the download: " + e.getMessage(), e); }
        if (!new File(fresh, mine + "/" + GameLayout.exe(c, "unreal-bin")).isFile()) { deleteTree(fresh); throw new IOException("The download has no engine for this device (" + mine + ")."); }
        try (OutputStream o = new FileOutputStream(new File(fresh, ".ou-stamp"))) { o.write((key + " " + sha + "\n").getBytes(StandardCharsets.UTF_8)); }
        deleteTree(engine);
        if (!fresh.renameTo(engine)) throw new IOException("Cannot install into " + engine);
        deleteTree(cache);
        percent = 100; detail = n + " files"; step = "The engine is set up."; Log.i(TAG, "engine set up: " + n + " entries in " + engine);
    }

    static boolean isBinary(String base) { return base.endsWith(".so") || base.contains(".so.") || base.startsWith("ucc-bin-") || base.startsWith("unreal-bin-"); }

    /** url -> part, continuing a partial file; three tries. */
    void download(File part) throws IOException {
        IOException last = null;
        for (int attempt = 0; attempt < 3; attempt++) {
            check();
            long have = part.isFile() ? part.length() : 0;
            if (have == size) return;
            if (have > size) { part.delete(); have = 0; }                                 // a damaged, too long file: start again
            try {
                HttpURLConnection h = open(url, have);
                try {
                    int code = h.getResponseCode();
                    if (code == 416) { part.delete(); continue; }
                    if (code != 200 && code != 206) throw new IOException("The download failed: HTTP " + code + " from " + new URL(url).getHost());
                    boolean append = code == 206;
                    if (!append) have = 0;
                    try (InputStream in = h.getInputStream(); OutputStream out = new FileOutputStream(part, append)) {
                        byte[] buf = new byte[1 << 16]; int k;
                        while ((k = in.read(buf)) > 0) {
                            check(); out.write(buf, 0, k); have += k;
                            if (have > size) throw new IOException("The download is larger than OldUnreal's published file.");
                            percent = (int) (have * 100 / size); detail = mb(have) + " of " + mb(size) + " MB";
                        }
                    }
                } finally { h.disconnect(); }
                if (part.length() == size) return;
                last = new IOException("The download stopped early.");
            } catch (Cancelled e) { throw e; }
            catch (IOException e) { last = e; Log.w(TAG, "download attempt " + (attempt + 1) + " failed", e); }
            try { Thread.sleep(2000); } catch (InterruptedException e) { throw new Cancelled(); }
        }
        throw new IOException("The download failed. Check the internet connection and try again: it continues where it stopped.\n(" + (last == null ? "no data" : last.getMessage() == null ? last.toString() : last.getMessage()) + ")");
    }

    /** A GET that follows redirects itself (GitHub sends the file from another host), https only. */
    static HttpURLConnection open(String url, long from) throws IOException {
        for (int hop = 0; hop < 6; hop++) {
            URL u = new URL(url);
            if (!"https".equals(u.getProtocol())) throw new IOException("The download was redirected away from https.");
            HttpURLConnection h = (HttpURLConnection) u.openConnection();
            h.setInstanceFollowRedirects(false); h.setConnectTimeout(20000); h.setReadTimeout(30000);
            h.setRequestProperty("User-Agent", "UnrealGold-Android"); h.setRequestProperty("Accept-Encoding", "identity");
            if (from > 0) h.setRequestProperty("Range", "bytes=" + from + "-");
            int code = h.getResponseCode();
            if (code == 301 || code == 302 || code == 303 || code == 307 || code == 308) {
                String to = h.getHeaderField("Location"); h.disconnect();
                if (to == null) throw new IOException("The download was redirected to nowhere.");
                url = new URL(u, to).toString(); continue;
            }
            return h;
        }
        throw new IOException("The download was redirected too often.");
    }

    String sha256(File f) throws IOException {
        try (InputStream in = new FileInputStream(f)) {
            MessageDigest d = MessageDigest.getInstance("SHA-256"); byte[] buf = new byte[1 << 16]; int k; long done = 0;
            while ((k = in.read(buf)) > 0) { check(); d.update(buf, 0, k); done += k; percent = (int) (done * 100 / Math.max(1, f.length())); }
            StringBuilder s = new StringBuilder(); for (byte b : d.digest()) s.append(String.format("%02x", b));
            return s.toString();
        } catch (java.security.NoSuchAlgorithmException e) { throw new IOException(e); }
    }

    /** Deletes a folder and what is in it; a symbolic link is removed, never followed. */
    static void deleteTree(File f) {
        if (!Files.isSymbolicLink(f.toPath())) { File[] l = f.listFiles(); if (l != null) for (File x : l) deleteTree(x); }
        f.delete();
    }
}
