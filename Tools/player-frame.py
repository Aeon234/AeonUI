"""Builds the merged-health player frame art and the spell tray from Blizzard's Forever (c60) player frame art.

    python Tools/player-frame.py [export folder]          write AeonUI/Media/Textures/PlayerFrame/Merged.tga,
                                                          MergedClassResource.tga and Tray.tga
    python Tools/player-frame.py [export folder] --check  change nothing; fail if a texture is missing or stale

The export folder holds wow.export's `interface/hud/uiunitframe2xc60` PNGs (default: the one under the user's
wow.export). Each texture is Blizzard's 2x frame with the separator between the health row and the row below it
removed: the health row's top part is kept, one interior row is repeated down to the lower row's bottom part, and the
rest of the frame is untouched. The result is an uncompressed 32-bit TGA with a top-left origin, at 2x.

- Merged: `ui-hud-unitframe-player-portraiton-c60-2x.png`, 396x142; health rows 64-111 become one row.
- MergedClassResource: `...-portraiton-classresource-c60-2x.png`, 396x148; rows 65-112 become one, row 3 stays.
- Tray: 253x59, the bar section's width, built from the plain frame's pieces: its row separator on top (laid over the
  frame's bottom border), five square sockets of the health row's interior between its left and right borders, split
  by the separator turned upright, and its bottom border and shadow below. Sockets start at x 7, 56, 105, 155 and 204,
  are 42 wide (the middle one 43) and 42 tall from y 7.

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


# The tray's pieces in the plain frame, and its sockets.
SEPARATOR = (90, 97)
BOTTOM = (112, 122)
BORDER_ROW = 75
INTERIOR = (145, 384, 66, 88)
SOCKETS = 5
SOCKET = 42


def tray(path):
    frame = Image.open(path).convert("RGBA")
    width = RIGHT - LEFT
    inner_left, inner_right, top, bottom = INTERIOR
    interior = frame.crop((inner_left, top, inner_right, bottom))
    upright = frame.crop((250, SEPARATOR[0], 251, SEPARATOR[1])).rotate(90, expand=True)
    edge = SEPARATOR[1] - SEPARATOR[0]
    image = Image.new("RGBA", (width, edge + SOCKET + BOTTOM[1] - BOTTOM[0]), (0, 0, 0, 0))

    image.paste(frame.crop((LEFT, SEPARATOR[0], RIGHT, SEPARATOR[1])), (0, 0))

    for y in range(edge, edge + SOCKET):
        source = (y - edge) % interior.height
        image.paste(frame.crop((LEFT, BORDER_ROW, inner_left, BORDER_ROW + 1)), (0, y))
        image.paste(interior.crop((0, source, interior.width, source + 1)), (inner_left - LEFT, y))
        image.paste(frame.crop((inner_right, BORDER_ROW, RIGHT, BORDER_ROW + 1)), (inner_right - LEFT, y))

        for index in range(1, SOCKETS):
            image.paste(upright, (socket_left(index) - edge, y))

    image.paste(frame.crop((LEFT, BOTTOM[0], RIGHT, BOTTOM[1])), (0, edge + SOCKET))

    return image


def socket_left(index):
    """The socket's first column: sockets and their 7-wide dividers share the interior evenly."""
    inner = INTERIOR[1] - INTERIOR[0]
    edge = SEPARATOR[1] - SEPARATOR[0]

    return INTERIOR[0] - LEFT + round(index * (inner + edge) / SOCKETS)


def tga(image):
    width, height = image.size
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    return header + image.tobytes("raw", "BGRA")


def main():
    args = [arg for arg in sys.argv[1:] if arg != "--check"]
    check = "--check" in sys.argv[1:]
    export = pathlib.Path(args[0]) if args else EXPORT
    problems = []

    textures = {name: merge(export / source, fill, keep) for name, (source, fill, keep) in FRAMES.items()}
    textures["Tray.tga"] = tray(export / FRAMES["Merged.tga"][0])

    for name, image in textures.items():
        data = tga(image)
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

    print(f"player frame: {len(textures)} textures {'current' if check else 'written'}")


if __name__ == "__main__":
    main()
