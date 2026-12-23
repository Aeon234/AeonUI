"""Builds the Thin border's image from the rim it is cut from.

    python Tools/thin-border.py          write AeonUI/Media/Textures/BorderThin.tga
    python Tools/thin-border.py --check  change nothing; fail if it is missing or stale

The source is `Tools/Art/TooltipRim.tga`, 128 texels square. The result is an uncompressed 32-bit TGA of its four
corners alone, set together, which `AUI.Border` has the client cut into nine parts: the client shrinks an image it cuts
into nine parts when the image is larger than the region it is drawn in, so the image is no larger than its corners
need. The rim's sides stop changing at texel 28, and a corner is kept one texel past that.

Needs Pillow.
"""

import io
import pathlib
import sys

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "Tools" / "Art" / "TooltipRim.tga"
TARGET = ROOT / "AeonUI" / "Media" / "Textures" / "BorderThin.tga"
CORNER = 29


def build():
    image = Image.open(SOURCE).convert("RGBA")
    width, height = image.size
    cut = Image.new("RGBA", (2 * CORNER, 2 * CORNER), (0, 0, 0, 0))

    for column, left in ((0, 0), (1, width - CORNER)):
        for row, top in ((0, 0), (1, height - CORNER)):
            cut.paste(image.crop((left, top, left + CORNER, top + CORNER)), (column * CORNER, row * CORNER))

    buffer = io.BytesIO()
    cut.save(buffer, format="TGA")

    return buffer.getvalue()


def main():
    data = build()

    if "--check" in sys.argv[1:]:
        if not TARGET.exists() or TARGET.read_bytes() != data:
            print(f"stale or missing: {TARGET.name}")
            sys.exit(1)

        print("thin border: current")
    else:
        TARGET.write_bytes(data)
        print("thin border: written")


if __name__ == "__main__":
    main()
