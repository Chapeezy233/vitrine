#!/usr/bin/env python3
"""Draws the Pink_Black and Mono alternate icons into icons/ at build time.

The repo's push route carries text only, so these two are generated instead of committed:
black ground, three sound arcs and a dot in the theme's color. Standard library only, so the
macOS build runner needs nothing installed. Existing files are left alone.
"""
import math
import os
import struct
import sys
import zlib

SIZE = 1024
CENTER = SIZE / 2


def pixel(x, y, fg):
    dx, dy = x - CENTER, y - CENTER
    dist = math.hypot(dx, dy)
    if dist <= 62:
        return fg
    # Arcs opening to the right, the way a speaker glyph draws them.
    angle = math.degrees(math.atan2(-dy, dx)) % 360
    if angle <= 60 or angle >= 300:
        for radius in (150, 260, 370):
            if abs(dist - radius) <= 37:
                return fg
    return (0, 0, 0)


def write_png(path, fg):
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)
        for x in range(SIZE):
            raw.extend(pixel(x, y, fg))
    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data
                + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF))
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
           + chunk(b"IEND", b""))
    with open(path, "wb") as out:
        out.write(png)


def main():
    icons = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "icons")
    for name, fg in (("Pink_Black", (255, 92, 138)), ("Mono", (255, 255, 255))):
        path = os.path.join(icons, name + ".png")
        if not os.path.exists(path):
            write_png(path, fg)
            print(f"drew icons/{name}.png")


if __name__ == "__main__":
    sys.exit(main())
