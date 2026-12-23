"""Builds the masks that cut a frame's backing and fill to an art border's corners.

    python Tools/border-mask.py          write AeonUI/Media/Textures/Mask*.tga
    python Tools/border-mask.py --check  change nothing; fail if a mask is missing or stale

A mask is a white square with each corner cut off along a diagonal that meets both sides a cut's length from the
corner. Its edges and its middle are solid, so the client's nine-slice (`SetTextureSliceMargins`) may take any corner
wider than the cut. The client draws a mask's image by the units of the mask's frame, whatever scale the mask is given,
and shrinks one that is larger than the frame. So each cut has an image of its own, a cut is in those units, and an
image is SIZE texels, one under the shortest side of a frame that takes an art border. A texel the diagonal crosses is
covered by its share.

The cuts are where an art border's band is cut across a corner, measured in the border's image and halved, since the
border is drawn half a unit a texel: under the middle of the band for what lies under the border, along the band's
inner edge for what keeps clear of it. The Forever border's band is its art's with texels put in along the middle
(`Tools/forever-border.py`), which moves the inner edge that many texels in, square to the cut, and the middle half as
many.

Needs nothing beyond Python's standard library.
"""

import math
import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEXTURES = ROOT / "AeonUI" / "Media" / "Textures"
SIZE = 21

# Each mask's cut, in units.
CUTS = {
    "MaskForever.tga": (14 + math.sqrt(2)) / 2,
    "MaskForeverInner.tga": (17 + 2 * math.sqrt(2)) / 2,
    "MaskThin.tga": 6,
    "MaskThinInner.tga": 8,
}


def alpha(x, y, cut):
    """The alpha, from 0 to 255, of the texel at column x and row y."""
    # The texel's distance from the nearest corner along each axis, so one corner's rule serves all four.
    across = min(x, SIZE - 1 - x)
    down = min(y, SIZE - 1 - y)
    # How far the diagonal lies past the texel's near corner. The texel is a unit square.
    past = cut - across - down

    if past <= 0:
        share = 1
    elif past <= 1:
        share = 1 - past * past / 2
    elif past < 2:
        share = (2 - past) ** 2 / 2
    else:
        share = 0

    return round(255 * share)


def mask(cut):
    # An uncompressed 32-bit TGA, its rows from the top, with eight bits of alpha.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    texels = bytearray()

    for y in range(SIZE):
        for x in range(SIZE):
            texels += bytes((255, 255, 255, alpha(x, y, cut)))

    return header + bytes(texels)


def main():
    check = "--check" in sys.argv[1:]
    stale = []

    for name, cut in CUTS.items():
        data = mask(cut)
        path = TEXTURES / name

        if check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(name)
        else:
            path.write_bytes(data)

    if stale:
        print("stale or missing: " + ", ".join(stale))
        sys.exit(1)

    print("border masks: current" if check else "border masks: written")


if __name__ == "__main__":
    main()
