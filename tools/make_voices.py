"""Makes the spoken lines of the two ultimates: assets/audio/voice/*.wav

Text -> Kokoro-82M (text-to-speech, Apache 2.0 licence, runs on this PC) -> a little studio
work in numpy: deeper or brighter, denser, and a hall around it.

Run with the voice tool's own Python (see build/_voice, not part of the game):
    build/_voice/env/Scripts/python.exe tools/make_voices.py
The model files (kokoro-v1.0.onnx, voices-v1.0.bin) come from the kokoro-onnx releases page.
"""
from dataclasses import dataclass
from pathlib import Path

import numpy as np
import soundfile
from kokoro_onnx import Kokoro

ROOT = Path(__file__).resolve().parent.parent
MODEL = ROOT / "build/_voice/model"
OUT = ROOT / "assets/audio/voice"
RATE = 44100


@dataclass
class Voice:
    name: str          # Kokoro's voice
    language: str
    speed: float
    pitch: float       # 0.93 = deeper, 1.03 = brighter
    drive: float       # how dense and pushed it sounds
    hall: float        # how much echo, 0..1
    hall_seconds: float
    lines: dict[str, str]


VOICES = {
    "kairo": Voice("am_fenrir", "en-us", 1.0, 1.0, 2.6, 0.16, 0.9, {
        "name": "Ink bound, Scroll!",
        "line_1": "Every strike I throw, is written in ink!",
        "line_2": "Your story ends on my page!",
    }),
    "seiran": Voice("bm_george", "en-gb", 0.84, 0.93, 1.6, 0.34, 2.2, {
        "name": "Silent Horizon.",
        "line_1": "Beyond this line, even light must kneel.",
        "line_2": "Be still. The stars are listening.",
    }),
}


def resample(sound: np.ndarray, factor: float) -> np.ndarray:
    """factor 2 = twice as many samples."""
    spots = np.arange(0, len(sound) - 1, 1.0 / factor)
    return np.interp(spots, np.arange(len(sound)), sound)


def trim(sound: np.ndarray, rate: int) -> np.ndarray:
    loud = np.where(np.abs(sound) > 0.012)[0]
    return sound[max(loud[0] - rate // 100, 0): loud[-1] + rate // 20]


def low_cut(sound: np.ndarray, hertz: float) -> np.ndarray:
    spectrum = np.fft.rfft(sound)
    f = np.fft.rfftfreq(len(sound), 1 / RATE)
    return np.fft.irfft(spectrum * (f**4 / (f**4 + hertz**4)), len(sound))


def hall(sound: np.ndarray, amount: float, seconds: float, seed: int) -> np.ndarray:
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    noise = np.random.default_rng(seed).normal(size=n) * np.exp(-t * 6.9 / seconds)
    noise = np.convolve(noise, np.ones(9) / 9, "same")  # softer, darker echo
    noise[: int(0.018 * RATE)] = 0
    size = len(sound) + n
    echo = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(noise, size), size)
    echo *= np.abs(sound).max() / np.abs(echo).max()
    dry = np.pad(sound, (0, n))
    return dry + echo * amount


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    kokoro = Kokoro(str(MODEL / "kokoro-v1.0.onnx"), str(MODEL / "voices-v1.0.bin"))
    for who, voice in VOICES.items():
        for i, (key, text) in enumerate(voice.lines.items()):
            sound, rate = kokoro.create(text, voice=voice.name, speed=voice.speed / voice.pitch, lang=voice.language)
            sound = trim(np.asarray(sound, dtype=float), rate)
            sound = resample(sound, RATE / rate / voice.pitch)
            sound = low_cut(sound / np.abs(sound).max(), 90)
            sound = np.tanh(sound * voice.drive) / np.tanh(voice.drive)
            spoken = len(sound) / RATE
            sound = hall(sound, voice.hall, voice.hall_seconds, 7 + i)
            fade = np.minimum(1.0, np.arange(len(sound))[::-1] / (0.15 * RATE))
            sound = sound * fade
            sound *= 0.89 / np.abs(sound).max()
            soundfile.write(OUT / f"{who}_{key}.wav", sound, RATE, subtype="PCM_16")
            level = 20 * np.log10(np.sqrt(np.mean(sound[: int(spoken * RATE)] ** 2)))
            print(f"{who}_{key}: speaks {spoken:.2f}s, file {len(sound) / RATE:.2f}s, level {level:.1f} dB")


if __name__ == "__main__":
    main()
