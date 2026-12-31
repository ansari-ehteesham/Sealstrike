"""Turns noisy per-frame answers into single, certain seals."""

from config import NO_SEAL


class SealFilter:
    """A seal counts once, after steady_frames sure answers in a row.

    Holding the hand still does not repeat it: the same seal counts again only after it was
    away for release_frames. A different seal can follow straight away.
    """

    def __init__(self, steady_frames: int, release_frames: int, min_confidence: float):
        self.steady_frames = steady_frames
        self.release_frames = release_frames
        self.min_confidence = min_confidence
        self.candidate = NO_SEAL
        self.count = 0
        self._last_sent = NO_SEAL
        self._away = 0

    def update(self, name: str, confidence: float) -> str | None:
        if confidence < self.min_confidence:
            name = NO_SEAL
        if name == self._last_sent:
            self._away = 0
        else:
            self._away += 1
            if self._away >= self.release_frames:
                self._last_sent = NO_SEAL
        if name == NO_SEAL or name != self.candidate:
            self.candidate = name
            self.count = 0
        if name == NO_SEAL:
            return None
        self.count += 1
        if self.count >= self.steady_frames and name != self._last_sent:
            self._last_sent = name
            self._away = 0
            return name
        return None
