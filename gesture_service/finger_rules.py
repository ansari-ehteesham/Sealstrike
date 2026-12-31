"""Seals written down as finger rules. Nothing is trained."""

import numpy as np

from config import NO_SEAL
from hand_points import measure

INDEX, MIDDLE, RING, LITTLE = range(4)

# Each check slides from 0 (surely not) to 1 (surely yes) between two measured values. The
# values come from photos of real hands; see docs/gestures/README.md.
UP = (1.0, 1.25)
FOLDED = (1.25, 1.05)
# A little finger stretched sideways measures shorter than one pointing up.
LITTLE_OUT = (0.9, 1.1)
THUMB_OUT = (0.45, 0.65)
CROSSED = (0.16, 0.02)
# From the side one finger hides the other, so MediaPipe cannot see the crossing and draws them
# side by side. There, two fingers that cover each other count as crossed.
SIDE_VIEW = (0.56, 0.48)
TIPS_TOGETHER = (0.30, 0.20)
# From the side a folded finger measures too long, but still clearly shorter than the raised two.
SHORTER_THAN_RAISED = (0.08, 0.20)


def slide(value: float, no_yes: tuple[float, float]) -> float:
    no, yes = no_yes
    return float(np.clip((value - no) / (yes - no), 0.0, 1.0))


def crossed_checks(m: dict) -> dict[str, float]:
    """Every check of the crossed fingers seal, by name, so a log can show which one failed."""
    side = slide(m["knuckles_seen"], SIDE_VIEW)
    raised = min(m["reach"][INDEX], m["reach"][MIDDLE])

    def folded(finger: int) -> float:
        shorter = slide(raised - m["reach"][finger], SHORTER_THAN_RAISED)
        return max(slide(m["reach"][finger], FOLDED), min(side, shorter))

    return {
        "index_up": slide(m["reach"][INDEX], UP),
        "middle_up": slide(m["reach"][MIDDLE], UP),
        "ring_folded": folded(RING),
        "little_folded": folded(LITTLE),
        "crossed": max(slide(m["cross"], CROSSED), min(side, slide(m["tip_gap_seen"], TIPS_TOGETHER))),
    }


def explain(points: np.ndarray) -> str:
    """One log line: the crossed fingers checks and the measurements behind them."""
    m = measure(points)
    checks = " ".join(f"{name}={score:.2f}" for name, score in crossed_checks(m).items())
    reach = "/".join(f"{r:.2f}" for r in m["reach"])
    return (f"{checks} | reach {reach} cross {m['cross']:+.2f} "
            f"knuckles {m['knuckles_seen']:.2f} tip gap {m['tip_gap_seen']:.2f}")


def seal_scores(points: np.ndarray) -> dict[str, float]:
    """How well the hand fits each seal: as good as its worst check."""
    m = measure(points)
    up = [slide(r, UP) for r in m["reach"]]
    folded = [slide(r, FOLDED) for r in m["reach"]]
    thumb_out = slide(m["thumb"], THUMB_OUT)
    return {
        "crossed_fingers": min(crossed_checks(m).values()),
        "open_hand": min(*up, thumb_out),
        "thumb_pinky": min(thumb_out, folded[INDEX], folded[MIDDLE], folded[RING],
                           slide(m["reach"][LITTLE], LITTLE_OUT)),
        # The thumb may be in or out: people do both, and no other seal looks like this.
        "index_pinky": min(up[INDEX], folded[MIDDLE], folded[RING], up[LITTLE]),
    }


def read_seal(points: np.ndarray, seals: list[str]) -> tuple[str, float]:
    scores = {name: score for name, score in seal_scores(points).items() if name in seals}
    best = max(scores, key=scores.get, default=NO_SEAL)
    if not scores or scores[best] < 0.5:
        return NO_SEAL, 1.0 - scores.get(best, 0.0)
    return best, scores[best]
