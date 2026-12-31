"""gesture_service/.venv/Scripts/python -m pytest gesture_service/tests"""

import json
import socket
import subprocess
import sys
import time
from pathlib import Path

import cv2
import numpy as np
import pytest

sys.path[:0] = [str(Path(__file__).resolve().parents[1]), str(Path(__file__).resolve().parent)]

import app  # noqa: E402
from config import NO_SEAL, load_settings  # noqa: E402
from drawn_hands import skeleton  # noqa: E402
from finger_rules import read_seal  # noqa: E402
from seal_filter import SealFilter  # noqa: E402

SETTINGS = load_settings()


def test_seal_counts_once_until_released():
    f = SealFilter(3, 2, 0.8)
    assert [f.update("a", 0.9) for _ in range(6)] == [None, None, "a", None, None, None]
    assert [f.update(NO_SEAL, 1.0) for _ in range(2)] == [None, None]
    assert [f.update("a", 0.9) for _ in range(3)] == [None, None, "a"]


def test_flicker_does_not_send_or_repeat():
    f = SealFilter(3, 2, 0.8)
    assert all(f.update(n, 0.9) is None for n in ["a", "a", "b", "a", "a", NO_SEAL, "a", "a"])
    assert f.update("a", 0.9) == "a"
    assert f.update("a", 0.1) is None  # one unsure frame is not a release
    assert all(f.update("a", 0.9) is None for _ in range(5))


def test_unsure_answers_never_count():
    f = SealFilter(2, 2, 0.8)
    assert all(f.update("a", 0.79) is None for _ in range(10))


def test_other_seal_follows_directly():
    f = SealFilter(2, 3, 0.8)
    assert [f.update(n, 0.9) for n in ["a", "a", "b", "b"]] == [None, "a", None, "b"]


def test_every_move_uses_known_seals():
    for move in SETTINGS["moves"]:
        assert set(move["seals"]) <= set(SETTINGS["seals"])


# The hand finder is not under test, so each shape is a plain grey picture that a stand-in "finds".
SHAPES = [None, *SETTINGS["seals"], "fist"]
GREY_STEP = 40


def picture(shape):
    return np.full((480, 640, 3), GREY_STEP * SHAPES.index(shape), np.uint8)


class StandInFinder:
    def __init__(self):
        self._rng = np.random.default_rng(8)

    def find(self, frame):
        shape = SHAPES[round(frame.mean() / GREY_STEP)]
        return None if shape is None else (skeleton(shape, self._rng), np.zeros((21, 2)))

    def close(self):
        pass


def write_video(path, plan):
    writer = cv2.VideoWriter(str(path), cv2.VideoWriter_fourcc(*"MJPG"), 30, (640, 480))
    for shape, frames in plan:
        for _ in range(frames):
            writer.write(picture(shape))
    writer.release()


def test_video_to_messages(monkeypatch, tmp_path):
    """The whole app on a video: the right messages arrive, once each and in order."""
    monkeypatch.setattr(app, "HandFinder", StandInFinder)
    write_video(tmp_path / "v.avi", [(None, 20), ("open_hand", 25), ("fist", 10),
                                     ("crossed_fingers", 25), (None, 15)])
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as game:
        game.bind(("127.0.0.1", 0))
        game.settimeout(0.5)
        settings = SETTINGS | {"port": game.getsockname()[1]}
        assert app.run(settings, str(tmp_path / "v.avi"), preview=False) == 0
        got = []
        try:
            while True:
                got.append(json.loads(game.recv(1024)))
        except TimeoutError:
            pass
    seals = [m for m in got if m["type"] == "seal"]
    assert [m["name"] for m in seals] == ["open_hand", "crossed_fingers"]
    assert all(set(m) == {"type", "name", "confidence", "t_ms"} for m in seals)
    # The drawing in the game: 21 points per picture, none while no hand is in view.
    hands = [m for m in got if m["type"] == "hand"]
    assert {len(m["points"]) for m in hands} == {0, 42}
    assert all(0.0 <= m["steady"] <= 1.0 for m in hands)
    assert [m["state"] for m in got if m["type"] == "status"][:2] == ["starting", "watching"]


def test_stops_when_the_game_is_gone(tmp_path, monkeypatch):
    """A camera left on after the game closed would be a nasty surprise."""
    game = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(1.5)"])
    monkeypatch.setattr(app, "HandFinder", StandInFinder)
    write_video(tmp_path / "v.avi", [(None, 300)])  # ten seconds
    begin = time.monotonic()
    assert app.run(SETTINGS | {"port": 9}, str(tmp_path / "v.avi"), preview=False, game_pid=game.pid) == 0
    assert time.monotonic() - begin < 6.0
    game.wait()


def test_rules_read_every_seal_turned_moved_and_mirrored():
    rng = np.random.default_rng(4)
    for shape in SETTINGS["seals"]:
        for _ in range(40):
            hand = skeleton(shape, rng)
            assert read_seal(hand, SETTINGS["seals"])[0] == shape
            assert read_seal(hand * [-1, 1, 1], SETTINGS["seals"])[0] == shape


def test_rules_ignore_other_shapes():
    rng = np.random.default_rng(5)
    for shape in ["fist", "one_finger", "two_fingers"]:
        for _ in range(40):
            name, confidence = read_seal(skeleton(shape, rng), SETTINGS["seals"])
            assert name == NO_SEAL or confidence < SETTINGS["min_confidence"], shape


class StandInCamera:
    """Shows whatever shape the test screen asks for."""
    shape = None

    def next_frame(self, timeout=5.0):
        return picture(self.shape)

    def close(self):
        pass


@pytest.fixture
def screens(monkeypatch):
    camera, shown = StandInCamera(), []
    real_draw = app.draw

    def draw(frame, lines, *rest):
        wanted = lines[0].split("  ")[1].lower().replace(" ", "_")
        camera.shape = "fist" if wanted == NO_SEAL else wanted
        real_draw(frame, lines, *rest)

    monkeypatch.setattr(app, "HandFinder", StandInFinder)
    monkeypatch.setattr(app, "open_camera", lambda *_: camera)
    monkeypatch.setattr(app, "draw", draw)
    monkeypatch.setattr(app, "COUNTDOWN_S", 0.02)
    monkeypatch.setattr(cv2, "imshow", lambda _window, shot: shown.append(shot))
    monkeypatch.setattr(cv2, "destroyAllWindows", lambda: None)
    return shown


def test_scoring_films_every_seal(screens, monkeypatch, caplog):
    monkeypatch.setattr(app, "pressed_key", lambda: ord(" "))
    with caplog.at_level("INFO", logger="gestures"):
        assert app.test(SETTINGS | {"record_seconds": 0.3}) == 0
    assert "4 of 4 seals would reach the game, 0 wrong ones" in caplog.text
    assert screens


def test_scoring_can_be_stopped(screens, monkeypatch):
    monkeypatch.setattr(app, "pressed_key", lambda: app.KEY_ESC)
    assert app.test(SETTINGS) == 1


def test_missing_hand_finder_is_explained(monkeypatch):
    def missing():
        raise FileNotFoundError("hand_landmarker.task")

    monkeypatch.setattr(app, "HandFinder", missing)
    with pytest.raises(RuntimeError, match="hand finder is not set up"):
        app.run(SETTINGS, preview=False)


def side_view(shape, degrees, rng, mirrored, fingers_drawn_apart=False):
    """A hand turned to the side the way MediaPipe reports it: its depth is partly a guess, and a
    hidden crossing comes out as two fingers next to each other."""
    hand = skeleton(shape, rng, turn=0.0)
    hand -= hand[0]
    if fingers_drawn_apart:
        hand[8, 0], hand[12, 0] = min(hand[8, 0], hand[12, 0]), max(hand[8, 0], hand[12, 0])
    a = np.radians(degrees)
    hand = hand @ np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]).T
    hand[:, 2] += rng.normal(0, 0.12 * np.linalg.norm(hand[9]), 21)
    return hand * [-1 if mirrored else 1, 1, 1]


@pytest.mark.parametrize("degrees", [-90, -75, -60, 60, 75, 90])
def test_crossed_fingers_from_the_side(degrees):
    rng = np.random.default_rng(9)
    right = 0
    for i in range(100):
        name, confidence = read_seal(side_view("crossed_fingers", degrees, rng, i % 2, True), SETTINGS["seals"])
        right += name == "crossed_fingers" and confidence >= SETTINGS["min_confidence"]
    assert right >= 90, right


@pytest.mark.parametrize("shape", ["fist", "one_finger", "open_hand", "thumb_pinky", "index_pinky"])
def test_other_shapes_from_the_side_are_not_crossed_fingers(shape):
    rng = np.random.default_rng(10)
    for degrees in (-90, -60, 60, 90):
        wrong = 0
        for i in range(100):
            name, confidence = read_seal(side_view(shape, degrees, rng, i % 2), SETTINGS["seals"])
            wrong += name == "crossed_fingers" and confidence >= SETTINGS["min_confidence"]
        assert wrong <= 1, (degrees, wrong)
