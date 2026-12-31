"""Mark the falling water in a stage picture, so the game can make it flow.

Usage:
  python tools/make_water_mask.py jadefall_terrace

The areas below are drawn roughly around each waterfall by hand; inside them everything that is
not red or green (leaves, moss) counts as water. White = water, black = stays still.
Writes assets/stages/<stage>/water_mask.png (half size: the edges are soft anyway).
"""
import sys
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
# Per waterfall: outline in 1920x1080 stage pixels, then the heights between which it fades into the mist.
WATER = {
    "jadefall_terrace": [
        ([(135, 220), (180, 220), (250, 243), (284, 268), (298, 330), (308, 480), (313, 640), (320, 760),
          (190, 760), (190, 620), (175, 500), (160, 400), (145, 300)], 640, 750),
        ([(1685, 345), (1752, 308), (1742, 332), (1702, 410), (1678, 510), (1668, 620), (1630, 620), (1635, 480),
          (1650, 395)], 540, 610),
        ([(1770, 300), (1845, 282), (1830, 330), (1822, 430), (1812, 560), (1802, 670), (1690, 670), (1695, 560),
          (1710, 430), (1735, 350)], 570, 660),
    ],
}
# Lab colour: a above RED is leaf, b above WARM is moss, rock or sunlit leaf.
RED = 131.0
WARM = 137.0
SOFT = 4.0
EDGE = 2.5


def main() -> None:
    stage = sys.argv[1]
    folder = ROOT / "assets" / "stages" / stage
    picture = cv2.imread(str(folder / "background.png"))
    lab = cv2.cvtColor(cv2.GaussianBlur(picture, (0, 0), 1.2), cv2.COLOR_BGR2LAB).astype(np.float32)
    water = np.clip((RED - lab[..., 1]) / SOFT, 0, 1) * np.clip((WARM - lab[..., 2]) / SOFT, 0, 1)
    rows = np.arange(picture.shape[0], dtype=np.float32)[:, None]
    mask = np.zeros(picture.shape[:2], np.float32)
    for outline, fade_from, fade_to in WATER[stage]:
        area = np.zeros(picture.shape[:2], np.float32)
        cv2.fillPoly(area, [np.array(outline, np.int32)], 1.0)
        mask = np.maximum(mask, area * np.clip((fade_to - rows) / (fade_to - fade_from), 0, 1))
    mask = cv2.GaussianBlur(mask * water, (0, 0), EDGE)
    small = cv2.resize(mask, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA)
    cv2.imwrite(str(folder / "water_mask.png"), (small * 255).astype(np.uint8))
    print(f"{stage}: {(mask > 0.5).mean() * 100:.1f}% of the picture is water")


if __name__ == "__main__":
    main()
