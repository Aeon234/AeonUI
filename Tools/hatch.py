"""Builds the hatch that marks a cast that cannot be interrupted.

    python Tools/hatch.py          write AeonUI_UnitFrames/Media/Textures/Hatch.tga
    python Tools/hatch.py --check  change nothing; fail if the hatch is missing or stale

The hatch is one white tile that repeats without a seam in both directions. It holds one stripe, which runs down to the
right at 45 degrees and covers half of the tile, so a stripe and the gap beside it are equally wide. The client tints it.

Needs nothing beyond Python's standard library.
"""

import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "AeonUI_UnitFrames" / "Media" / "Textures" / "Hatch.tga"
SIZE = 16


def alpha(x, y):
    """The alpha, from 0 to 255, of the texel at column x and row y."""
    across = (x - y) % SIZE

    # The stripe's two edges each cut a texel in half.
    if across in (0, SIZE // 2):
        return 128

    return 255 if across < SIZE // 2 else 0


def hatch():
    # An uncompressed 32-bit TGA, its rows from the top, with eight bits of alpha.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    texels = bytearray()

    for y in range(SIZE):
        for x in range(SIZE):
            texels += bytes((255, 255, 255, alpha(x, y)))

    return header + bytes(texels)


def main():
    data = hatch()

    if "--check" in sys.argv[1:]:
        if not TARGET.exists() or TARGET.read_bytes() != data:
            print(f"stale or missing: {TARGET.name}")
            sys.exit(1)

        print("hatch: current")
    else:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        TARGET.write_bytes(data)
        print("hatch: written")


if __name__ == "__main__":
    main()
