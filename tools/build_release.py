"""Builds the finished game: python tools/build_release.py [camera] [game] [zip]   (no words = all)

  camera  the camera helper as a program without Python (PyInstaller, only for the system you
          are on) -> build/camera/seal_camera/
  game    Windows, Linux and macOS versions of the game -> build/<system>/
  zip     packs each one with its notices -> build/release/

Needs: Godot 4.8 (GODOT below or in the environment), its export templates in build/_templates/
and a Python with mediapipe and pyinstaller in build/_pyenv/.
"""
import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build"
SERVICE = ROOT / "gesture_service"
GODOT = os.environ.get("GODOT", "C:/Godot/Godot.exe")
CAMERA_PYTHON = BUILD / "_pyenv/Scripts/python.exe"
VERSION = "1.0"
# MediaPipe drags these in, but hand tracking never uses them (jaxlib alone is 200 MB).
UNUSED = ["jax", "jaxlib", "matplotlib", "scipy", "sentencepiece", "sounddevice", "pandas",
          "IPython", "tkinter", "pytest", "PIL", "opt_einsum", "ml_dtypes"]
STUBS = '''import sys, types
# MediaPipe's drawing helper wants matplotlib when it is loaded; the game draws the hand itself.
for name in ("matplotlib", "matplotlib.pyplot"):
    sys.modules[name] = types.ModuleType(name)
sys.modules["matplotlib"].pyplot = sys.modules["matplotlib.pyplot"]
'''
GAMES = {"windows": ("Windows Desktop", "Sealstrike.exe"), "linux": ("Linux", "Sealstrike.x86_64"),
         "macos": ("macOS", "Sealstrike-macOS.zip")}
# A plain text guide instead of the README: its pictures and links only work on GitHub.
NOTES = ["docs/HOW_TO_PLAY.txt", "LICENSE", "LICENSE-ART.md", "THIRD_PARTY_NOTICES.txt"]


def camera() -> None:
    work = BUILD / "camera"
    work.mkdir(parents=True, exist_ok=True)
    hook = work / "stubs.py"
    hook.write_text(STUBS, encoding="utf-8")
    command = [str(CAMERA_PYTHON), "-m", "PyInstaller", "--noconfirm", "--onedir", "--noconsole",
               "--name", "seal_camera", "--distpath", str(work), "--workpath", str(work / "work"),
               "--specpath", str(work), "--paths", str(SERVICE), "--runtime-hook", str(hook),
               "--collect-data", "mediapipe", "--collect-binaries", "mediapipe"]
    for name in UNUSED:
        command += ["--exclude-module", name]
    subprocess.run([*command, str(SERVICE / "app.py")], check=True)
    out = work / "seal_camera"
    shutil.copy(SERVICE / "settings.json", out)
    shutil.copytree(SERVICE / "model", out / "model", dirs_exist_ok=True)


def game() -> None:
    # From a copy, so an open Godot editor is never disturbed.
    copy = BUILD / "export_project"
    for name in ("assets", "data", "drafts", "scenes", "scripts", "shaders"):
        shutil.rmtree(copy / name, ignore_errors=True)
        shutil.copytree(ROOT / name, copy / name)
    shutil.rmtree(copy / ".godot", ignore_errors=True)  # an old cache may point at old file ids
    (copy / "gesture_service").mkdir(exist_ok=True)
    shutil.copy(SERVICE / "settings.json", copy / "gesture_service")
    for name in ("project.godot", "default_bus_layout.tres"):
        shutil.copy(ROOT / name, copy)
    presets = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    templates = (BUILD / "_templates").as_posix()
    (copy / "export_presets.cfg").write_text(presets.replace("res://build/_templates", templates), encoding="utf-8")
    subprocess.run([GODOT, "--headless", "--path", str(copy), "--import"], check=True)
    for system, (preset, name) in GAMES.items():
        folder = BUILD / system
        folder.mkdir(parents=True, exist_ok=True)
        subprocess.run([GODOT, "--headless", "--path", str(copy), "--export-release", preset, str(folder / name)], check=True)
        print("made", folder / name)
    shutil.copytree(BUILD / "camera/seal_camera", BUILD / "windows/seal_camera", dirs_exist_ok=True)


def pack() -> None:
    release = BUILD / "release"
    release.mkdir(exist_ok=True)
    for system in GAMES:
        target = release / f"Sealstrike-{VERSION}-{system}.zip"
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
            for path in sorted((BUILD / system).rglob("*")):
                if path.is_file() and "logs" not in path.parts:
                    entry = zipfile.ZipInfo.from_file(path, Path("Sealstrike") / path.relative_to(BUILD / system))
                    entry.compress_type = zipfile.ZIP_DEFLATED
                    if system == "linux":  # Windows does not know the "may be started" mark
                        entry.create_system, entry.external_attr = 3, 0o100755 << 16
                    bundle.writestr(entry, path.read_bytes())
            for note in NOTES:
                bundle.write(ROOT / note, Path("Sealstrike") / Path(note).name)
        print(target, target.stat().st_size // 1_000_000, "MB")


STEPS = {"camera": camera, "game": game, "zip": pack}
if __name__ == "__main__":
    for step in sys.argv[1:] or STEPS:
        STEPS[step]()
