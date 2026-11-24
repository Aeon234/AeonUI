"""Builds the merged-health player frame art from Blizzard's Forever (c60) player frame art.

    python Tools/player-frame.py [export folder]          write AeonUI/Media/Textures/PlayerFrame/Merged.tga and
                                                          MergedClassResource.tga
    python Tools/player-frame.py [export folder] --check  change nothing; fail if a texture is missing or stale

The export folder holds wow.export's `interface/hud/uiunitframe2xc60` PNGs (default: the one under the user's
wow.export). Each texture is Blizzard's 2x frame with the separator between the health row and the row below it
removed: the health row's top part is kept, one interior row is repeated down to the lower row's bottom part, and the
rest of the frame is untouched. The result is an uncompressed 32-bit TGA with a top-left origin, at 2x.

- Merged: `ui-hud-unitframe-player-portraiton-c60-2x.png`, 396x142; health rows 64-111 become one row.
- MergedClassResource: `...-portraiton-classresource-c60-2x.png`, 396x148; rows 65-112 become one, row 3 stays.

Needs Pillow.
"""

import pathlib
import struct
import sys

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEXTURES = ROOT / "AeonUI" / "Media" / "Textures" / "PlayerFrame"
EXPORT = pathlib.Path.home() / "wow.export" / "interface" / "hud" / "uiunitframe2xc60"

# The bar section's columns, from its left border to its right border's end.
LEFT, RIGHT = 138, 391

# Per texture: source file, the interior row repeated, and the first row of the lower row's bottom part kept.
FRAMES = {
    "Merged.tga": ("ui-hud-unitframe-player-portraiton-c60-2x.png", 77, 100),
    "MergedClassResource.tga": ("ui-hud-unitframe-player-portraiton-classresource-c60-2x.png", 78, 101),
}


def merge(path, fill, keep):
    image = Image.open(path).convert("RGBA")
    row = image.crop((LEFT, fill, RIGHT, fill + 1))

    for y in range(fill + 1, keep):
        image.paste(row, (LEFT, y))

    return image


def tga(image):
    width, height = image.size
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    return header + image.tobytes("raw", "BGRA")


def main():
    args = [arg for arg in sys.argv[1:] if arg != "--check"]
    check = "--check" in sys.argv[1:]
    export = pathlib.Path(args[0]) if args else EXPORT
    problems = []

    for name, (source, fill, keep) in FRAMES.items():
        data = tga(merge(export / source, fill, keep))
        path = TEXTURES / name

        if check:
            if not path.exists() or path.read_bytes() != data:
                problems.append(f"stale or missing: {name}")
        else:
            TEXTURES.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)

    if problems:
        for problem in problems:
            print(problem)
        sys.exit(1)

    print(f"player frame: {len(FRAMES)} textures {'current' if check else 'written'}")


if __name__ == "__main__":
    main()
