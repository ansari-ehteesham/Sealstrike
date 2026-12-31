"""Makes every Sealstrike sound effect from scratch (sine waves and filtered noise).

Nothing is recorded or downloaded, so every sound is our own. The random numbers are seeded,
so running this again gives exactly the same files.

    python tools/make_sounds.py            # writes assets/audio/sfx/*.wav and ambience/*.wav

Each sound is a small recipe: a pitched "body" (a sine whose pitch falls, which reads as a
thump), some shaped noise (snap, whoosh, crunch, crackle) and an envelope (how loud it is
over time). Mixing and a soft limiter keep it punchy without clipping.
"""

from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

RATE = 44100
AMBIENCE_RATE = 22050
ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
AMBIENCE_DIR = ROOT / "assets" / "audio" / "ambience"


# ---------------------------------------------------------------- building blocks

def timeline(seconds: float, rate: int = RATE) -> np.ndarray:
    return np.arange(int(seconds * rate)) / rate


def noise(seconds: float, rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    return rng.uniform(-1.0, 1.0, int(seconds * rate))


def decay(t: np.ndarray, speed: float) -> np.ndarray:
    """Starts at 1 and fades out; higher speed = shorter sound."""
    return np.exp(-speed * t)


def attack_decay(t: np.ndarray, rise: float, speed: float) -> np.ndarray:
    """Fades in over `rise` seconds, then out: for swells and whooshes."""
    up = np.clip(t / max(rise, 1e-4), 0.0, 1.0)
    return up * np.exp(-speed * np.maximum(t - rise, 0.0))


def sweep(t: np.ndarray, start_hz: float, end_hz: float, speed: float, rate: int = RATE) -> np.ndarray:
    """A sine whose pitch slides from start_hz to end_hz: a falling slide sounds like a thump."""
    hz = end_hz + (start_hz - end_hz) * np.exp(-speed * t)
    return np.sin(2.0 * np.pi * np.cumsum(hz) / rate)


def lowpass(x: np.ndarray, cutoff_hz, rate: int = RATE) -> np.ndarray:
    """One-pole low-pass. cutoff_hz may be a number or an array (a moving filter)."""
    cut = np.broadcast_to(np.asarray(cutoff_hz, dtype=float), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * cut / rate)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def lowpass2(x: np.ndarray, cutoff_hz, rate: int = RATE) -> np.ndarray:
    """Steeper low-pass (two in a row): removes hiss that a single one lets through."""
    return lowpass(lowpass(x, cutoff_hz, rate), cutoff_hz, rate)


def highpass(x: np.ndarray, cutoff_hz: float, rate: int = RATE) -> np.ndarray:
    return x - lowpass(x, cutoff_hz, rate)


def bandpass(x: np.ndarray, low_hz: float, high_hz: float, rate: int = RATE) -> np.ndarray:
    return lowpass2(highpass(x, low_hz, rate), high_hz, rate)


def ring(t: np.ndarray, partials: list[tuple[float, float, float]]) -> np.ndarray:
    """Bell or gong: sum of (frequency, loudness, decay speed) partials."""
    out = np.zeros_like(t)
    for hz, loud, speed in partials:
        out += loud * np.sin(2.0 * np.pi * hz * t) * np.exp(-speed * t)
    return out


def pad(x: np.ndarray, seconds: float, rate: int = RATE) -> np.ndarray:
    return np.concatenate([np.zeros(int(seconds * rate)), x])


def mix(*parts: np.ndarray) -> np.ndarray:
    length = max(len(p) for p in parts)
    out = np.zeros(length)
    for p in parts:
        out[: len(p)] += p
    return out


def finish(x: np.ndarray, peak: float = 0.89, drive: float = 1.6) -> np.ndarray:
    """Soft limiter (tanh) for punch, a 3 ms fade at the end to avoid clicks, then level."""
    x = np.tanh(drive * x / max(np.max(np.abs(x)), 1e-9))
    fade = min(len(x), int(0.003 * RATE))
    x[-fade:] *= np.linspace(1.0, 0.0, fade)
    return x * (peak / max(np.max(np.abs(x)), 1e-9))


def save(path: Path, x: np.ndarray, rate: int = RATE) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (np.clip(x, -1.0, 1.0) * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(data)
    print(f"{path.relative_to(ROOT)}  {len(x) / rate:.2f} s  {path.stat().st_size // 1024} KB")


def seamless(x: np.ndarray, overlap: int) -> np.ndarray:
    """Makes a loop without a jump: the tail is faded into the start."""
    head, body, tail = x[:overlap], x[overlap:-overlap], x[-overlap:]
    ramp = np.linspace(0.0, 1.0, overlap)
    return np.concatenate([tail * (1.0 - ramp) + head * ramp, body])


# ---------------------------------------------------------------- fight sounds

def punch(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.2)
    body = sweep(t, 220, 70, 30) * decay(t, 22)
    snap = bandpass(noise(0.2, rng), 900, 4000) * decay(t, 90)
    return finish(mix(body, 0.45 * snap))


def hook(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.34)
    body = sweep(t, 170, 48, 18) * decay(t, 12)
    crunch = bandpass(noise(0.34, rng), 250, 1800) * decay(t, 35)
    snap = bandpass(noise(0.34, rng), 1500, 5000) * decay(t, 120)
    return finish(mix(body, 0.6 * crunch, 0.3 * snap), drive=2.2)


def kick(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.3)
    body = sweep(t, 190, 55, 22) * decay(t, 14)
    slap = bandpass(noise(0.3, rng), 400, 2500) * decay(t, 45)
    return finish(mix(body, 0.6 * slap), drive=2.0)


def block(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.22)
    knock = ring(t, [(820, 1.0, 38), (1370, 0.6, 50), (2210, 0.35, 70)])
    tick = bandpass(noise(0.22, rng), 1200, 4000) * decay(t, 110)
    thud = sweep(t, 140, 80, 30) * decay(t, 30)
    return finish(mix(0.7 * knock, 0.6 * tick, 0.35 * thud), peak=0.7)


def whoosh(rng: np.random.Generator, seconds: float = 0.22, low: float = 400, high: float = 3200) -> np.ndarray:
    t = timeline(seconds)
    shape = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 2
    cutoff = low + (high - low) * shape
    air = lowpass2(noise(seconds, rng), cutoff)
    return finish(air * shape, peak=0.45, drive=1.0)


def land(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.18)
    thud = sweep(t, 120, 50, 25) * decay(t, 28)
    grit = bandpass(noise(0.18, rng), 300, 2000) * decay(t, 40)
    return finish(mix(thud, 0.35 * grit), peak=0.55)


def body_fall(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.6)
    thud = sweep(t, 110, 38, 12) * decay(t, 9)
    gravel = bandpass(noise(0.6, rng), 150, 1200) * attack_decay(t, 0.01, 9)
    return finish(mix(thud, 0.5 * gravel), drive=2.0)


def knock_out(rng: np.random.Generator) -> np.ndarray:
    """The K.O. sting: a huge impact, a low boom and a long dark ring."""
    t = timeline(2.0)
    boom = sweep(t, 120, 32, 6) * decay(t, 2.6)
    crack = bandpass(noise(2.0, rng), 300, 3000) * decay(t, 25)
    ring_out = ring(t, [(73, 0.5, 1.6), (110, 0.35, 2.0), (164, 0.25, 2.6), (247, 0.15, 3.5)])
    return finish(mix(boom, 0.7 * crack, 0.6 * ring_out), drive=2.4)


def gong(rng: np.random.Generator) -> np.ndarray:
    """Round start: an inharmonic gong (partials that are not whole-number multiples)."""
    t = timeline(2.6)
    base = 98.0
    tone = ring(t, [(base * r, loud, speed) for r, loud, speed in [
        (1.0, 1.0, 1.4), (1.52, 0.7, 1.8), (2.04, 0.55, 2.2), (2.61, 0.4, 2.9),
        (3.27, 0.3, 3.6), (4.13, 0.2, 4.4)]])
    # A slow wobble in loudness makes it shimmer like real metal.
    tone *= 1.0 + 0.12 * np.sin(2.0 * np.pi * 3.2 * t)
    strike = lowpass2(noise(2.6, rng), 2000) * decay(t, 25)
    return finish(mix(tone, 0.4 * strike), peak=0.75, drive=1.4)


def taiko(rng: np.random.Generator) -> np.ndarray:
    """FIGHT!: two quick deep drum hits."""
    def hit(seconds: float) -> np.ndarray:
        t = timeline(seconds)
        skin = sweep(t, 150, 62, 14) * decay(t, 7)
        slap = bandpass(noise(seconds, rng), 200, 1600) * decay(t, 40)
        return mix(skin, 0.4 * slap)
    return finish(mix(0.75 * hit(0.9), pad(hit(0.9), 0.14)), drive=1.8)


def art_fire(rng: np.random.Generator) -> np.ndarray:
    """A burst of flame: a deep push, then a roar that flickers."""
    t = timeline(0.9)
    push = sweep(t, 130, 45, 12) * decay(t, 9)
    flicker = 0.6 + 0.4 * lowpass2(noise(0.9, rng), 30) * 18
    roar = bandpass(noise(0.9, rng), 120, 1500) * attack_decay(t, 0.05, 4.5) * np.clip(flicker, 0.2, 1.4)
    return finish(mix(0.8 * push, 1.3 * roar), peak=0.8, drive=1.8)


def art_water(rng: np.random.Generator) -> np.ndarray:
    """A wave: a rising rush with bubbles in it."""
    t = timeline(0.9)
    shape = np.sin(np.pi * np.clip(t / 0.75, 0, 1)) ** 1.5
    rush = lowpass2(noise(0.9, rng), 300 + 2400 * shape) * shape
    drops = np.zeros_like(t)
    for start in rng.uniform(0.02, 0.6, 14):
        i = int(start * RATE)
        d = t[: len(t) - i]
        drops[i:] += np.sin(2 * np.pi * (380 + 1500 * d) * d * rng.uniform(0.8, 1.5)) * decay(d, 38) * 0.3
    return finish(mix(1.4 * rush, 0.5 * drops), peak=0.75, drive=1.4)


def art_lightning(rng: np.random.Generator) -> np.ndarray:
    """A crack, a second crack, then thunder rolling away."""
    t = timeline(1.5)
    crack = highpass(noise(1.5, rng), 900) * (decay(t, 45) + 0.7 * decay(np.abs(t - 0.09), 60))
    buzz = np.sign(np.sin(2 * np.pi * 97 * t)) * bandpass(noise(1.5, rng), 500, 4000) * decay(t, 14)
    thunder = lowpass2(noise(1.5, rng), 170) * attack_decay(t, 0.12, 3.0) * 7
    return finish(mix(crack, buzz, thunder), peak=0.8, drive=2.0)


def art_wind(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.7)
    shape = np.clip(t / 0.06, 0, 1) * decay(t, 5)
    air = lowpass2(noise(0.7, rng), 500 + 3200 * shape) * shape
    whistle = np.sin(2 * np.pi * np.cumsum(500 + 700 * shape) / RATE) * shape * 0.12
    return finish(mix(air, whistle), peak=0.75, drive=1.3)


def spirit_ready(rng: np.random.Generator) -> np.ndarray:
    """The ultimate is ready: three rising bells."""
    out = np.zeros(int(1.1 * RATE))
    for i, hz in enumerate((587.3, 880.0, 1174.7)):
        t = timeline(1.1 - i * 0.09)
        out = mix(out, pad(ring(t, [(hz, 0.7, 5), (hz * 2.01, 0.25, 8), (hz * 3.02, 0.1, 12)]), i * 0.09))
    return finish(out, peak=0.45, drive=1.0)


def cut_in(rng: np.random.Generator) -> np.ndarray:
    """The ultimate's opening: a rising swoosh into one huge low hit."""
    t = timeline(1.4)
    rise = lowpass2(noise(1.4, rng), 300 + 5000 * np.clip(t / 0.22, 0, 1)) * np.clip(t / 0.22, 0, 1) ** 2 * (t < 0.24)
    d = np.maximum(t - 0.22, 0)
    hit = (sweep(d, 150, 36, 9) * decay(d, 3.6) + 0.5 * bandpass(noise(1.4, rng), 200, 2500) * decay(d, 22)) * (t >= 0.22)
    return finish(mix(0.8 * rise, 1.5 * hit), peak=0.85, drive=2.0)


def ui_select(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.28)
    knock = sweep(t, 420, 180, 40) * decay(t, 20)
    bell = ring(t, [(1320, 0.5, 16), (1980, 0.3, 22)])
    return finish(mix(knock, bell), peak=0.5, drive=1.2)


def ui_back(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.18)
    return finish(sweep(t, 520, 210, 22) * decay(t, 26), peak=0.4, drive=1.0)


def refused(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.16)
    return finish(ring(t, [(155, 1.0, 22), (164, 0.8, 22)]), peak=0.4, drive=1.6)


def ui_tick(rng: np.random.Generator) -> np.ndarray:
    t = timeline(0.06)
    return finish(ring(t, [(1900, 1.0, 90), (3100, 0.4, 120)]), peak=0.4, drive=1.0)


# ---------------------------------------------------------------- stage ambience (loops)

def mountain_wind(rng: np.random.Generator) -> np.ndarray:
    """Lanternfall: soft high-altitude wind with slow gusts."""
    seconds, overlap = 12.0, 2.0
    t = timeline(seconds + overlap, AMBIENCE_RATE)
    gust = 0.5 + 0.5 * np.sin(2.0 * np.pi * 0.09 * t) * np.sin(2.0 * np.pi * 0.23 * t + 1.0)
    cutoff = 250 + 650 * gust
    air = lowpass2(noise(seconds + overlap, rng, AMBIENCE_RATE), cutoff, AMBIENCE_RATE)
    air = lowpass2(air, 900, AMBIENCE_RATE) * (0.45 + 0.55 * gust)
    loop = seamless(air, int(overlap * AMBIENCE_RATE))
    return loop * (0.35 / np.max(np.abs(loop)))


def waterfall(rng: np.random.Generator) -> np.ndarray:
    """Falling water all round, a little nearer and further, with a soft splash on top."""
    seconds, overlap = 14.0, 2.0
    n = noise(seconds + overlap, rng, AMBIENCE_RATE)
    t = timeline(seconds + overlap, AMBIENCE_RATE)
    body = bandpass(n, 180, 1500, AMBIENCE_RATE) * (0.8 + 0.2 * np.sin(2 * np.pi * t / 7.0))
    spray = bandpass(noise(seconds + overlap, rng, AMBIENCE_RATE), 2500, 6500, AMBIENCE_RATE) * (0.3 + 0.1 * np.sin(2 * np.pi * t / 3.5 + 1))
    loop = seamless(body + spray, int(overlap * AMBIENCE_RATE))
    return loop * (0.3 / np.max(np.abs(loop)))


def lava_rumble(rng: np.random.Generator) -> np.ndarray:
    """Emberreach: a deep rumble with the odd crackle and pop of burning rock."""
    seconds, overlap = 12.0, 2.0
    n = int((seconds + overlap) * AMBIENCE_RATE)
    t = np.arange(n) / AMBIENCE_RATE
    rumble = lowpass(lowpass(noise(seconds + overlap, rng, AMBIENCE_RATE), 90, AMBIENCE_RATE), 120, AMBIENCE_RATE)
    rumble *= 0.7 + 0.3 * np.sin(2.0 * np.pi * 0.13 * t)
    rumble /= np.max(np.abs(rumble))
    crackle = np.zeros(n)
    for start in rng.integers(0, n - 2000, 70):
        length = int(rng.integers(150, 900))
        burst = rng.uniform(-1, 1, length) * np.exp(-np.arange(length) / (length / 5))
        crackle[start:start + length] += burst * rng.uniform(0.2, 1.0)
    crackle = lowpass2(highpass(crackle, 1000, AMBIENCE_RATE), 5000, AMBIENCE_RATE)
    loop = seamless(0.8 * rumble + 0.25 * crackle, int(overlap * AMBIENCE_RATE))
    return loop * (0.4 / np.max(np.abs(loop)))


def main() -> None:
    sounds = {
        "punch_hit": punch, "hook_hit": hook, "kick_hit": kick, "block": block,
        "swing_light": lambda r: whoosh(r, 0.18, 500, 3600),
        "swing_heavy": lambda r: whoosh(r, 0.28, 300, 2600),
        "dash": lambda r: whoosh(r, 0.24, 250, 1800),
        "land": land, "body_fall": body_fall, "knock_out": knock_out,
        "round_gong": gong, "fight_drum": taiko, "ui_tick": ui_tick,
        "art_fire": art_fire, "art_water": art_water, "art_lightning": art_lightning, "art_wind": art_wind,
        "spirit_ready": spirit_ready, "cut_in": cut_in, "ui_select": ui_select, "ui_back": ui_back,
        "refused": refused,
    }
    for i, (name, recipe) in enumerate(sounds.items()):
        save(SFX_DIR / f"{name}.wav", recipe(np.random.default_rng(1000 + i)))
    save(AMBIENCE_DIR / "mountain_wind.wav", mountain_wind(np.random.default_rng(7)), AMBIENCE_RATE)
    save(AMBIENCE_DIR / "waterfall.wav", waterfall(np.random.default_rng(9)), AMBIENCE_RATE)
    save(AMBIENCE_DIR / "lava_rumble.wav", lava_rumble(np.random.default_rng(8)), AMBIENCE_RATE)


if __name__ == "__main__":
    main()
