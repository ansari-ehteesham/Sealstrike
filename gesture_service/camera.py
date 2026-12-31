"""Gives the newest frame of a webcam (or of a video file, for tests)."""

import sys
import threading
import time

import cv2


class Camera:
    """Reads in its own thread, so a slow moment never leaves old frames queued up."""

    def __init__(self, source: int | str, width: int, height: int):
        self._is_file = isinstance(source, str)
        # DirectShow opens in about a second on Windows; the default can take many.
        api = cv2.CAP_DSHOW if sys.platform == "win32" and not self._is_file else cv2.CAP_ANY
        self._capture = cv2.VideoCapture(source, api)
        if not self._capture.isOpened():
            raise RuntimeError(f"Cannot open camera {source!r}. Is another program using it, or is "
                               "camera access off in Windows Settings > Privacy > Camera?")
        self._wait = 0.0
        if self._is_file:
            self._wait = 1.0 / (self._capture.get(cv2.CAP_PROP_FPS) or 30.0)
        else:
            self._capture.set(cv2.CAP_PROP_FRAME_WIDTH, width)
            self._capture.set(cv2.CAP_PROP_FRAME_HEIGHT, height)
        self._new = threading.Condition()
        self._frame = None
        self._number = 0
        self._seen = 0
        self._ended = False
        self._thread = threading.Thread(target=self._read_loop, daemon=True)
        self._thread.start()

    def _read_loop(self) -> None:
        next_time = time.monotonic()
        while not self._ended:
            ok, frame = self._capture.read()
            with self._new:
                if ok:
                    self._frame = frame
                    self._number += 1
                else:
                    self._ended = True
                self._new.notify_all()
            if self._is_file:
                next_time += self._wait
                time.sleep(max(0.0, next_time - time.monotonic()))

    def next_frame(self, timeout: float = 5.0):
        """Waits for a frame not given out before. None = the camera or file ended."""
        with self._new:
            self._new.wait_for(lambda: self._number > self._seen or self._ended, timeout)
            if self._number == self._seen:
                return None
            self._seen = self._number
            return self._frame

    def close(self) -> None:
        self._ended = True
        self._thread.join(timeout=2.0)
        self._capture.release()
