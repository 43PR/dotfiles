#!/usr/bin/env python3
"""Generate the Dot-cursors Xcursor theme (black dot, white outline).

Usage: gen-dot-cursor.py [output_dir]
Default output: ~/.local/share/icons/Dot-cursors
Only the arrow cursors are dots; everything else inherits Adwaita.
"""
import math
import os
import struct
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.local/share/icons/Dot-cursors")
SIZES = list(range(16, 65))   # every size, so every slider step changes the dot
DOT_RATIO = 0.56              # dot diameter as a fraction of the cursor size
OUTLINE = 0.07                # outline width as a fraction of the cursor size
SS = 6                        # supersampling per axis


def render(n):
    c = n / 2.0
    R = n * DOT_RATIO / 2.0
    Ri = R - max(1.3, n * OUTLINE)
    px = bytearray()
    for y in range(n):
        for x in range(n):
            a = r = 0
            for sy in range(SS):
                for sx in range(SS):
                    d = math.hypot(x + (sx + .5) / SS - c, y + (sy + .5) / SS - c)
                    if d <= Ri:
                        a += 1
                    elif d <= R:
                        a += 1
                        r += 1
            cnt = SS * SS
            A = round(a / cnt * 255)
            V = round(r / cnt * 255)
            px += bytes([V, V, V, A])  # BGRA, premultiplied
    return bytes(px)


chunks = []
for n in SIZES:
    h = n // 2
    chunks.append(struct.pack("<IIIIIIIII", 36, 0xfffd0002, n, 1, n, n, h, h, 50) + render(n))

ntoc = len(chunks)
pos = 16 + 12 * ntoc
toc = b""
body = b""
for n, data in zip(SIZES, chunks):
    toc += struct.pack("<III", 0xfffd0002, n, pos + len(body))
    body += data

cdir = os.path.join(OUT, "cursors")
os.makedirs(cdir, exist_ok=True)
with open(os.path.join(cdir, "default"), "wb") as f:
    f.write(b"Xcur" + struct.pack("<III", 16, 0x10000, ntoc) + toc + body)
for name in ("left_ptr", "arrow", "top_left_arrow"):
    p = os.path.join(cdir, name)
    if os.path.lexists(p):
        os.remove(p)
    os.symlink("default", p)
with open(os.path.join(OUT, "index.theme"), "w") as f:
    f.write("[Icon Theme]\nName=Dot-cursors\nComment=Black dot with a white outline\nInherits=Adwaita\n")
print("Dot-cursors written to", OUT)
