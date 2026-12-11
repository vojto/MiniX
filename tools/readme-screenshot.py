"""
Puts a window screenshot (with its shadow) on a wallpaper, for the README.

Capture the window first, shadow included (no -o flag):
  screencapture -x -l <window id> window.png

Usage:
  uv run --with pillow python tools/readme-screenshot.py window.png design/wallpaper.jpg docs/images/screenshot.jpg
"""
import sys

from PIL import Image

WIDTH = 1800      # final image width
PADDING = 0.07    # wallpaper visible around the window, as a share of the width


def main(window_path, wallpaper_path, out_path):
    window = Image.open(window_path).convert("RGBA")
    pad = int(window.width * PADDING)
    size = (window.width + 2 * pad, window.height + 2 * pad)

    # Cover the canvas with the wallpaper, cropped from its center.
    wallpaper = Image.open(wallpaper_path).convert("RGBA")
    scale = max(size[0] / wallpaper.width, size[1] / wallpaper.height)
    wallpaper = wallpaper.resize((round(wallpaper.width * scale), round(wallpaper.height * scale)), Image.LANCZOS)
    left, top = (wallpaper.width - size[0]) // 2, (wallpaper.height - size[1]) // 2
    canvas = wallpaper.crop((left, top, left + size[0], top + size[1]))

    canvas.alpha_composite(window, (pad, pad))
    height = round(canvas.height * WIDTH / canvas.width)
    canvas.convert("RGB").resize((WIDTH, height), Image.LANCZOS).save(out_path, quality=88)


if __name__ == "__main__":
    main(*sys.argv[1:4])
