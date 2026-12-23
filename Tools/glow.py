"""Builds the glows a border's shadow is drawn with.

    python Tools/glow.py          write Glow.tga and ShadowThin.tga in AeonUI/Media/Textures
    python Tools/glow.py --check  change nothing; fail if one is missing or stale

A glow is a white square whose alpha falls off outward from a clear middle, laid out for the client's nine-slice
(`SetTextureSliceMargins`): four corners, four edges between them and a middle that draws nothing. The alpha depends
only on the distance from the middle's outline.

`Glow.tga` is the square one: its middle is a rectangle, so the glow turns a corner in a quarter circle. It is drawn
four texels a unit, with the middle's edge on the frame's edge.

`ShadowThin.tga` follows the Thin border, whose corners are cut: its middle is the frame's rectangle with each corner
cut along the diagonal the rim's outer edge is cut along, and drawn in a little, so its edge lies under the rim. The
glow is full from there to the frame's outline and falls off outside it as the square one does. It is drawn four texels
a unit as well.

The falloff is a cubic in the remaining distance, full at the middle's edge and clear REACH texels out. It is a little
softer than a straight line in its outer half.

Needs nothing beyond Python's standard library.
"""

import math
import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEXTURES = ROOT / "AeonUI" / "Media" / "Textures"

# How far a glow reaches, in texels: four units.
REACH = 16

# The square glow: its size and its corners' width.
SIZE = 64
MARGIN = 16

# The Thin border's glow, in texels at four a unit: how far inside the frame's edge its middle begins, and where the
# diagonal of the rim's outer edge meets the frame's sides, measured in the rim's art as 3.84 units.
THIN_INSET = 2
THIN_CUT = 3.84 * 4
# Along a side the glow stops changing where the middle's cut corner ends.
THIN_MARGIN = REACH + math.ceil(THIN_CUT + THIN_INSET * (math.sqrt(2) - 1)) + 2
THIN_SIZE = 2 * THIN_MARGIN + 2


def falloff(distance):
    """The alpha, from 0 to 1, at a distance in texels outside the middle."""
    near = max(0.0, 1 - distance / REACH)

    return 0.455 * near + 1.323 * near**2 - 0.793 * near**3


def square(x, y):
    """The distance, in texels, of the texel at column x and row y outside the square glow's middle."""

    def outside(position):
        center = position + 0.5

        return max(MARGIN - center, center - (SIZE - MARGIN), 0)

    return math.hypot(outside(x), outside(y))


def to_segment(px, py, ax, ay, bx, by):
    """The distance from a point to the segment from a to b."""
    dx, dy = bx - ax, by - ay
    along = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))

    return math.hypot(px - ax - along * dx, py - ay - along * dy)


def thin(x, y):
    """The distance, in texels, of the texel at column x and row y outside the frame's cut outline.

    Zero inside the glow's middle, and next to nothing between the middle and the outline, where the glow is full.
    """
    # Measured from the nearest corner of the frame, so one corner's rule serves all four.
    px = min(x, THIN_SIZE - 1 - x) + 0.5 - REACH
    py = min(y, THIN_SIZE - 1 - y) + 0.5 - REACH
    # The middle's diagonal lies THIN_INSET inside the rim's.
    cut = THIN_CUT + THIN_INSET * math.sqrt(2)

    if px >= THIN_INSET and py >= THIN_INSET and px + py >= cut:
        return 0

    beyond = 4 * THIN_SIZE
    corner_x, corner_y = cut - THIN_INSET, THIN_INSET
    outside = min(
        to_segment(px, py, corner_x, corner_y, beyond, THIN_INSET),
        to_segment(px, py, corner_x, corner_y, corner_y, corner_x),
        to_segment(px, py, corner_y, corner_x, THIN_INSET, beyond),
    )

    return max(outside - THIN_INSET, 0.001)


def glow(size, distance):
    # An uncompressed 32-bit TGA, its rows from the top, with eight bits of alpha.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    texels = bytearray()

    for y in range(size):
        for x in range(size):
            far = distance(x, y)

            texels += bytes((255, 255, 255, round(255 * falloff(far)) if far > 0 else 0))

    return header + bytes(texels)


def main():
    check = "--check" in sys.argv[1:]
    stale = []

    for name, data in (("Glow.tga", glow(SIZE, square)), ("ShadowThin.tga", glow(THIN_SIZE, thin))):
        path = TEXTURES / name

        if check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(name)
        else:
            path.write_bytes(data)

    if stale:
        print("stale or missing: " + ", ".join(stale))
        sys.exit(1)

    print("glow: current" if check else "glow: written")


if __name__ == "__main__":
    main()
