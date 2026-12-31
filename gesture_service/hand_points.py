"""Finds the hand with MediaPipe and turns its 21 points into numbers that do not depend on
where the hand is, how big it is, how it is turned, or whether it is the left or right one.

Points: 0 wrist, 1-4 thumb, 5-8 index, 9-12 middle, 13-16 ring, 17-20 little finger (root to tip).
"""

import os

import numpy as np

from config import HAND_FINDER_FILE

WRIST, THUMB_TIP, INDEX_ROOT, INDEX_TIP, MIDDLE_ROOT, MIDDLE_TIP, LITTLE_ROOT = 0, 4, 5, 8, 9, 12, 17
FINGER_ROOTS = (5, 9, 13, 17)


class HandFinder:
    """MediaPipe's ready-made hand model. Runs on this PC only."""

    def __init__(self):
        os.environ.setdefault("GLOG_minloglevel", "2")
        import mediapipe as mp
        from mediapipe.tasks.python import BaseOptions, vision

        self._mp = mp
        # Read here and passed as bytes: MediaPipe cannot open some Windows paths itself.
        base = BaseOptions(model_asset_buffer=HAND_FINDER_FILE.read_bytes())
        self._finder = vision.HandLandmarker.create_from_options(vision.HandLandmarkerOptions(
            base_options=base, running_mode=vision.RunningMode.VIDEO, num_hands=1))
        self._time_ms = 0

    def find(self, frame: np.ndarray) -> tuple[np.ndarray, np.ndarray] | None:
        """(21 points in 3D for measuring, 21 points in the picture for drawing), or None."""
        self._time_ms += 33  # only has to grow
        rgb = np.ascontiguousarray(frame[:, :, ::-1])
        found = self._finder.detect_for_video(
            self._mp.Image(image_format=self._mp.ImageFormat.SRGB, data=rgb), self._time_ms)
        if not found.hand_landmarks:
            return None
        height, width = frame.shape[:2]
        points = np.array([[p.x, p.y, p.z] for p in found.hand_world_landmarks[0]], np.float32)
        drawn = np.array([[p.x * width, p.y * height] for p in found.hand_landmarks[0]], np.float32)
        return points, drawn

    def close(self) -> None:
        self._finder.close()


def _unit(v: np.ndarray) -> np.ndarray:
    return v / (np.linalg.norm(v) + 1e-9)


def measure(p: np.ndarray) -> dict:
    """The few numbers a person would use to describe the hand."""
    palm = np.linalg.norm(p[MIDDLE_ROOT] - p[WRIST]) + 1e-9
    across = _unit(p[LITTLE_ROOT] - p[INDEX_ROOT])
    return {
        # Fingertip distance from the wrist against the middle joint: over 1.2 up, under 1 folded.
        "reach": [float(np.linalg.norm(p[r + 3] - p[WRIST]) / (np.linalg.norm(p[r + 1] - p[WRIST]) + 1e-9))
                  for r in FINGER_ROOTS],
        "thumb": float(np.linalg.norm(p[THUMB_TIP] - p[MIDDLE_ROOT]) / palm),
        # Where the middle fingertip is, seen from the index fingertip, towards the little finger.
        # Side by side is clearly above 0; crossed is around or below 0.
        "cross": float((p[MIDDLE_TIP] - p[INDEX_TIP]) @ across / palm),
        # The next two use only what the camera sees (no depth, which is mostly a guess).
        # Knuckle row as seen: about 0.65 for a palm facing the camera, under 0.45 from the side.
        "knuckles_seen": float(np.linalg.norm((p[LITTLE_ROOT] - p[INDEX_ROOT])[:2]) / palm),
        "tip_gap_seen": float(np.linalg.norm((p[MIDDLE_TIP] - p[INDEX_TIP])[:2]) / palm),
    }
