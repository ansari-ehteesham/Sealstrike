"""Sends what the camera app sees to the game, on this PC only. Never a picture: only seal
names, 21 finger points (numbers) and a status word."""

import json
import socket
import time

HOST = "127.0.0.1"


class SealSender:
    def __init__(self, port: int):
        self._address = (HOST, port)
        self._socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._start = time.monotonic()

    def send(self, name: str, confidence: float) -> None:
        message = {"type": "seal", "name": name, "confidence": round(confidence, 3),
                   "t_ms": int((time.monotonic() - self._start) * 1000)}
        self._post(message)

    def send_hand(self, points, width: int, height: int, name: str, confidence: float, steady: float) -> None:
        """The hand as 21 points for the drawing in the game. points None = no hand in view."""
        flat = [] if points is None else [
            int(round(v)) for x, y in points for v in (1000 * x / width, 1000 * y / height)]
        self._post({"type": "hand", "points": flat, "aspect": round(width / height, 3), "name": name,
                    "confidence": round(float(confidence), 2), "steady": round(steady, 2)})

    def send_status(self, state: str) -> None:
        """starting, watching, no_camera or error."""
        self._post({"type": "status", "state": state})

    def _post(self, message: dict) -> None:
        self._socket.sendto(json.dumps(message).encode("utf-8"), self._address)
