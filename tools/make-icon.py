"""
Turns square artwork into a macOS app icon: a rounded square with Apple's
margins (824 px shape on a 1024 px canvas) and a soft shadow, then writes
every size the asset catalog needs.

Usage:
  uv run --with pillow python tools/make-icon.py <art.png> <AppIcon.appiconset folder>
  uv run --with pillow python tools/make-icon.py --sheet <out.png> <art.png>...   (preview several)
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

CANVAS, SHAPE, RADIUS = 1024, 824, 185
SIZES = [16, 32, 128, 256, 512]


def icon(art_path):
    art = Image.open(art_path).convert("RGBA").resize((SHAPE, SHAPE), Image.LANCZOS)
    mask = Image.new("L", (SHAPE * 4, SHAPE * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SHAPE * 4 - 1, SHAPE * 4 - 1), RADIUS * 4, fill=255)
    mask = mask.resize((SHAPE, SHAPE), Image.LANCZOS)
    offset = (CANVAS - SHAPE) // 2
    out = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 90), (offset, offset + 12), mask)
    out = Image.alpha_composite(out, shadow.filter(ImageFilter.GaussianBlur(14)))
    out.paste(art, (offset, offset), mask)
    return out


def write_set(art_path, folder):
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    big = icon(art_path)
    images = []
    for size in SIZES:
        for scale in (1, 2):
            name = f"icon_{size}x{size}{'@2x' if scale == 2 else ''}.png"
            big.resize((size * scale, size * scale), Image.LANCZOS).save(folder / name)
            images.append({"filename": name, "idiom": "mac", "scale": f"{scale}x", "size": f"{size}x{size}"})
    (folder / "Contents.json").write_text(json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


def sheet(out, paths):
    tile = 360
    board = Image.new("RGBA", (tile * len(paths), tile + 90), (236, 236, 240, 255))
    for i, path in enumerate(paths):
        board.alpha_composite(icon(path).resize((tile, tile), Image.LANCZOS), (i * tile, 0))
        small = icon(path).resize((64, 64), Image.LANCZOS)
        board.alpha_composite(small, (i * tile + tile // 2 - 32, tile + 10))
    board.save(out)


if __name__ == "__main__":
    if sys.argv[1] == "--sheet":
        sheet(sys.argv[2], sys.argv[3:])
    else:
        write_set(sys.argv[1], sys.argv[2])
