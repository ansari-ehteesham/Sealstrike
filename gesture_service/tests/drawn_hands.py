"""Simple made-up hands, so the whole chain can be tested without a camera.

They prove that the parts work together. They say nothing about how well real hands are read.
"""

import numpy as np

RAISED = {
    "open_hand": [0, 1, 2, 3, 4],
    "thumb_pinky": [0, 4],
    "index_pinky": [1, 4],
    "crossed_fingers": [1, 2],
    "fist": [],
    "one_finger": [1],
    "two_fingers": [1, 2],
}


def skeleton(shape: str, rng, turn: float = 0.6) -> np.ndarray:
    """21 hand points in 3D for a shape, turned, moved and resized at random."""
    p = np.zeros((21, 3))
    roots = [(-30, 40), (-28, 95), (-8, 100), (12, 95), (30, 85)]
    out = RAISED[shape]
    for finger, (x, y) in enumerate(roots):
        first = 1 + 4 * finger
        angle = np.radians({0: -55, 1: -10, 2: 0, 3: 10, 4: 22}[finger])
        if shape == "crossed_fingers" and finger in (1, 2):
            angle = np.radians(12 if finger == 1 else -10)
        side, up = np.sin(angle), np.cos(angle)
        if finger in out:
            steps = [0, 32, 55, 75] if finger else [0, 28, 50, 70]
            for i, s in enumerate(steps):
                p[first + i] = (x + side * s, y + up * s, 0)
        elif finger == 0:
            p[first:first + 4] = [(-30, 40, 0), (-32, 65, 8), (-20, 80, 20), (-5, 82, 24)]
        else:
            p[first:first + 4] = [(x, y, 0), (x, y + 18, 25), (x, y, 32), (x, y - 18, 24)]
    p += rng.normal(0, 1.5, p.shape)
    a, b = rng.uniform(-turn, turn, 2)
    turned = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]]) \
        @ np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    return ((p @ turned.T) * rng.uniform(0.0007, 0.0013) + rng.normal(0, 0.1, 3)).astype(np.float32)
