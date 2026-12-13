#!/usr/bin/env python3
"""Adds an I-beam (typing) and a small ringed dot (clickable) to Dot-cursors."""
import math, os, shutil, struct, sys

icons = os.path.expanduser("~/.local/share/icons")
src = f"{icons}/Dot-cursors"
backup = os.path.expanduser("~/Dot-cursors.backup")  # outside icons, so it is not listed
IMAGE = 0xfffd0002

def load(path):
    d = open(path, "rb").read()
    images = {}
    for i in range(struct.unpack_from("<I", d, 12)[0]):
        kind, size, pos = struct.unpack_from("<3I", d, 16 + 12 * i)
        if kind == IMAGE and size not in images:  # first frame of each size
            w, h = struct.unpack_from("<2I", d, pos + 16)
            images[size] = (w, h, struct.unpack_from(f"<{w*h}I", d, pos + 36))
    return images

def measure(w, h, px):
    solid = [(i % w, i // w) for i, p in enumerate(px) if p >> 24 > 128]
    xs, ys = [x for x, _ in solid], [y for _, y in solid]
    radius = (max(xs) - min(xs) + 1) / 2
    cx, cy = (min(xs) + max(xs)) // 2, (min(ys) + max(ys)) // 2
    def rgb(x):
        p = px[cy * w + x]
        a = p >> 24
        return tuple(min(255, ((p >> s) & 255) * 255 // a) for s in (16, 8, 0))
    fill, edge = rgb(cx), rgb(min(xs))
    if sum(abs(a - b) for a, b in zip(fill, edge)) < 90:  # no visible outline
        edge = (0, 0, 0) if sum(fill) > 382 else (255, 255, 255)
    return radius, fill, edge

def render(n, dist, fill, edge, line):
    """dist(x, y) is the distance outside the shape (<= 0 means inside)."""
    out, c = [], n // 2
    for y in range(n):
        for x in range(n):
            acc = [0, 0, 0, 0]
            for sy in range(4):
                for sx in range(4):
                    d = dist(x - c + (sx + .5) / 4 - .5, y - c + (sy + .5) / 4 - .5)
                    col = fill if d <= 0 else edge if d <= line else None
                    if col:
                        for k, v in enumerate((255,) + col):
                            acc[k] += v
            a, r, g, b = (v // 16 for v in acc)
            out.append(a << 24 | r << 16 | g << 8 | b)
    return out

def save(path, frames):
    head = struct.pack("<4s3I", b"Xcur", 16, 0x10000, len(frames))
    pos, toc, body = 16 + 12 * len(frames), b"", b""
    for size, n, px in frames:
        chunk = struct.pack("<9I", 36, IMAGE, size, 1, n, n, n // 2, n // 2, 0)
        chunk += struct.pack(f"<{n*n}I", *px)
        toc += struct.pack("<3I", IMAGE, size, pos + len(body))
        body += chunk
    with open(path, "wb") as f:
        f.write(head + toc + body)

if not os.path.isfile(f"{src}/cursors/default"):
    sys.exit(f"Not found: {src}/cursors/default")
if not os.path.exists(backup):
    shutil.copytree(src, backup, symlinks=True)

text, hand = [], []
for size, image in sorted(load(f"{src}/cursors/default").items()):
    r, fill, edge = measure(*image)
    line = max(1.0, size / 24)
    half_h, half_w = max(r * 1.6, size * .36), max(.6, size / 32)
    gap = max(1.0, size / 32)
    outer = r + gap + line * .75
    n = 2 * math.ceil(max(half_h, outer) + line + 1) + 1

    def beam(x, y):
        return math.hypot(max(abs(x) - half_w, 0), max(abs(y) - half_h, 0))
    text.append((size, n, render(n, beam, fill, edge, line)))

    dot = render(n, lambda x, y: math.hypot(x, y) - r, fill, edge, line)
    ring = render(n, lambda x, y: abs(math.hypot(x, y) - outer) - line / 4,
                  fill, edge, line * .6)
    # keep the ring, then draw the dot over it
    merged = []
    for top, under in zip(dot, ring):
        inv = 255 - (top >> 24)
        merged.append(sum(min(255, ((top >> s) & 255) + ((under >> s) & 255) * inv // 255) << s
                          for s in (24, 16, 8, 0)))
    hand.append((size, n, merged))

for name, frames, aliases in (
    ("text", text, ["xterm", "ibeam"]),
    ("pointer", hand, ["hand", "hand1", "hand2", "pointing_hand",
                       "9d800788f1b08800ae810202380a0822",
                       "e29285e634086352946a0e7090d73106"]),
):
    for n in [name] + aliases:
        p = f"{src}/cursors/{n}"
        if os.path.lexists(p):
            os.remove(p)
        if n == name:
            save(p, frames)
        else:
            os.symlink(name, p)

shutil.rmtree(f"{icons}/Dot-minimal", ignore_errors=True)
print("Updated", src)
