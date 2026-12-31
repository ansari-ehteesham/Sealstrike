"""Composes and plays every Sealstrike music track in code. No samples, no downloads: our own.

    python tools/make_music.py                 # writes assets/audio/music/*.ogg (needs ffmpeg)
    python tools/make_music.py lanternfall     # only one track

Instruments: plucked string (Karplus-Strong), breathy flute, deep drums, rim clicks, a shaker,
a bass and a soft pad. Notes are scale steps, so a track can be retuned by changing its scale.
Every track is a seamless loop: tails that ring past the end are folded back onto the start.
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "music"

# Semitones above the root. Both are old pentatonic scales, free for anyone to use.
IN_SCALE = [0, 1, 5, 7, 8]      # dark, tense
YO_SCALE = [0, 2, 5, 7, 9]      # open, calm
MINOR_PENTA = [0, 3, 5, 7, 10]  # driving


def hz(root: float, scale: list[int], step: int) -> float:
    octave, index = divmod(step, len(scale))
    return root * 2.0 ** (octave + scale[index] / 12.0)


def band(x: np.ndarray, low: float | None, high: float | None) -> np.ndarray:
    if low and high:
        sos = butter(2, [low, high], "bandpass", fs=RATE, output="sos")
    elif high:
        sos = butter(2, high, "lowpass", fs=RATE, output="sos")
    else:
        sos = butter(2, low, "highpass", fs=RATE, output="sos")
    return sosfilt(sos, x)


# ------------------------------------------------------------- instruments (mono, about -1..1)

def pluck(freq: float, seconds: float, rng, bright: float = 0.5) -> np.ndarray:
    """A plucked string: a burst of noise going round a delay line that slowly dulls it."""
    n = int(seconds * RATE)
    period = RATE / freq
    delay = int(period - 0.5)
    burst = np.zeros(n)
    burst[:delay] = rng.uniform(-1, 1, delay)
    burst = band(burst, None, 1800 + 7000 * bright)
    loss = 0.5 * 0.9965
    feedback = np.zeros(delay + 2)
    feedback[0] = 1.0
    feedback[delay] = -loss
    feedback[delay + 1] = -loss
    tone = lfilter([1.0], feedback, burst)
    # The skin of the instrument's body answers the pluck.
    knock = np.sin(2 * np.pi * 190 * np.arange(n) / RATE) * np.exp(-np.arange(n) / (0.02 * RATE))
    tone = tone / (np.max(np.abs(tone)) + 1e-9) + 0.25 * knock
    fade = np.minimum(1.0, (n - np.arange(n)) / (0.03 * RATE))
    return tone * fade


def flute(freq: float, seconds: float, rng) -> np.ndarray:
    n = int((seconds + 0.25) * RATE)
    t = np.arange(n) / RATE
    vibrato = 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    scoop = -0.04 * np.exp(-t / 0.05)
    phase = 2 * np.pi * np.cumsum(freq * (1 + vibrato + scoop)) / RATE
    tone = np.sin(phase) + 0.32 * np.sin(2 * phase) + 0.12 * np.sin(3 * phase)
    breath = band(rng.normal(0, 1, n), freq * 0.9, min(freq * 3.2, 15000))
    shape = np.clip(t / 0.07, 0, 1) * np.clip((seconds + 0.25 - t) / 0.25, 0, 1)
    return (0.75 * tone + 0.35 * breath * (0.5 + np.exp(-t / 0.08))) * shape * 0.7


def big_drum(rng, power: float = 1.0) -> np.ndarray:
    n = int(1.1 * RATE)
    t = np.arange(n) / RATE
    pitch = 52 + 85 * np.exp(-t * 26)
    skin = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * 5.5)
    slap = band(rng.normal(0, 1, n), 180, 1500) * np.exp(-t * 48)
    return np.tanh(1.5 * (skin + 0.5 * slap)) * power


def mid_drum(rng, power: float = 1.0) -> np.ndarray:
    n = int(0.5 * RATE)
    t = np.arange(n) / RATE
    pitch = 118 + 90 * np.exp(-t * 34)
    skin = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * 11)
    slap = band(rng.normal(0, 1, n), 400, 3000) * np.exp(-t * 70)
    return (skin + 0.55 * slap) * power


def rim(rng, power: float = 1.0) -> np.ndarray:
    n = int(0.09 * RATE)
    t = np.arange(n) / RATE
    wood = np.sin(2 * np.pi * 1150 * t) + 0.6 * np.sin(2 * np.pi * 1930 * t)
    return wood * np.exp(-t * 85) * power * 0.6


def shaker(rng, power: float = 1.0) -> np.ndarray:
    n = int(0.07 * RATE)
    t = np.arange(n) / RATE
    return band(rng.normal(0, 1, n), 5500, 12000) * np.sin(np.pi * t / t[-1]) ** 2 * power


def bass(freq: float, seconds: float) -> np.ndarray:
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    tone = np.sin(2 * np.pi * freq * t) + 0.45 * np.sin(4 * np.pi * freq * t) + 0.2 * np.sin(6 * np.pi * freq * t)
    shape = np.clip(t / 0.008, 0, 1) * np.exp(-t * 2.2) * np.clip((seconds - t) / 0.03, 0, 1)
    return np.tanh(1.3 * tone) * shape


def pad(freqs: list[float], seconds: float) -> np.ndarray:
    n = int((seconds + 0.8) * RATE)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for freq in freqs:
        for detune in (0.996, 1.0, 1.0045):
            phase = 2 * np.pi * freq * detune * t
            out += np.sin(phase) + 0.35 * np.sin(2 * phase + 0.7) + 0.12 * np.sin(3 * phase)
    shape = np.clip(t / 0.8, 0, 1) * np.clip((seconds + 0.8 - t) / 0.8, 0, 1)
    return out * shape / (4.0 * len(freqs))


# ------------------------------------------------------------- the mixing desk

class Track:
    """A stereo loop of a whole number of beats."""

    def __init__(self, bpm: float, bars: int, seed: int):
        self.beat = 60.0 / bpm
        self.bars = bars
        self.length = int(round(bars * 4 * self.beat * RATE))
        self.dry = np.zeros((self.length, 2))
        self.wet = np.zeros((self.length, 2))
        self.rng = np.random.default_rng(seed)

    def add(self, sound: np.ndarray, beat: float, volume: float, side: float = 0.0, echo: float = 0.2) -> None:
        """beat counts from the start of the track; side -1 left .. 1 right."""
        start = int(beat * self.beat * RATE) % self.length
        gain = volume * np.array([np.cos((side + 1) * np.pi / 4), np.sin((side + 1) * np.pi / 4)])
        where = (start + np.arange(len(sound))) % self.length  # tails wrap round: a perfect loop
        block = sound[:, None] * gain
        np.add.at(self.dry, where, block)
        np.add.at(self.wet, where, block * echo)

    def room(self) -> np.ndarray:
        """A soft hall, applied in a circle so the loop point stays seamless."""
        n = int(1.9 * RATE)
        t = np.arange(n) / RATE
        out = np.zeros_like(self.wet)
        for channel in range(2):
            tail = band(np.random.default_rng(50 + channel).normal(0, 1, n), 200, 5200) * np.exp(-t * 3.4)
            tail /= np.sqrt(np.sum(tail ** 2))
            spectrum = np.fft.rfft(self.wet[:, channel]) * np.fft.rfft(tail, self.length)
            out[:, channel] = np.fft.irfft(spectrum, self.length)
        return out

    def master(self, loudness: float) -> np.ndarray:
        mix = self.dry + 1.1 * self.room()
        spectrum = np.fft.rfft(mix, axis=0)
        spectrum[np.fft.rfftfreq(self.length, 1 / RATE) < 32] = 0
        mix = np.fft.irfft(spectrum, self.length, axis=0)
        mix *= loudness / np.sqrt(np.mean(mix ** 2))
        return np.tanh(mix * 1.15) / 1.15


# ------------------------------------------------------------- the tunes
# Melodies are lists of (beat inside the phrase, scale step, length in beats).

def title() -> np.ndarray:
    """Slow and wide: a flute over the mountains, sparse strings, far drums."""
    track = Track(76, 16, 1)
    root, scale, rng = 146.83, IN_SCALE, track.rng
    phrase_a = [(0, 5, 2.5), (2.5, 7, 1), (3.5, 6, .5), (4, 5, 3), (8, 8, 2), (10, 7, 1), (11, 5, 1), (12, 3, 3.5)]
    phrase_b = [(0, 8, 2), (2, 10, 1.5), (3.5, 8, .5), (4, 7, 3), (8, 6, 1), (9, 7, 1), (10, 5, 2), (12, 5, 3.5)]
    for start, phrase in ((16, phrase_a), (32, phrase_b), (48, phrase_a)):
        for beat, step, length in phrase:
            track.add(flute(hz(root, scale, step), length * track.beat, rng), start + beat, .17, .15, .6)
    roots = [0, 0, 3, 2, 0, 4, 3, 0]
    for i, step in enumerate(roots):
        low = root / 2
        track.add(pad([hz(low, scale, step), hz(low, scale, step + 3), hz(root, scale, step)], 8 * track.beat), i * 8, .2, 0, .4)
        for k, offset in enumerate([0, 3, 5, 7, 5, 3]):
            if rng.random() < 0.85:
                track.add(pluck(hz(root, scale, step + offset), 2.4, rng, .35), i * 8 + k + (2 if k > 2 else 0) * .5,
                          .19, -.35 + .12 * k, .5)
        track.add(big_drum(rng, .8), i * 8, .36, 0, .5)
        track.add(big_drum(rng, .5), i * 8 + 6.5, .26, 0, .5)
    return track.master(.13)


def battle(bpm: float, root: float, scale: list[int], seed: int, riffs, lead, bars: int = 24, heat: float = 1.0) -> np.ndarray:
    """Shared fight arrangement: four-bar blocks that build up, drop and return."""
    track = Track(bpm, bars, seed)
    rng = track.rng
    for bar in range(bars):
        at = bar * 4
        block = bar // 4
        drop = block == 3
        fill = bar % 4 == 3
        # Drums: a galloping low pattern, answered by the middle drum.
        kicks = [0, 1.5, 2.5] if not drop else [0]
        for beat in kicks:
            track.add(big_drum(rng, 1.0 if beat == 0 else .7), at + beat, .44 * heat, 0, .18)
        if not drop:
            for beat in (1, 3):
                track.add(mid_drum(rng), at + beat, .27 * heat, .12, .25)
            for k in range(8):
                track.add(shaker(rng, .5 + .5 * (k % 2)), at + k * .5, .09, .4, .1)
        for beat in ((.75, 2.25, 3.5) if bar % 2 else (.75, 1.75, 3.25)):
            track.add(rim(rng, .8), at + beat, .11, -.4, .3)
        if fill:
            for k in range(6):
                track.add(mid_drum(rng, .5 + .09 * k), at + 2.5 + k * .25, .3 * heat, -.3 + .12 * k, .25)
        # Strings: the riff, doubled an octave lower.
        riff = riffs[(bar // 2) % len(riffs)][bar % 2]
        for k, step in enumerate(riff):
            if step is None or (drop and k % 2):
                continue
            strong = 1.0 if k % 4 == 0 else .72
            track.add(pluck(hz(root, scale, step), .9, rng, .75), at + k * .5, .2 * strong, -.3, .22)
            if k % 2 == 0:
                track.add(pluck(hz(root / 2, scale, step), .9, rng, .5), at + k * .5, .15 * strong, .3, .15)
        low_step = riff[0] if riff[0] is not None else 0
        for beat, length in ((0, 1.4), (1.5, .9), (2.5, 1.3)):
            if not drop or beat == 0:
                track.add(bass(hz(root / 4, scale, low_step % len(scale)), length * track.beat), at + beat, .3, 0, .05)
        track.add(pad([hz(root / 2, scale, low_step), hz(root / 2, scale, low_step + 2)], 4 * track.beat), at, .1, 0, .35)
    for block in (1, 2, 4, 5):
        if block * 4 >= bars:
            continue
        for beat, step, length in lead[(block - 1) % len(lead)]:
            track.add(flute(hz(root * 2, scale, step), length * track.beat, rng), block * 16 + beat, .135, .2, .45)
    return track.master(.17)


def lanternfall() -> np.ndarray:
    riffs = [([0, None, 2, 3, None, 3, 2, 0], [0, None, 2, 3, 5, None, 3, 2]),
             ([3, None, 5, 6, None, 5, 3, 2], [3, 3, 2, None, 0, None, 2, None])]
    lead = [[(0, 3, 1.5), (1.5, 5, .5), (2, 4, 2), (4, 3, 1), (5, 2, 1), (6, 0, 2), (8, 3, 1.5), (9.5, 5, .5), (10, 7, 2.5), (13, 5, 2.5)],
            [(0, 7, 1), (1, 8, 1), (2, 7, 2), (4, 5, 1.5), (5.5, 4, .5), (6, 3, 2), (8, 5, 1), (9, 4, 1), (10, 3, 1), (11, 2, 1), (12, 0, 3.5)]]
    return battle(126, 164.81, IN_SCALE, 2, riffs, lead)


def emberreach() -> np.ndarray:
    riffs = [([0, 0, None, 3, 0, None, 4, 3], [0, 0, None, 3, 5, 4, 3, 2]),
             ([2, 2, None, 4, 2, None, 5, 4], [3, 3, 4, None, 2, 1, 0, None])]
    lead = [[(0, 5, 1), (1, 5, .5), (1.5, 7, 1.5), (3, 5, 1), (4, 4, 2), (6, 3, 2), (8, 5, 1), (9, 7, 1), (10, 8, 2), (12, 7, 3.5)],
            [(0, 8, 1.5), (1.5, 7, .5), (2, 5, 2), (4, 7, 1), (5, 5, 1), (6, 4, 2), (8, 3, 1), (9, 4, 1), (10, 5, 1), (11, 4, 1), (12, 3, 1.5), (13.5, 2, 2)]]
    return battle(140, 146.83, MINOR_PENTA, 3, riffs, lead, bars=24, heat=1.12)


def jadefall() -> np.ndarray:
    """Bright and nimble: the morning stage."""
    riffs = [([0, 2, None, 3, 5, None, 3, 2], [0, 2, None, 3, 5, 6, 5, 3]),
             ([3, 5, None, 6, 5, None, 3, 2], [1, 3, None, 5, 3, None, 2, 1])]
    lead = [[(0, 5, 1), (1, 6, .5), (1.5, 7, 1.5), (3, 8, 1), (4, 7, 2), (6, 5, 2), (8, 6, 1), (9, 5, 1), (10, 3, 1), (11, 5, 1), (12, 5, 3.5)],
            [(0, 8, 1.5), (1.5, 9, .5), (2, 10, 2), (4, 8, 1), (5, 7, 1), (6, 6, 2), (8, 5, 1), (9, 6, 1), (10, 7, 1.5), (11.5, 6, .5), (12, 5, 3.5)]]
    return battle(132, 174.61, YO_SCALE, 5, riffs, lead)


def inkwash() -> np.ndarray:
    """Heavy and patient: the last trial."""
    riffs = [([0, None, 0, 1, None, 0, 3, None], [0, None, 0, 1, 3, None, 4, 3]),
             ([4, None, 3, 1, None, 3, 1, 0], [2, None, 1, None, 1, 0, None, 0])]
    lead = [[(0, 5, 3), (3, 6, 1), (4, 5, 2), (6, 3, 2), (8, 4, 2), (10, 3, 1), (11, 1, 1), (12, 0, 3.5)],
            [(0, 8, 2), (2, 6, 1), (3, 5, 1), (4, 6, 3), (7, 5, 1), (8, 3, 2), (10, 4, 2), (12, 5, 3.5)]]
    return battle(116, 138.59, IN_SCALE, 6, riffs, lead, heat=1.2)


def victory() -> np.ndarray:
    """Calm and bright, for the results screen."""
    track = Track(96, 8, 4)
    root, scale, rng = 196.0, YO_SCALE, track.rng
    tune = [(0, 5, 1), (1, 6, 1), (2, 7, 2), (4, 8, 1.5), (5.5, 7, .5), (6, 5, 2), (8, 6, 1), (9, 7, 1), (10, 8, 1), (11, 9, 1), (12, 10, 3.5)]
    for start in (0, 16):
        for beat, step, length in tune:
            track.add(pluck(hz(root, scale, step), 1.8, rng, .6), start + beat, .22, -.2, .4)
            if start:
                track.add(flute(hz(root, scale, step), length * track.beat, rng), start + beat, .12, .25, .5)
    for bar in range(8):
        step = [0, 3, 1, 0][bar % 4]
        track.add(pad([hz(root / 2, scale, step), hz(root / 2, scale, step + 2), hz(root, scale, step)], 4 * track.beat), bar * 4, .2, 0, .4)
        track.add(big_drum(rng, .8), bar * 4, .3, 0, .35)
        for beat in (1, 2, 3):
            track.add(rim(rng), bar * 4 + beat, .09, .3, .3)
        for k, offset in enumerate([0, 2, 3, 5, 3, 2]):
            track.add(pluck(hz(root / 2, scale, step + offset), 1.4, rng, .4), bar * 4 + k * .5 + .5, .13, .3, .35)
    return track.master(.13)


TRACKS = {"title": title, "lanternfall": lanternfall, "emberreach": emberreach, "jadefall": jadefall, "inkwash": inkwash,
          "victory": victory}


def make(name: str) -> str:
    sound = TRACKS[name]()
    data = (np.clip(sound, -1, 1) * 32767).astype("<i2").tobytes()
    with tempfile.TemporaryDirectory() as folder:
        wav = Path(folder) / "track.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(data)
        target = OUT / f"{name}.ogg"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5",
                        str(target)], check=True)
    jump = float(np.max(np.abs(sound[0] - sound[-1])))
    level = 20 * np.log10(np.sqrt(np.mean(sound ** 2)))
    return (f"{name}: {len(sound) / RATE:.1f} s, {target.stat().st_size // 1024} KB, level {level:.1f} dB, "
            f"peak {np.max(np.abs(sound)):.2f}, jump at the loop point {jump:.3f}")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    wanted = sys.argv[1:] or list(TRACKS)
    with ProcessPoolExecutor(min(len(wanted), 4)) as pool:
        for line in pool.map(make, wanted):
            print(line)
