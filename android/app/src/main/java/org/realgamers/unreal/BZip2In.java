package org.realgamers.unreal;

import java.io.IOException;
import java.io.InputStream;

/**
 * A bzip2 decompressor (Android has none): OldUnreal's patch is a .tar.bz2, and the app unpacks it on the device (EngineSetup).
 * Reads one or more concatenated bzip2 streams and checks every block's and stream's CRC. Blocks written with the "randomised" flag
 * (bzip2 0.9.0 and older) are refused.
 */
final class BZip2In extends InputStream {
    private static final int[] CRC = new int[256];
    static { for (int i = 0; i < 256; i++) { int c = i << 24; for (int k = 0; k < 8; k++) c = (c & 0x80000000) != 0 ? (c << 1) ^ 0x04c11db7 : c << 1; CRC[i] = c; } }
    private static final int RUNA = 0, RUNB = 1, MAX_LEN = 20, GROUP_SIZE = 50;

    private final InputStream in;
    private long bits; private int nbits;                 // the bit reader: most significant bit first
    private long consumed;                                // compressed bytes read so far (the progress display)
    private int blockSize; private int[] tt;              // 100k..900k; the block (the inverse transform's vector)
    private int nblock, used, tPos, prev, run, repeat, repeatCh;
    private int blockCrc, storedBlockCrc, streamCrc;
    private boolean eof;
    // per block tables
    private final byte[] seqToUnseq = new byte[256], yy = new byte[256], selector = new byte[18002], selectorMtf = new byte[18002];
    private final byte[][] len = new byte[6][258];
    private final int[][] limit = new int[6][MAX_LEN + 3], base = new int[6][MAX_LEN + 3], perm = new int[6][258];
    private final int[] minLen = new int[6], unzftab = new int[256], cftab = new int[257];

    BZip2In(InputStream in) throws IOException { this.in = in; if (!startStream(true)) throw new IOException("not a bzip2 file"); nextBlock(); }

    long consumed() { return consumed; }

    private int bits(int n) throws IOException {
        while (nbits < n) { int b = in.read(); if (b < 0) throw new IOException("the bzip2 data ends too soon"); consumed++; bits = (bits << 8) | b; nbits += 8; }
        nbits -= n; return (int) ((bits >>> nbits) & ((1L << n) - 1));
    }

    /** "BZh1".."BZh9"; false at a clean end of the input (only when first is false). */
    private boolean startStream(boolean first) throws IOException {
        nbits = 0; bits = 0;
        int b = in.read();
        if (b < 0) { if (first) throw new IOException("empty bzip2 file"); return false; }
        consumed++;
        if (b != 'B') { if (first) return false; return false; }                    // trailing bytes after the last stream are ignored
        if (bits(8) != 'Z' || bits(8) != 'h') throw new IOException("not a bzip2 file");
        int level = bits(8) - '0'; if (level < 1 || level > 9) throw new IOException("bad bzip2 block size");
        blockSize = level * 100000; if (tt == null || tt.length < blockSize) tt = new int[blockSize];
        streamCrc = 0; return true;
    }

    /** Reads the next block into tt; at the end of the last stream sets eof. */
    private void nextBlock() throws IOException {
        for (;;) {
            int hi = bits(24), lo = bits(24);
            if (hi == 0x314159 && lo == 0x265359) break;
            if (hi != 0x177245 || lo != 0x385090) throw new IOException("bad bzip2 block header");
            int stored = (bits(16) << 16) | bits(16);
            if (stored != streamCrc) throw new IOException("bzip2 stream checksum mismatch");
            if (!startStream(false)) { eof = true; return; }
        }
        storedBlockCrc = (bits(16) << 16) | bits(16);
        if (bits(1) != 0) throw new IOException("randomised bzip2 blocks are not supported");
        int origPtr = bits(24);
        int inUse16 = bits(16), nInUse = 0;
        for (int i = 0; i < 16; i++) if ((inUse16 & (0x8000 >> i)) != 0) {
            int m = bits(16);
            for (int j = 0; j < 16; j++) if ((m & (0x8000 >> j)) != 0) seqToUnseq[nInUse++] = (byte) (i * 16 + j);
        }
        if (nInUse == 0) throw new IOException("bad bzip2 block (no symbols)");
        int alpha = nInUse + 2, nGroups = bits(3), nSel = bits(15);
        if (nGroups < 2 || nGroups > 6 || nSel < 1) throw new IOException("bad bzip2 block (groups)");
        for (int i = 0; i < nSel; i++) {
            int j = 0; while (bits(1) == 1) { if (++j >= nGroups) throw new IOException("bad bzip2 block (selector)"); }
            if (i < selectorMtf.length) selectorMtf[i] = (byte) j;
        }
        if (nSel > selector.length) nSel = selector.length;
        byte[] pos = new byte[6]; for (int i = 0; i < nGroups; i++) pos[i] = (byte) i;
        for (int i = 0; i < nSel; i++) {
            int v = selectorMtf[i]; byte t = pos[v];
            for (; v > 0; v--) pos[v] = pos[v - 1];
            pos[0] = t; selector[i] = t;
        }
        for (int t = 0; t < nGroups; t++) {
            int cur = bits(5);
            for (int i = 0; i < alpha; i++) {
                for (;;) {
                    if (cur < 1 || cur > MAX_LEN) throw new IOException("bad bzip2 block (code length)");
                    if (bits(1) == 0) break;
                    if (bits(1) == 0) cur++; else cur--;
                }
                len[t][i] = (byte) cur;
            }
            int mn = 32, mx = 0;
            for (int i = 0; i < alpha; i++) { if (len[t][i] > mx) mx = len[t][i]; if (len[t][i] < mn) mn = len[t][i]; }
            minLen[t] = mn; decodeTables(limit[t], base[t], perm[t], len[t], mn, mx, alpha);
        }
        // the Huffman-coded, move-to-front and run-length coded block
        final int eob = nInUse + 1;
        for (int i = 0; i < 256; i++) { yy[i] = (byte) i; unzftab[i] = 0; }
        int n = 0, groupNo = -1, groupPos = 0, gt = 0;
        int sym;
        { if (++groupNo >= nSel) throw new IOException("bad bzip2 block (selectors)"); groupPos = GROUP_SIZE; gt = selector[groupNo]; groupPos--; sym = symbol(gt); }
        while (sym != eob) {
            if (sym == RUNA || sym == RUNB) {
                int es = 0, w = 1;
                do {
                    if (w > 2 * 1024 * 1024) throw new IOException("bad bzip2 block (run)");
                    es += sym == RUNA ? w : 2 * w; w <<= 1;
                    if (groupPos == 0) { if (++groupNo >= nSel) throw new IOException("bad bzip2 block (selectors)"); groupPos = GROUP_SIZE; gt = selector[groupNo]; }
                    groupPos--; sym = symbol(gt);
                } while (sym == RUNA || sym == RUNB);
                int uc = seqToUnseq[yy[0] & 0xff] & 0xff;
                unzftab[uc] += es;
                if (n + es > blockSize) throw new IOException("bad bzip2 block (too long)");
                while (es-- > 0) tt[n++] = uc;
            } else {
                if (n >= blockSize) throw new IOException("bad bzip2 block (too long)");
                int nn = sym - 1; byte t = yy[nn];
                System.arraycopy(yy, 0, yy, 1, nn); yy[0] = t;
                int uc = seqToUnseq[t & 0xff] & 0xff;
                unzftab[uc]++; tt[n++] = uc;
                if (groupPos == 0) { if (++groupNo >= nSel) throw new IOException("bad bzip2 block (selectors)"); groupPos = GROUP_SIZE; gt = selector[groupNo]; }
                groupPos--; sym = symbol(gt);
            }
        }
        if (origPtr >= n) throw new IOException("bad bzip2 block (pointer)");
        cftab[0] = 0; for (int i = 1; i <= 256; i++) cftab[i] = cftab[i - 1] + unzftab[i - 1];
        for (int i = 0; i < n; i++) { int uc = tt[i] & 0xff; tt[cftab[uc]++] |= i << 8; }
        tPos = tt[origPtr] >>> 8; nblock = n; used = 0; prev = -1; run = 0; repeat = 0; blockCrc = -1;
    }

    private int symbol(int gt) throws IOException {
        int zn = minLen[gt], zvec = bits(zn); int[] lim = limit[gt];
        while (zvec > lim[zn]) { if (++zn > MAX_LEN) throw new IOException("bad bzip2 block (code)"); zvec = (zvec << 1) | bits(1); }
        int i = zvec - base[gt][zn];
        if (i < 0 || i >= 258) throw new IOException("bad bzip2 block (code)");
        return perm[gt][i];
    }

    private static void decodeTables(int[] limit, int[] base, int[] perm, byte[] length, int minLen, int maxLen, int alpha) {
        int pp = 0;
        for (int i = minLen; i <= maxLen; i++) for (int j = 0; j < alpha; j++) if (length[j] == i) perm[pp++] = j;
        for (int i = 0; i < base.length; i++) { base[i] = 0; limit[i] = 0; }
        for (int i = 0; i < alpha; i++) base[length[i] + 1]++;
        for (int i = 1; i < base.length; i++) base[i] += base[i - 1];
        int vec = 0;
        for (int i = minLen; i <= maxLen; i++) { vec += base[i + 1] - base[i]; limit[i] = vec - 1; vec <<= 1; }
        for (int i = minLen + 1; i <= maxLen; i++) base[i] = ((limit[i - 1] + 1) << 1) - base[i];
    }

    private void endBlock() throws IOException {
        blockCrc = ~blockCrc;
        if (blockCrc != storedBlockCrc) throw new IOException("bzip2 block checksum mismatch");
        streamCrc = ((streamCrc << 1) | (streamCrc >>> 31)) ^ blockCrc;
        nextBlock();
    }

    @Override public int read() throws IOException { byte[] b = new byte[1]; return read(b, 0, 1) < 0 ? -1 : b[0] & 0xff; }

    @Override public int read(byte[] out, int off, int want) throws IOException {
        if (want == 0) return 0;
        int n = 0, crc = blockCrc;
        while (n < want) {
            if (repeat > 0) {
                int k = Math.min(repeat, want - n); byte c = (byte) repeatCh;
                for (int i = 0; i < k; i++) { out[off + n++] = c; crc = (crc << 8) ^ CRC[(crc >>> 24) ^ repeatCh]; }
                repeat -= k; continue;
            }
            if (eof) break;
            if (used == nblock) { blockCrc = crc; endBlock(); crc = blockCrc; continue; }
            tPos = tt[tPos]; int ch = tPos & 0xff; tPos >>>= 8; used++;
            if (run == 4) { repeat = ch; repeatCh = prev; run = 0; prev = -1; continue; }   // after four equal bytes: how many more follow
            if (ch == prev) run++; else { run = 1; prev = ch; }
            out[off + n++] = (byte) ch; crc = (crc << 8) ^ CRC[(crc >>> 24) ^ ch];
        }
        blockCrc = crc;
        return n == 0 ? -1 : n;
    }

    @Override public void close() throws IOException { in.close(); }
}
