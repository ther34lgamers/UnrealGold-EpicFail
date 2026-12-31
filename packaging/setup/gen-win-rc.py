#!/usr/bin/env python3
"""Version information for our Windows programs (for llvm-rc).

  gen-win-rc.py <out folder> <tag> <product> <exe name> <icon.png>   launcher.rc, with the icon and the manifest beside it
  gen-win-rc.py <out.rc> <version> <description> <dll name>          a library's: version information only

A program without version information, icon or manifest looks to virus scanners like something put together to hide what it is. This
says what it is and who makes it, and that the launcher needs no administrator rights (asInvoker)."""
import os, re, struct, sys
COMPANY, RIGHTS = "the real gamers", "Copyright (c) 2026 the real gamers"

def version_info(tag, dll, text):
    n = ",".join(map(str, ([int(n) for n in re.findall(r"\d+", tag)] + [0] * 4)[:4]))
    return (f'1 VERSIONINFO\nFILEVERSION {n}\nPRODUCTVERSION {n}\nFILEOS 0x40004\nFILETYPE {2 if dll else 1}\nBEGIN\n'
            '  BLOCK "StringFileInfo"\n  BEGIN\n    BLOCK "040904B0"\n    BEGIN\n' + "".join(f'      VALUE "{k}", "{s}"\n' for k, s in text.items())
            + '    END\n  END\n  BLOCK "VarFileInfo"\n  BEGIN\n    VALUE "Translation", 0x409, 1200\n  END\nEND\n')

if len(sys.argv) == 5:
    out, tag, what, dll = sys.argv[1:]
    with open(out, "w") as f:
        f.write(version_info(tag, True, {"CompanyName": COMPANY, "FileDescription": what, "FileVersion": tag, "OriginalFilename": dll, "ProductName": what, "ProductVersion": tag}))
    sys.exit()
out, tag, product, exe, png = sys.argv[1:6]
d = open(png, "rb").read()
if d[:8] != b"\x89PNG\r\n\x1a\n": sys.exit(f"{png} is not a PNG")
w, h = struct.unpack(">II", d[16:24])
if max(w, h) > 256: sys.exit(f"{png}: {w}x{h}, an icon has at most 256x256")
with open(os.path.join(out, "launcher.ico"), "wb") as f:      # one picture, kept as PNG (Windows Vista or newer)
    f.write(struct.pack("<HHH", 0, 1, 1) + struct.pack("<BBBBHHII", w % 256, h % 256, 0, 0, 1, 32, len(d), 22) + d)
with open(os.path.join(out, "launcher.manifest"), "w") as f:
    f.write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">\n'
            '  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v3"><security><requestedPrivileges>\n'
            '    <requestedExecutionLevel level="asInvoker" uiAccess="false"/>\n  </requestedPrivileges></security></trustInfo>\n</assembly>\n')
text = {"CompanyName": COMPANY, "FileDescription": f"{product} launcher (community port)", "FileVersion": tag, "InternalName": "launcher",
        "LegalCopyright": RIGHTS, "OriginalFilename": exe, "ProductName": f"{product} (community port)", "ProductVersion": tag}
with open(os.path.join(out, "launcher.rc"), "w") as f:
    f.write('1 ICON "launcher.ico"\n1 24 "launcher.manifest"\n' + version_info(tag, False, text))
