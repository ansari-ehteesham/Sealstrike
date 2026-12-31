"""Draws the game's icon (the red seal stamp of the title) -> assets/ui/icon.png and icon.ico"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets/ui"
SIZE = 1024
RED, PAPER = (209, 33, 23, 255), (255, 237, 217, 255)
STROKES = [((0.27, 0.77), (0.62, 0.22)), ((0.73, 0.77), (0.38, 0.22))]

icon = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(icon)
draw.rounded_rectangle((20, 20, SIZE - 20, SIZE - 20), 130, RED)
draw.rounded_rectangle((100, 100, SIZE - 100, SIZE - 100), 40, outline=PAPER, width=36)
for start, end in STROKES:
    a, b = [(int(x * SIZE), int(y * SIZE)) for x, y in (start, end)]
    draw.line((a, b), PAPER, 118)
    for x, y in (a, b):
        draw.ellipse((x - 59, y - 59, x + 59, y + 59), PAPER)
icon.resize((256, 256), Image.Resampling.LANCZOS).save(OUT / "icon.png")
icon.save(OUT / "icon.ico", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
