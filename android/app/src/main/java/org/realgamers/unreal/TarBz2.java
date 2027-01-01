package org.realgamers.unreal;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;

/**
 * Unpacks a .tar.bz2 (OldUnreal's patch for Linux) into a folder: plain files, folders and symbolic links to a file in the same folder
 * (libSDL3.so.0 -> libSDL3-3.0.so.0). Names that would leave the folder are refused. No Android classes: it also runs on a PC
 * (the build's test).
 */
final class TarBz2 {
    interface Filter { boolean wanted(String name); }                        // name: the entry's path with forward slashes, no leading ./
    interface Progress { void at(long compressedBytes, int entries) throws IOException; }   // may throw to stop (Cancel)

    /** Returns the number of files, folders and links written. */
    static int extract(InputStream bz2, File dest, Filter filter, Progress progress) throws IOException {
        BZip2In in = new BZip2In(new BufferedInputStream(bz2, 1 << 16));
        byte[] h = new byte[512], buf = new byte[1 << 16];
        String longName = null, longLink = null; int written = 0, seen = 0;
        for (;;) {
            if (!readFully(in, h, 512)) break;                                 // (an archive without the two empty blocks at its end)
            boolean empty = true; for (byte b : h) if (b != 0) { empty = false; break; }
            if (empty) break;
            long sum = 0; for (int i = 0; i < 512; i++) sum += i >= 148 && i < 156 ? 32 : h[i] & 0xff;
            if (sum != octal(h, 148, 8)) throw new IOException("the archive is damaged (a tar header's checksum)");
            long size = octal(h, 124, 12); int type = h[156] & 0xff;
            String name = text(h, 0, 100), link = text(h, 157, 100);
            if (text(h, 257, 5).equals("ustar") && h[345] != 0) name = text(h, 345, 155) + "/" + name;
            if (type == 'L' || type == 'K' || type == 'x' || type == 'g') {       // a long name, a long link target, pax headers
                if (size > 1 << 20) throw new IOException("the archive is damaged (a header of " + size + " bytes)");
                byte[] d = new byte[(int) size]; if (!readFully(in, d, d.length)) throw new EOFException("the archive ends too soon");
                skip(in, pad(size), buf);
                if (type == 'L') longName = text(d, 0, d.length);
                else if (type == 'K') longLink = text(d, 0, d.length);
                else if (type == 'x') {                                          // "<length> key=value\n" records
                    for (String rec : new String(d, StandardCharsets.UTF_8).split("\n")) {
                        int sp = rec.indexOf(' '), eq = rec.indexOf('='); if (sp < 0 || eq < sp) continue;
                        String k = rec.substring(sp + 1, eq), v = rec.substring(eq + 1);
                        if (k.equals("path")) longName = v; else if (k.equals("linkpath")) longLink = v;
                    }
                }
                continue;
            }
            if (longName != null) { name = longName; longName = null; }
            if (longLink != null) { link = longLink; longLink = null; }
            while (name.startsWith("./")) name = name.substring(2);
            while (name.endsWith("/")) name = name.substring(0, name.length() - 1);
            seen++;
            boolean dir = type == '5', file = type == '0' || type == 0 || type == '7', sym = type == '2';
            if (name.isEmpty() || !(dir || file || sym) || !filter.wanted(name)) { skip(in, size + pad(size), buf); continue; }
            if (name.startsWith("/") || name.contains("\\")) throw new IOException("the archive names a file outside its folder: " + name);
            for (String part : name.split("/")) if (part.equals("..") || part.isEmpty()) throw new IOException("the archive names a file outside its folder: " + name);
            File out = new File(dest, name);
            if (dir) { mkdirs(out); skip(in, size + pad(size), buf); }
            else if (sym) {
                if (link.isEmpty() || link.contains("/") || link.equals("..") || link.equals(".")) throw new IOException("the archive has a link that leaves its folder: " + name + " -> " + link);
                mkdirs(out.getParentFile()); Files.deleteIfExists(out.toPath());
                Files.createSymbolicLink(out.toPath(), new File(link).toPath());
                skip(in, size + pad(size), buf);
            } else {
                mkdirs(out.getParentFile());
                try (OutputStream o = new FileOutputStream(out)) {
                    long left = size;
                    while (left > 0) {
                        int k = in.read(buf, 0, (int) Math.min(buf.length, left)); if (k < 0) throw new EOFException("the archive ends too soon");
                        o.write(buf, 0, k); left -= k;
                        if (progress != null) progress.at(in.consumed(), seen);
                    }
                }
                if ((octal(h, 100, 8) & 0100) != 0) out.setExecutable(true, true);
                skip(in, pad(size), buf);
            }
            written++;
            if (progress != null) progress.at(in.consumed(), seen);
        }
        while (in.read(buf, 0, buf.length) >= 0) { }                             // to the end: the last block's and the stream's checksum
        return written;
    }

    private static void mkdirs(File d) throws IOException { if (d != null && !d.isDirectory() && !d.mkdirs() && !d.isDirectory()) throw new IOException("cannot create " + d); }
    private static long pad(long size) { return (512 - size % 512) % 512; }
    private static boolean readFully(InputStream in, byte[] b, int n) throws IOException {
        int have = 0;
        while (have < n) { int k = in.read(b, have, n - have); if (k < 0) { if (have == 0) return false; throw new EOFException("the archive ends too soon"); } have += k; }
        return true;
    }
    private static void skip(InputStream in, long n, byte[] buf) throws IOException {
        while (n > 0) { int k = in.read(buf, 0, (int) Math.min(buf.length, n)); if (k < 0) throw new EOFException("the archive ends too soon"); n -= k; }
    }
    private static String text(byte[] b, int off, int max) {
        int n = 0; while (n < max && b[off + n] != 0) n++;
        return new String(b, off, n, StandardCharsets.UTF_8);
    }
    private static long octal(byte[] b, int off, int n) throws IOException {
        if ((b[off] & 0x80) != 0) { long v = b[off] & 0x7f; for (int i = 1; i < n; i++) v = (v << 8) | (b[off + i] & 0xff); return v; }   // GNU's binary sizes
        long v = 0;
        for (int i = 0; i < n; i++) { int c = b[off + i]; if (c == 0 || c == ' ') { if (v == 0 && c == ' ') continue; break; } if (c < '0' || c > '7') throw new IOException("the archive is damaged (a tar number)"); v = v * 8 + (c - '0'); }
        return v;
    }

    /** PC test: TarBz2 <archive.tar.bz2> <dest> [excluded top folder ...] */
    public static void main(String[] a) throws IOException {
        java.util.Set<String> no = new java.util.HashSet<>(java.util.Arrays.asList(a).subList(2, a.length));
        long t = System.currentTimeMillis();
        try (InputStream in = new FileInputStream(a[0])) {
            int n = extract(in, new File(a[1]), name -> !no.contains(name.split("/")[0]), null);
            System.out.println(n + " entries in " + (System.currentTimeMillis() - t) + " ms");
        }
    }
}
