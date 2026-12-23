"""Builds the Forever border's two images from the Forever Minimal art.

    python Tools/forever-border.py          write BorderForever.tga and ShadowForever.tga in AeonUI/Media/Textures
    python Tools/forever-border.py --check  change nothing; fail if one is missing or stale

The border's sources are `Tools/Art/ForeverMinimal.tga`, the art with its own dark middle, and
`ForeverMinimalBand.tga`, the same art with everything inside its band cleared. The band is made white for tinting.
Black stays black. The inner shadow fades to nothing 4 texels inside the band, and the art's dark middle is not kept.
The shadow's source is `Tools/Art/ForeverMinimalShadow-4.tga`.

Each result is an uncompressed 32-bit TGA that `AUI.Border` has the client cut into nine parts, and is the source's
four corners alone, set together: the client shrinks an image it cuts into nine parts when the image is larger than the
region it is drawn in, so the image is no larger than its corners need. Between the corners the source's sides do not
change.

Needs Pillow.
"""

import io
import pathlib
import sys
from collections import deque

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
ART = ROOT / "Tools" / "Art"
TEXTURES = ROOT / "AeonUI" / "Media" / "Textures"

SIZE = 110
# How wide a corner is kept: one texel past where a side stops changing, which is texel 24 for the border, within a
# level of 255, and texel 16 for the shadow.
BORDER_CORNER = 25
SHADOW_CORNER = 17
NATIVE = (110, 89, 71)
FADE = 4
NEIGHBORS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def fade_depths(full, band):
    """Returns how far each inner shadow texel lies inside the band, 1 for a texel touching it."""
    depths = {}
    queue = deque()

    def is_shadow(x, y):
        return band[x, y][3] == 0 and full[x, y][3] > 0

    for y in range(SIZE):
        for x in range(SIZE):
            if not is_shadow(x, y):
                continue

            for dx, dy in NEIGHBORS:
                near = (x + dx, y + dy)

                if 0 <= near[0] < SIZE and 0 <= near[1] < SIZE and any(band[near][:3]):
                    depths[x, y] = 1
                    queue.append((x, y))
                    break

    while queue:
        x, y = queue.popleft()

        for dx, dy in NEIGHBORS:
            near = (x + dx, y + dy)

            if 0 <= near[0] < SIZE and 0 <= near[1] < SIZE and near not in depths and is_shadow(*near):
                depths[near] = depths[x, y] + 1
                queue.append(near)

    return depths


def tintable_art():
    """Returns the art as a texel lookup, with the band normalized to white and the inner shadow faded."""
    full = Image.open(ART / "ForeverMinimal.tga").convert("RGBA").load()
    band = Image.open(ART / "ForeverMinimalBand.tga").convert("RGBA").load()
    depths = fade_depths(full, band)
    art = {}

    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b, a = band[x, y]
            color = tuple(min(255, value * 255 // native) for value, native in zip((r, g, b), NATIVE))

            if (x, y) in depths:
                a = max(0, full[x, y][3] * (FADE - depths[x, y] + 1) // FADE)

            art[x, y] = (*color, a)

    return art


def build_shaded():
    art = tintable_art()
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pixels = image.load()

    for y in range(SIZE):
        for x in range(SIZE):
            pixels[x, y] = art[x, y]

    return corners(image, BORDER_CORNER)


def corners(image, corner):
    """Returns the TGA bytes of an image's four corners, each `corner` texels square, set together."""
    width, height = image.size
    cut = Image.new("RGBA", (2 * corner, 2 * corner), (0, 0, 0, 0))

    for column, left in ((0, 0), (1, width - corner)):
        for row, top in ((0, 0), (1, height - corner)):
            cut.paste(image.crop((left, top, left + corner, top + corner)), (column * corner, row * corner))

    buffer = io.BytesIO()
    cut.save(buffer, format="TGA")

    return buffer.getvalue()


def main():
    check = "--check" in sys.argv[1:]
    shadow = Image.open(ART / "ForeverMinimalShadow-4.tga").convert("RGBA")
    stale = []

    for name, data in (("BorderForever.tga", build_shaded()), ("ShadowForever.tga", corners(shadow, SHADOW_CORNER))):
        path = TEXTURES / name

        if check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(name)
        else:
            path.write_bytes(data)

    if stale:
        print("stale or missing: " + ", ".join(stale))
        sys.exit(1)

    print("forever border: current" if check else "forever border: written")


if __name__ == "__main__":
    main()
