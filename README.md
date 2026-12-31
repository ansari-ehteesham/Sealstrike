# Sealstrike

**A 2D anime-style fighting game you can play with your hands.** Make a seal in front of your webcam and your fighter casts the move. It plays with keyboard or gamepad too.

### [⬇ Download for Windows](https://github.com/ansari-ehteesham/Sealstrike/releases/latest/download/Sealstrike-1.0-windows.zip)  ·  [All downloads](https://github.com/ansari-ehteesham/Sealstrike/releases/latest)

![Title screen](docs/images/title.jpg)

| | |
|---|---|
| ![Hand seals in a fight](docs/images/hand_seals_in_a_fight.jpg) | ![Inkbound Scroll](docs/images/inkbound_scroll.jpg) |
| ![Tide Palm](docs/images/tide_palm.jpg) | ![Rising Pyre](docs/images/rising_pyre.jpg) |
| ![Falling Spark](docs/images/falling_spark.jpg) | ![Silent Horizon](docs/images/silent_horizon.jpg) |
| ![Finisher cut-in](docs/images/cut_in.jpg) | ![Stage select](docs/images/select.jpg) |

**Contents:** [Features](#features) · [Download and install](#download-and-install) · [System requirements](#system-requirements) · [Controls](#controls) · [Hand seals](#hand-seals) · [Problems and fixes](#problems-and-fixes) · [Run from source](#run-from-source) · [Credits](#credits-and-licence)

## Features
- **Two fighters.** Kairo: quick fists, fast feet. Seiran: long reach, calm timing.
- **Three seal arts each** (fire, water, lightning, wind) and one spoken, cinematic **ultimate** each: *Inkbound Scroll* and *Silent Horizon*.
- **Four ways to play:** arcade (four trials), versus computer (Easy to Master), two players on one PC, practice.
- **Four stages:** a lantern courtyard, a volcano ledge, a waterfall terrace and a world of ink.
- **Hand tracking on your own PC.** The camera picture is never saved or sent anywhere.

## Download and install

| System | File | Hand seals by webcam | Tested |
|---|---|---|---|
| **Windows 10 / 11** (64-bit) | [Sealstrike-1.0-windows.zip](https://github.com/ansari-ehteesham/Sealstrike/releases/latest/download/Sealstrike-1.0-windows.zip) (223 MB) | Yes, built in | Yes, on Windows 11 |
| **Linux** (64-bit Intel / AMD) | [Sealstrike-1.0-linux.zip](https://github.com/ansari-ehteesham/Sealstrike/releases/latest/download/Sealstrike-1.0-linux.zip) (92 MB) | Only [from source](#run-from-source) | Not yet |
| **macOS** (Intel and Apple Silicon) | [Sealstrike-1.0-macos.zip](https://github.com/ansari-ehteesham/Sealstrike/releases/latest/download/Sealstrike-1.0-macos.zip) (120 MB) | Only [from source](#run-from-source) | Not yet |

### Windows
1. Download the zip.
2. Right-click it, choose **Extract All**, and open the new `Sealstrike` folder. Do not start the game from inside the zip.
3. Double-click **Sealstrike.exe**. There is nothing to install.
4. Windows may show a blue *"Windows protected your PC"* box, because the game is not signed by a paid certificate. Choose **More info**, then **Run anyway**.

Keep the `seal_camera` folder next to `Sealstrike.exe`: it is the hand tracking.

### Linux
```
unzip Sealstrike-1.0-linux.zip
chmod +x Sealstrike/Sealstrike.x86_64
./Sealstrike/Sealstrike.x86_64
```

### macOS
1. Unzip the download, then unzip `Sealstrike-macOS.zip` inside it, and start **Sealstrike**.
2. macOS will refuse at first, because the app is not registered with Apple. Open **System Settings → Privacy & Security** and choose **Open Anyway**.

**To uninstall,** delete the folder. Your settings are kept in `%APPDATA%\Godot\app_userdata\Sealstrike` (Windows); delete that too if you like.

## System requirements

| | Minimum | Recommended |
|---|---|---|
| **System** | Windows 10 (64-bit) | Windows 11 (64-bit) |
| **Processor** | 64-bit Intel or AMD with SSE4.2; 4 cores for hand seals | 4 cores from 2020 or newer, such as Intel Core i5-11300H |
| **Memory** | 4 GB | 8 GB |
| **Graphics** | Built-in graphics with OpenGL 3.3 or Direct3D 11 | Intel Iris Xe or better. No graphics card needed |
| **Free disk space** | 700 MB (450 MB after deleting the zip) | the same |
| **Screen** | 1280 × 720 | 1920 × 1080 or more |
| **Webcam** | Only for hand seals; any 640 × 480 camera | The same, in a well-lit room |
| **Internet** | Only for the download | the same |

Linux: a distribution from 2018 or later. macOS: 11 or later on Intel, 13 or later on Apple Silicon.

*Where these come from:* the recommended column is the laptop the game was tested on (Core i5-11300H, Iris Xe, 16 GB, 3200 × 2000 screen), where it runs at 57 to 60 FPS with the camera on. There the game uses about 1 GB of memory and the hand tracking about 0.2 GB. The minimum column is an estimate from those numbers and from [Godot's own requirements](https://docs.godotengine.org/en/4.8/about/system_requirements.html); it was not tried on such a PC.

## Controls
| | Player one | Player two | Gamepad |
|---|---|---|---|
| Move, crouch | A D, S | ← →, ↓ | Stick |
| Jump | W or Space | ↑ | A |
| Dash | tap a direction twice | the same | the same |
| Block | hold away from the opponent | the same | the same |
| Punch (again to follow up), kick | J, K | Num 1, Num 2 (or `,` `.`) | X, B |
| Seal arts | U, I, O | Num 4, 5, 6 (or `[` `]` `'`) | RB, LB, RT |
| Ultimate | L | Num 3 (or `/`) | Y |
| Pause | Esc | Esc | Start |

Alone against the computer, the arrow keys move you too. Seal arts and ultimates cost **Spirit**, the blue bar: it fills over time and when you hit. New here? Start with **Practice**, where Spirit refills by itself.

## Hand seals
1. In the main menu open **Hand seals** and choose **Camera ON**. The first start takes a few seconds.
2. Hold one hand up to the camera. You see it as a glowing drawing, and a seal lights up when it counts.
3. Go back and fight. Your hand is shown under the clock.

![Hand seals screen](docs/images/hand_seals.jpg)

| Seal | Kairo | Seiran |
|---|---|---|
| Open hand | Cinder Fist (fire bolt) | Tide Palm (water bolt) |
| Index and little finger up | Rising Pyre (fire pillar) | Falling Spark (lightning) |
| Thumb and little finger out | Scarf Gale (gust) | Still Wind (gust) |
| Crossed fingers, hand sideways | **Inkbound Scroll** | **Silent Horizon** |

**Privacy:** the camera picture never leaves your computer and is never saved. The camera starts only when you turn it on.

## Problems and fixes
| Problem | Try this |
|---|---|
| "Windows protected your PC" | **More info → Run anyway**. The game is not signed. |
| The camera does not start | Close other programs that use it (Teams, Zoom, a browser). In Windows: **Settings → Privacy & security → Camera**, allow **desktop apps**. |
| Hand seals are missing | The `seal_camera` folder must be next to `Sealstrike.exe`. Extract the whole zip. |
| The wrong camera is used | Choose another one on the **Hand seals** screen. |
| Seals are not recognised | More light, whole hand in view, fingers clearly apart, and hold still for a moment. Make crossed fingers with the hand turned sideways. |
| The game is slow | In **Options**, turn **Full resolution** and **Stage effects** off, or turn the camera off. |
| The picture looks a little soft on a 4K screen | Turn **Full resolution** on in **Options** (needs a stronger graphics card). |

Something else? [Open an issue](https://github.com/ansari-ehteesham/Sealstrike/issues) and say which system you use and what happened.

## How the hand tracking works
```
webcam -> seal_camera (Python) ------------------------------> Sealstrike (Godot)
          1. MediaPipe finds 21 finger points   small messages   draws your hand,
          2. written rules name the seal        on this PC only  starts the move
          3. it must hold for 5 pictures        (UDP 127.0.0.1)
```
Two programs, so the camera cannot hold up the fight. No model was trained for this: the rules are plain numbers you can read and change. More: [docs/gestures/README.md](docs/gestures/README.md).

## Run from source
You need [Godot 4.8](https://godotengine.org/download) (the standard version).

1. Get the code: `git clone https://github.com/ansari-ehteesham/Sealstrike.git`
2. Open the folder in Godot and press **F5**. The game plays with the keyboard at once.
3. For the camera you also need Python 3.12. In the `gesture_service` folder:
   ```
   python -m venv .venv
   .venv\Scripts\python -m pip install -r requirements.txt        (Linux, macOS: .venv/bin/python)
   curl --create-dirs -o model/hand_landmarker.task https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task
   ```
   Then turn the camera on in the game.

Tests of the hand tracking: `python -m pytest gesture_service/tests`. To build the downloads yourself: `python tools/build_release.py` (what it needs is written at the top of the file).

## Credits and licence
Made with Godot 4.8, MediaPipe and OpenCV, and Kokoro-82M for the voices. The pictures were made with AI picture and video tools, then cut, cleaned and animated. Music and sound effects are generated by the scripts in `tools/`. Licences of everything used: [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).

The opening film of Silent Horizon was generated by **Kling AI**.

Sealstrike is a free, non-commercial learning project. The **code** is open source under the [MIT licence](LICENSE). The **art and sound** are [CC BY-NC 4.0](LICENSE-ART.md): share and change them, name Sealstrike, no commercial use. The Kling film is not covered; see [LICENSE-ART.md](LICENSE-ART.md).
