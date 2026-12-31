"""Reads settings.json, the one file the game and this app share."""

import json
import sys
from pathlib import Path

# In the packaged game the app is a program of its own; its files sit next to that program.
PACKAGED = getattr(sys, "frozen", False)
FOLDER = Path(sys.executable).resolve().parent if PACKAGED else Path(__file__).resolve().parent
SETTINGS_FILE = FOLDER / "settings.json"
HAND_FINDER_FILE = FOLDER / "model" / "hand_landmarker.task"
LOG_FOLDER = FOLDER / "logs"

# The answer when there is no seal (empty picture, fist, face, moving hand).
NO_SEAL = "no_seal"


def load_settings(path: Path = SETTINGS_FILE) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))
