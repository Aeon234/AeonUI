"""Builds the glow the border's shadow is drawn with.

    python Tools/glow.py          write AeonUI/Media/Textures/Glow.tga
    python Tools/glow.py --check  change nothing; fail if the glow is missing or stale

The glow is a white square whose alpha falls off outward from a clear middle, laid out for the client's nine-slice
(`SetTextureSliceMargins`): four corners MARGIN texels square, four edges between them and a middle that draws
nothing. Along an edge the alpha depends only on the distance from the middle, and in a corner on the distance from
the middle's corner, so the glow turns a square corner in a quarter circle.

The falloff is a cubic in the remaining distance, full at the middle's edge and clear MARGIN texels out. It is a
little softer than a straight line in its outer half.

Needs nothing beyond Python's standard library.
"""

import math
import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "AeonUI" / "Media" / "Textures" / "Glow.tga"
SIZE = 64
MARGIN = 16


def falloff(distance):
    """The alpha, from 0 to 1, at a distance in texels outside the middle."""
    near = max(0.0, 1 - distance / MARGIN)

    return 0.455 * near + 1.323 * near**2 - 0.793 * near**3


def alpha(x, y):
    """The alpha, from 0 to 255, of the texel at column x and row y."""

    def outside(position):
        center = position + 0.5

        return max(MARGIN - center, center - (SIZE - MARGIN), 0)

    distance = math.hypot(outside(x), outside(y))

    return round(255 * falloff(distance)) if distance > 0 else 0


def glow():
    # An uncompressed 32-bit TGA, its rows from the top, with eight bits of alpha.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    texels = bytearray()

    for y in range(SIZE):
        for x in range(SIZE):
            texels += bytes((255, 255, 255, alpha(x, y)))

    return header + bytes(texels)


def main():
    data = glow()

    if "--check" in sys.argv[1:]:
        if not TARGET.exists() or TARGET.read_bytes() != data:
            print(f"stale or missing: {TARGET.name}")
            sys.exit(1)

        print("glow: current")
    else:
        TARGET.write_bytes(data)
        print("glow: written")


if __name__ == "__main__":
    main()
