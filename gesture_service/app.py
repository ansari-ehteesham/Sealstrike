"""Sealstrike gesture app: watches the webcam and tells the game which hand seal it sees.

    python gesture_service/app.py run       recognise seals and send them to the game
    python gesture_service/app.py test      score the seals on your hand (about 1 minute)
    python gesture_service/app.py camera    check that the webcam works
    python gesture_service/app.py send crossed_fingers      fake one seal, no camera

MediaPipe finds the finger joints and written rules name the seal (docs/gestures/README.md).

Camera pictures stay in memory and are never saved.
Every run writes a log to gesture_service/logs/.
"""

import argparse
import logging
import subprocess
import sys
import time
from collections import Counter
from pathlib import Path

FOLDER = Path(__file__).resolve().parent
VENV_PYTHON = FOLDER / ".venv" / "Scripts" / "python.exe"
if __name__ == "__main__" and not getattr(sys, "frozen", False) and VENV_PYTHON.exists() and Path(sys.prefix).resolve() != VENV_PYTHON.parents[1]:
    # MediaPipe lives in this folder's own environment; plain "python app.py" switches to it.
    sys.exit(subprocess.call([str(VENV_PYTHON), *sys.argv]))

import cv2
import numpy as np

from camera import Camera
from config import LOG_FOLDER, NO_SEAL, PACKAGED, load_settings
from finger_rules import explain, read_seal
from hand_points import HandFinder
from parent_watch import GameWatch
from seal_filter import SealFilter
from seal_sender import SealSender

WINDOW = "Sealstrike gestures"
COUNTDOWN_S = 1.5
SENT_SHOWN_S = 1.0
STATUS_EVERY_S = 1.0
EXPLAIN_EVERY = 5  # camera frames between two lines of hand measurements in the log
KEY_ESC = 27
GOLD, GREEN, RED, WHITE = (60, 190, 250), (90, 220, 90), (70, 70, 240), (240, 240, 240)
BONES = [(0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (5, 6), (6, 7), (7, 8), (5, 9), (9, 10), (10, 11),
         (11, 12), (9, 13), (13, 14), (14, 15), (15, 16), (13, 17), (0, 17), (17, 18), (18, 19), (19, 20)]

HOW_TO = {
    "crossed_fingers": "hand turned SIDEWAYS, middle crossed over index, others folded",
    "open_hand": "flat open hand, all five fingers spread",
    "thumb_pinky": "thumb and little finger out, others folded",
    "index_pinky": "index and little finger up, others folded",
}
# Everything that must NOT count as a seal, one kind per take.
NO_SEAL_HOW_TO = [
    "empty picture, then lean your face and shoulder in",
    "relaxed hand and fist, moving around",
    "two fingers up side by side, NOT crossed",
    "one finger up, then three, hand going in and out",
]
log = logging.getLogger("gestures")


def start_log(command: str) -> Path | None:
    log.setLevel(logging.DEBUG)
    log.handlers[:] = []
    if sys.stdout is not None:  # a packaged app without a console window has nowhere to print
        to_screen = logging.StreamHandler(sys.stdout)
        to_screen.setLevel(logging.INFO)
        to_screen.setFormatter(logging.Formatter("%(message)s"))
        log.addHandler(to_screen)
    if PACKAGED:
        # The shipped app writes no logs: players did not ask for files about their hands.
        return None
    LOG_FOLDER.mkdir(exist_ok=True)
    path = LOG_FOLDER / f"{time.strftime('%Y-%m-%d_%H-%M-%S')}_{command}.log"
    to_file = logging.FileHandler(path, encoding="utf-8")
    to_file.setFormatter(logging.Formatter("%(asctime)s.%(msecs)03d  %(levelname)-7s %(message)s", "%H:%M:%S"))
    log.addHandler(to_file)
    return path


def draw(frame, lines, color, progress=0.0, points=None):
    """A mirrored preview, like a mirror, with the hand points and some text."""
    shown = frame.copy()
    if points is not None:
        for a, b in BONES:
            cv2.line(shown, tuple(map(int, points[a])), tuple(map(int, points[b])), GREEN, 2, cv2.LINE_AA)
    shown = cv2.flip(shown, 1)
    # Text goes in a strip above the picture, so it never covers the hand.
    strip = np.full((14 + 24 * len(lines), shown.shape[1], 3), 20, np.uint8)
    for i, line in enumerate(lines):
        cv2.putText(strip, line, (10, 24 + 24 * i), cv2.FONT_HERSHEY_SIMPLEX, 0.52, WHITE, 1, cv2.LINE_AA)
    shown = np.vstack([strip, shown])
    if progress > 0.0:
        height, width = shown.shape[:2]
        cv2.rectangle(shown, (0, height - 12), (int(width * min(progress, 1.0)), height), color, -1)
    cv2.imshow(WINDOW, shown)


def pressed_key() -> int:
    key = cv2.waitKey(1) & 0xFF
    if cv2.getWindowProperty(WINDOW, cv2.WND_PROP_VISIBLE) < 1:
        return KEY_ESC
    return key


def open_camera(settings, source=None) -> Camera:
    return Camera(settings["camera_index"] if source is None else source,
                  settings["camera_width"], settings["camera_height"])


def drawn_points(found):
    return None if found is None else found[1]


def nice(name: str) -> str:
    return name.replace("_", " ")


def open_finder() -> HandFinder:
    try:
        return HandFinder()
    except (ImportError, FileNotFoundError) as problem:
        raise RuntimeError(f"The hand finder is not set up (see docs/gestures/README.md): {problem}") from problem


def answer_for(found, settings) -> tuple[str, float]:
    """(seal, confidence) for what the hand finder returned."""
    return (NO_SEAL, 1.0) if found is None else read_seal(found[0], settings["seals"])


def record_takes(settings, plan, finder):
    """Films every (take, seal) of the plan. Returns (seal, finds) rows, or None if stopped."""
    recorded = []
    camera = open_camera(settings)
    try:
        while len(recorded) < len(plan):
            take, name = plan[len(recorded)]
            how = NO_SEAL_HOW_TO[take % len(NO_SEAL_HOW_TO)] if name == NO_SEAL else HOW_TO.get(name, "")
            title = f"{len(recorded) + 1}/{len(plan)}  {nice(name).upper()}"
            finds = _record_take(camera, settings, title, how, finder)
            if finds is None:
                log.info("Stopped.")
                return None
            if finds == "redo":
                if recorded:
                    log.debug("redo %s", recorded.pop()[0])
                continue
            recorded.append((name, finds))
            log.debug("take %d %s: %d frames, hand found in %d", take, name, len(finds),
                      sum(found is not None for found in finds))
    finally:
        camera.close()
        cv2.destroyAllWindows()
    return recorded


def _record_take(camera, settings, title, how, finder):
    """Waits for Space, counts down, collects what the hand finder saw. None = stop, "redo" = previous again."""
    seconds = settings["record_seconds"]
    space_at = None
    finds = []
    while True:
        frame = camera.next_frame()
        if frame is None:
            raise RuntimeError("The camera stopped sending pictures.")
        now = time.monotonic()
        elapsed = -1.0 if space_at is None else now - space_at - COUNTDOWN_S
        found = finder.find(frame)
        if elapsed >= 0.0:
            finds.append(found)
        if space_at is None:
            text, color = "SPACE = record   R = redo previous   Esc = stop", GOLD
        elif elapsed < 0.0:
            text, color = "Get ready...", GOLD
        else:
            text, color = "Recording: move and tilt the hand a little", RED
        draw(frame, [title, how, text], color, max(elapsed, 0.0) / seconds, drawn_points(found))
        key = pressed_key()
        if key == KEY_ESC:
            return None
        if space_at is None and key == ord("r"):
            return "redo"
        if space_at is None and key == ord(" "):
            space_at = now
        if elapsed >= seconds:
            return finds


def show_scores(rows, sure: float) -> None:
    """rows: (true seal, answer, confidence)."""
    for name in dict.fromkeys(truth for truth, _, _ in rows):
        mine = [(answer, conf) for truth, answer, conf in rows if truth == name]
        # An unsure answer counts as "no seal" in the game, so it does here too.
        final = [answer if conf >= sure else NO_SEAL for answer, conf in mine]
        right = sum(answer == name for answer in final) / len(final)
        wrong = Counter(a for a in final if a not in (name, NO_SEAL))
        note = "   mistaken for: " + ", ".join(
            f"{nice(a)} {n / len(final):.0%}" for a, n in wrong.most_common(2)) if wrong else ""
        log.info("  %-16s %4.0f%% right%s", nice(name), right * 100, note)


def test(settings) -> int:
    """Films every seal once and scores the answers. Nothing is saved."""
    finder = open_finder()
    try:
        plan = [(0, name) for name in settings["seals"]] + [(i, NO_SEAL) for i in range(len(NO_SEAL_HOW_TO))]
        recorded = record_takes(settings, plan, finder)
    finally:
        finder.close()
    if recorded is None:
        return 1
    rows, false_seals, caught = [], 0, 0
    for name, finds in recorded:
        answers = [answer_for(found, settings) for found in finds]
        rows += [(name, *answer) for answer in answers]
        seal_filter = make_filter(settings)
        sent = [s for s in (seal_filter.update(*a) for a in answers) if s is not None]
        caught += name in sent
        false_seals += sum(s != name for s in sent)
    log.info("\n%d of %d seals would reach the game, %d wrong ones. Single frames:",
             caught, len(settings["seals"]), false_seals)
    show_scores(rows, settings["min_confidence"])
    return 0


def make_filter(settings) -> SealFilter:
    return SealFilter(settings["steady_frames"], settings["release_frames"], settings["min_confidence"])


def run(settings, source=None, preview=True, game_pid=0) -> int:
    """game_pid: the game that started this app. It stops by itself when that game is gone."""
    sender = SealSender(settings["port"])
    sender.send_status("starting")
    try:
        return _watch(settings, source, preview, GameWatch(game_pid), sender)
    except RuntimeError as problem:
        # The game shows this to the player; repeated in case the game is still loading.
        for _ in range(3):
            sender.send_status("no_camera" if "camera" in str(problem).lower() else "error")
            time.sleep(0.3)
        raise


def _watch(settings, source, preview, game, sender) -> int:
    finder = open_finder()
    seal_filter = make_filter(settings)
    status_at = 0.0
    log.info("Watching for seals. %s", "Esc = stop (click the camera window first)." if preview else "Ctrl+C stops it.")
    sent, sent_at = "", -SENT_SHOWN_S
    last = ""
    frames, work = 0, []
    camera = None
    started = time.monotonic()
    try:
        camera = open_camera(settings, source)
        started = time.monotonic()
        while (frame := camera.next_frame()) is not None:
            if not game.is_running():
                log.info("The game has closed.")
                break
            if time.monotonic() - status_at > STATUS_EVERY_S:
                status_at = time.monotonic()
                sender.send_status("watching")
            begin = time.perf_counter()
            found = finder.find(frame)
            name, confidence = answer_for(found, settings)
            if found is not None and frames % EXPLAIN_EVERY == 0:
                log.debug("frame %d crossed fingers checks: %s", frames, explain(found[0]))
            if name != last:
                log.debug("frame %d sees %s %.2f", frames, name, confidence)
                last = name
            seal = seal_filter.update(name, confidence)
            if seal is not None:
                sender.send(seal, confidence)
                sent, sent_at = seal, time.monotonic()
                log.info("SEAL %s  %.0f%%  (sent to the game)", nice(seal), confidence * 100)
            sender.send_hand(drawn_points(found), frame.shape[1], frame.shape[0], name, confidence,
                             min(seal_filter.count / settings["steady_frames"], 1.0))
            work.append((time.perf_counter() - begin) * 1000)
            frames += 1
            if preview:
                fresh = time.monotonic() - sent_at < SENT_SHOWN_S
                lines = [f"Sees:  {nice(name)} {confidence:.0%}", f"SENT: {nice(sent)}" if fresh else "Esc = stop"]
                draw(frame, lines, GREEN if fresh else GOLD,
                     seal_filter.count / settings["steady_frames"], drawn_points(found))
                if pressed_key() == KEY_ESC:
                    break
    except KeyboardInterrupt:
        pass
    finally:
        if camera is not None:
            camera.close()
        finder.close()
        if preview:
            cv2.destroyAllWindows()
    if frames:
        log.info("%d frames, %.0f per second, recognising took %.1f ms a frame (slowest %.1f).", frames,
                 frames / (time.monotonic() - started), np.median(work), max(work))
    return 0


def check_camera(settings) -> int:
    begin = time.monotonic()
    camera = open_camera(settings)
    try:
        frame = camera.next_frame(timeout=15.0)
        if frame is None:
            log.info("The camera opened but sends no pictures.")
            return 1
        opened = time.monotonic() - begin
        begin, count = time.monotonic(), 0
        while time.monotonic() - begin < 3.0 and (newer := camera.next_frame()) is not None:
            frame = newer
            count += 1
        height, width = frame.shape[:2]
        log.info("Camera works: %dx%d, %.0f pictures a second, first picture after %.1f s, "
                 "brightness %.0f of 255.", width, height, count / 3.0, opened, frame.mean())
    finally:
        camera.close()
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("command", choices=["run", "test", "camera", "send"])
    parser.add_argument("seal", nargs="?", help="for send: the seal to fake")
    parser.add_argument("--source", help="a video file instead of the webcam (tests)")
    parser.add_argument("--no-preview", action="store_true")
    parser.add_argument("--camera", type=int, help="which camera: 0 is the first")
    parser.add_argument("--game-pid", type=int, default=0, help="stop when this program ends (set by the game)")
    args = parser.parse_args()
    settings = load_settings()
    if args.camera is not None:
        settings["camera_index"] = args.camera
    path = start_log(args.command)
    log.debug("command: %s", " ".join(sys.argv[1:]))
    log.debug("settings: %s", settings)
    try:
        code = _do(args, settings)
    except RuntimeError as error:
        log.error("%s", error)
        code = 1
    except Exception:
        log.exception("Unexpected problem")
        code = 1
    log.debug("ended with code %d", code)
    if path is not None:
        print(f"Log: {path}")
    return code


def _do(args, settings) -> int:
    if args.command == "run":
        return run(settings, args.source, not args.no_preview, args.game_pid)
    if args.command == "test":
        return test(settings)
    if args.command == "camera":
        return check_camera(settings)
    if args.seal not in settings["seals"]:
        log.info("Choose one of: %s", ", ".join(settings["seals"]))
        return 1
    SealSender(settings["port"]).send(args.seal, 1.0)
    log.info("Sent %s.", args.seal)
    return 0


if __name__ == "__main__":
    sys.exit(main())
