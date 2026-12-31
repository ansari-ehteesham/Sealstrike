"""Draws the diagram of docs/gestures as an SVG file. Run: python tools/make_gesture_diagrams.py"""

from html import escape
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "docs" / "gestures" / "diagrams"
BOX_W, BOX_H, GAP_X, GAP_Y, MARGIN, HEAD = 210, 84, 46, 58, 30, 62
COLORS = {"in": "#dbeafe", "ready": "#ede9fe", "rule": "#fef3c7", "game": "#fee2e2",
          "step": "#f3f4f6"}
LEGEND = {"in": "camera", "ready": "ready-made (Google)", "rule": "hand-written rules",
          "step": "plain step", "game": "game (Godot)"}

# Each diagram: title, then rows of (kind, name, detail). A row is read left to right and
# continues at the start of the next row.
DIAGRAMS = {
    "overview": ("From your hand to the ultimate", [
        [("in", "Webcam picture", "640 x 480, whole picture"), ("ready", "MediaPipe finds the hand", "then 21 points in 3D"),
         ("step", "Measure", "finger reach, thumb, crossing"), ("rule", "Rules", "each check scores 0 to 1")],
        [("rule", "Worst check decides", "best seal wins"), ("step", "Seal filter", "sure and 5 in a row"),
         ("step", "UDP message", "127.0.0.1:47800, this PC only"), ("game", "Seal listener", "checks the message")],
        [("game", "Seal sequence", "which move is it?"), ("game", "Ultimate starts", "if the Spirit bar is full")],
    ]),
}


def arrow(points: list[tuple[float, float]]) -> str:
    path = " ".join(f"{x:.0f},{y:.0f}" for x, y in points)
    return f'<polyline points="{path}" fill="none" stroke="#374151" stroke-width="2" marker-end="url(#a)"/>'


def draw(title: str, rows: list) -> str:
    width = 2 * MARGIN + 4 * BOX_W + 3 * GAP_X
    height = HEAD + len(rows) * (BOX_H + GAP_Y) + 30
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" '
             f'height="{height}" font-family="Segoe UI, Arial, sans-serif">',
             '<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" '
             'orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#374151"/></marker></defs>',
             f'<rect width="{width}" height="{height}" fill="white"/>',
             f'<text x="{MARGIN}" y="36" font-size="21" font-weight="600" fill="#111827">{escape(title)}</text>']
    kinds = []
    place = {}
    for r, boxes in enumerate(rows):
        top = HEAD + r * (BOX_H + GAP_Y)
        for c, (kind, head, detail) in enumerate(boxes):
            left = MARGIN + c * (BOX_W + GAP_X)
            place[r, c] = (left, top)
            kinds.append(kind)
            parts.append(f'<rect x="{left}" y="{top}" width="{BOX_W}" height="{BOX_H}" rx="10" '
                         f'fill="{COLORS[kind]}" stroke="#6b7280"/>')
            parts.append(f'<text x="{left + BOX_W / 2}" y="{top + 34}" font-size="15" font-weight="600" '
                         f'text-anchor="middle" fill="#111827">{escape(head)}</text>')
            size = min(12.5, (BOX_W - 14) / (len(detail) * 0.5))
            parts.append(f'<text x="{left + BOX_W / 2}" y="{top + 58}" font-size="{size:.1f}" '
                         f'text-anchor="middle" fill="#374151">{escape(detail)}</text>')
        for c in range(len(boxes) - 1):
            x, y = place[r, c]
            parts.append(arrow([(x + BOX_W, y + BOX_H / 2), (x + BOX_W + GAP_X, y + BOX_H / 2)]))
        if r > 0:
            x, y = place[r - 1, len(rows[r - 1]) - 1]
            nx, ny = place[r, 0]
            half = y + BOX_H + GAP_Y / 2
            parts.append(arrow([(x + BOX_W / 2, y + BOX_H), (x + BOX_W / 2, half),
                                (nx + BOX_W / 2, half), (nx + BOX_W / 2, ny)]))
    x = MARGIN
    for kind in dict.fromkeys(kinds):
        parts.append(f'<rect x="{x}" y="{height - 28}" width="14" height="14" fill="{COLORS[kind]}" stroke="#6b7280"/>')
        parts.append(f'<text x="{x + 20}" y="{height - 16}" font-size="12.5" fill="#374151">{LEGEND[kind]}</text>')
        x += 40 + 7.2 * len(LEGEND[kind])
    return "\n".join([*parts, "</svg>\n"])


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for file_name, (heading, content) in DIAGRAMS.items():
        (OUT / f"{file_name}.svg").write_text(draw(heading, content), encoding="utf-8", newline="\n")
        print(f"{file_name}.svg")
