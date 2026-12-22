"""Builds the mask that cuts a frame's backing and fill to an art border's corners.

    python Tools/border-mask.py          write AeonUI/Media/Textures/BorderMask.tga
    python Tools/border-mask.py --check  change nothing; fail if the mask is missing or stale

The mask is a white square with each corner cut off along a diagonal that meets both sides CUT texels from the corner.
Its edges and its middle are solid, so the client's nine-slice (`SetTextureSliceMargins`) may take any corner wider than
CUT. A texel the diagonal crosses is half covered. `AUI.Border` draws it at the scale that gives each art its own cut.

Needs nothing beyond Python's standard library.
"""

import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "AeonUI" / "Media" / "Textures" / "BorderMask.tga"
SIZE = 64
CUT = 24


def alpha(x, y):
    """The alpha, from 0 to 255, of the texel at column x and row y."""
    # The texel's distance from the nearest corner along each axis, so one corner's rule serves all four.
    across = min(x, SIZE - 1 - x)
    down = min(y, SIZE - 1 - y)
    inside = across + down - CUT

    if inside >= 0:
        return 255

    return 128 if inside == -1 else 0


def mask():
    # An uncompressed 32-bit TGA, its rows from the top, with eight bits of alpha.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    texels = bytearray()

    for y in range(SIZE):
        for x in range(SIZE):
            texels += bytes((255, 255, 255, alpha(x, y)))

    return header + bytes(texels)


def main():
    data = mask()

    if "--check" in sys.argv[1:]:
        if not TARGET.exists() or TARGET.read_bytes() != data:
            print(f"stale or missing: {TARGET.name}")
            sys.exit(1)

        print("border mask: current")
    else:
        TARGET.write_bytes(data)
        print("border mask: written")


if __name__ == "__main__":
    main()
