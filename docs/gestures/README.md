# Hand-seal recognition

![From your hand to the ultimate](diagrams/overview.svg)

**In one sentence:** Google's MediaPipe finds 21 joints of your hand, and simple written rules check which fingers are up.
Nothing is trained, so it works at once.

Three methods were compared; the other two (own models trained on recordings) were removed.

## Try it
In a terminal, in the project folder:

1. In the game: **Hand seals** in the main menu, **Camera ON**. (Or `python gesture_service/app.py run` for a window with the camera picture.)
2. Start a fight. Which seal starts what is in `gesture_service/settings.json` under `moves`:
   open hand, index + pinky, thumb + pinky = seal arts 1, 2, 3; crossed fingers = the ultimate.
3. `python gesture_service/app.py test` - films each seal once and scores it (about 1 minute, nothing is saved).

**Esc** stops. Click the camera window first, so it gets the key.

## How it works, step by step
1. **Find the hand.** MediaPipe looks at the whole picture and gives 21 points in 3D: the wrist and 4 per finger.
2. **Measure.** Three kinds of numbers, none of which depend on where the hand is or how big it is:
   - *reach* of a finger: distance wrist to fingertip, divided by wrist to middle joint. Up is above about 1.2, folded below about 1.1.
   - *thumb*: distance from the thumb tip to the root of the middle finger, in palm lengths. Out is above about 0.6.
   - *cross*: is the middle fingertip on its normal side of the index fingertip? In the photos a V sign gave +0.27 and
     crossed fingers gave 0.00 to -0.19.
3. **Rules.** Each check slides from 0 (surely not) to 1 (surely yes) instead of a hard yes or no:

   | Seal | Index | Middle | Ring | Little | Thumb | Extra |
   |---|---|---|---|---|---|---|
   | Crossed fingers | up | up | folded | folded | any | crossed |
   | Open hand | up | up | up | up | out | |
   | Thumb + pinky | folded | folded | folded | out | out | |
   | Index + pinky | up | folded | folded | up | any | |

   **Crossed fingers from the side** (the usual way to make it here) has two extra rules, because one finger hides the other:
   - MediaPipe cannot see the crossing there and draws the fingers side by side. So when the hand is turned sideways
     (the knuckle row looks short), two raised fingers that cover each other count as crossed.
   - Folded fingers measure too long there, so "clearly shorter than the two raised fingers" also counts as folded.

4. **The worst check decides.** Example: index 1.0, middle 1.0, ring 0.9, little 0.8, crossed 0.3 gives 0.3, so it is not a seal.
5. **Seal filter.** At least 0.65 sure, 5 pictures in a row.

## Good
- No recording. Works anywhere in the picture, with either hand, turned or upside down.
- You can read exactly why it said yes or no, and change one number to fix it.

## Weak
- The limits are the same for everyone; your way of making a seal may sit just outside them.
- Every new seal needs a new rule, and a hard-to-describe shape is hard to write down.
- From the side, two raised fingers that are NOT crossed also count as crossed fingers. The camera sees almost the same
  picture. No other seal uses that shape.
- When a hand points at the camera, or fingers hide each other, MediaPipe guesses the joints and the rules believe it.

## What was measured
On 2026-12-27, one single photo per hand, hands of strangers in photos from the internet:

| Crossed fingers | Open hand | Index + pinky | Thumb + pinky | All seals | Other hands wrongly read as a seal |
|---|---|---|---|---|---|
| 2 of 3 | 5 of 5 | 7 of 9 | 8 of 12 | **22 of 29** | 2 of 21 |

- Few photos, and the limits were chosen while looking at these same photos, so the numbers are a little too kind.
- None shows crossed fingers fully from the side. That was tried live and found reliable (2026-12-29).
- The game also needs 5 pictures in a row, which removes many single mistakes.

## Safety and privacy
- Camera pictures stay in memory and are never saved.
- Messages go to `127.0.0.1` only, which is this PC.
- **MediaPipe is fixed at 0.10.21 on purpose.** Newer versions are
  [reported to send usage data to Google](https://github.com/google-ai-edge/mediapipe/issues/6291), with no documented way
  to switch it off. In 0.10.21 no such code was found and no connection was seen in a 30-second run. Please do not upgrade it.
- Everything installed is listed with fingerprints (hashes) in `requirements.txt`, and lives in `gesture_service/.venv/`.
- Hard rule 2: nothing is trained, so there is no dataset. The hand *finder* is Google's ready-made one. The test photos were
  never part of the project.

## Files

| File | Job |
|---|---|
| `app.py` | Commands, camera window, logs |
| `settings.json` | All settings, shared with the game |
| `camera.py` | Newest webcam picture |
| `hand_points.py` | MediaPipe and the measuring |
| `finger_rules.py` | The rules (limits at the top) |
| `seal_filter.py` | A seal counts once, after 5 sure pictures in a row |
| `seal_sender.py` | The UDP message |
| `scripts/gestures/` (Godot) | Receives seals, finds the move, shows the text |

## Logs
Every run writes `gesture_service/logs/<date>_<command>.log`: settings, what was seen and when it changed, every seal, speed,
errors. No pictures. Not in git.

## Setting it up again (new PC)
```
uv venv gesture_service/.venv --python 3.12
uv pip install --python gesture_service/.venv/Scripts/python.exe --require-hashes -r gesture_service/requirements.txt
curl -o gesture_service/model/hand_landmarker.task https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task
```
SHA-256 of the hand model: `fbc2a30080c3c557093b5ddfc334698132eb341044ccee322ccf8bcf3607cde1`

Automatic tests: `gesture_service/.venv/Scripts/python -m pytest gesture_service/tests`
Diagram: `python tools/make_gesture_diagrams.py`
