#!/usr/bin/env python3
"""
Pre-bakes crisp, zero-runtime-overhead WAV sound effects and looping Temple Adventure
music into assets/audio/ so the Android APK has rich sound with 0ms startup lag.
"""
import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "audio"
SR = 22050


def save_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray(len(samples) * 2)
        for i, s in enumerate(samples):
            v = max(-1.0, min(1.0, s))
            struct.pack_into("<h", buf, i * 2, int(v * 32767.0))
        wf.writeframes(bytes(buf))


def bake_coin() -> None:
    dur = 0.24
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 14.0)
        f1 = 1318.5 if t < 0.065 else 1760.0  # E6 -> A6 sparkling gold chime
        s = (
            math.sin(2.0 * math.pi * f1 * t) * 0.55
            + math.sin(2.0 * math.pi * (f1 * 2.0) * t) * 0.25 * math.exp(-t * 20.0)
            + math.sin(2.0 * math.pi * (f1 * 3.0) * t) * 0.10 * math.exp(-t * 26.0)
        )
        out.append(s * env * 0.85)
    save_wav(OUT_DIR / "sfx_coin.wav", out)


def bake_jump() -> None:
    dur = 0.22
    n = int(SR * dur)
    rng = random.Random(101)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        freq = 180.0 + 460.0 * (u ** 0.75)
        phase += 2.0 * math.pi * freq / SR
        env = math.sin(math.pi * min(1.0, u)) * math.exp(-t * 4.5)
        whoosh = (rng.uniform(-1.0, 1.0)) * 0.14 * math.exp(-t * 12.0)
        s = math.sin(phase) * 0.55 + whoosh
        out.append(s * env * 0.90)
    save_wav(OUT_DIR / "sfx_jump.wav", out)


def bake_slide() -> None:
    dur = 0.34
    n = int(SR * dur)
    rng = random.Random(202)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        noise = rng.uniform(-1.0, 1.0)
        # Low-pass filtered sandy stone swoosh
        cutoff = 0.28 - 0.16 * u
        lp = lp + cutoff * (noise - lp)
        env = math.sin(math.pi * min(1.0, u)) * (1.0 - 0.35 * u)
        thump = math.sin(2.0 * math.pi * (140.0 - 70.0 * u) * t) * math.exp(-t * 15.0) * 0.30
        out.append((lp * 0.75 + thump) * env * 0.85)
    save_wav(OUT_DIR / "sfx_slide.wav", out)


def bake_swipe() -> None:
    dur = 0.12
    n = int(SR * dur)
    rng = random.Random(303)
    out = []
    lp = 0.0
    phase = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        noise = rng.uniform(-1.0, 1.0)
        lp = lp + 0.35 * (noise - lp)
        freq = 320.0 + 260.0 * math.sin(math.pi * u)
        phase += 2.0 * math.pi * freq / SR
        env = math.sin(math.pi * u)
        out.append((lp * 0.42 + math.sin(phase) * 0.24) * env * 0.75)
    save_wav(OUT_DIR / "sfx_swipe.wav", out)


def bake_crash() -> None:
    dur = 0.65
    n = int(SR * dur)
    rng = random.Random(404)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        noise = rng.uniform(-1.0, 1.0)
        lp = lp + 0.18 * (noise - lp)
        boom = math.sin(2.0 * math.pi * (92.0 * math.exp(-t * 3.8) + 34.0) * t) * math.exp(-t * 4.2)
        gong = (
            math.sin(2.0 * math.pi * 165.0 * t) * 0.32
            + math.sin(2.0 * math.pi * 248.0 * t) * 0.20
            + math.sin(2.0 * math.pi * 392.0 * t) * 0.12
        ) * math.exp(-t * 3.5)
        crunch = lp * math.exp(-t * 9.0) * 0.65
        out.append(math.tanh((boom * 0.85 + crunch + gong * 0.55) * 1.15) * 0.90)
    save_wav(OUT_DIR / "sfx_crash.wav", out)


def bake_click() -> None:
    dur = 0.08
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 48.0)
        s = math.sin(2.0 * math.pi * 680.0 * t) * 0.55 + math.sin(2.0 * math.pi * 1120.0 * t) * 0.28
        out.append(s * env * 0.75)
    save_wav(OUT_DIR / "sfx_click.wav", out)


def bake_bgm_temple() -> None:
    # Seamless 8-second (120 BPM = 16 beats) energetic Indian/Temple runner loop!
    dur = 8.0
    n = int(SR * dur)
    rng = random.Random(505)
    # D-minor / Bhairavi-inspired temple melody (Hz) across 32 eighth-note steps
    melody = [
        293.66, 0.0, 349.23, 392.00, 440.00, 0.0, 392.00, 349.23,
        329.63, 0.0, 293.66, 329.63, 349.23, 0.0, 293.66, 0.0,
        440.00, 0.0, 523.25, 587.33, 523.25, 440.00, 392.00, 349.23,
        440.00, 392.00, 349.23, 329.63, 293.66, 0.0, 293.66, 0.0,
    ]
    step_len = dur / len(melody)  # 0.25s per eighth note
    out = [0.0] * n
    lp = 0.0

    for i in range(n):
        t = i / SR
        # 1. Warm tanpura / temple drone (D2 + A2)
        drone = (
            math.sin(2.0 * math.pi * 73.42 * t) * 0.14
            + math.sin(2.0 * math.pi * 110.0 * t) * 0.08
            + math.sin(2.0 * math.pi * 146.83 * t) * 0.06
        )

        # 2. Energetic Dhol / Tabla tribal runner rhythm (every 0.25s step)
        step_idx = int(t / step_len) % len(melody)
        st = t - step_idx * step_len
        drum = 0.0
        if step_idx % 4 == 0:
            # Deep dhol bass hit
            df = 115.0 * math.exp(-st * 18.0) + 54.0
            drum += math.sin(2.0 * math.pi * df * st) * math.exp(-st * 13.0) * 0.42
        elif step_idx % 4 == 2:
            # Mid tabla slap
            df = 210.0 * math.exp(-st * 22.0) + 128.0
            drum += math.sin(2.0 * math.pi * df * st) * math.exp(-st * 18.0) * 0.28
        # Crisp shaker pulse on offbeats
        noise = rng.uniform(-1.0, 1.0)
        lp = lp + 0.45 * (noise - lp)
        shaker_amp = 0.09 if (step_idx % 2 == 1) else 0.04
        drum += (noise - lp) * math.exp(-st * 36.0) * shaker_amp

        # 3. Expressive temple flute / plucked sitar motif
        note = melody[step_idx]
        lead = 0.0
        if note > 0.0:
            vibrato = 1.0 + 0.008 * math.sin(2.0 * math.pi * 5.5 * t)
            nf = note * vibrato
            env = min(1.0, st * 45.0) * math.exp(-st * 5.2)
            lead = (
                math.sin(2.0 * math.pi * nf * st) * 0.24
                + math.sin(2.0 * math.pi * (nf * 2.0) * st) * 0.09
                + math.sin(2.0 * math.pi * (nf * 3.0) * st) * 0.04
            ) * env

        # Smooth fade at loop seam (first/last 15ms) for click-free looping
        seam = 1.0
        if t < 0.015:
            seam = t / 0.015
        elif dur - t < 0.015:
            seam = (dur - t) / 0.015

        out[i] = math.tanh((drone + drum + lead) * 0.95) * 0.55 * seam

    save_wav(OUT_DIR / "bgm_temple.wav", out)


def main() -> None:
    bake_coin()
    bake_jump()
    bake_slide()
    bake_swipe()
    bake_crash()
    bake_click()
    bake_bgm_temple()
    print(f"Baked 7 temple audio WAV files into {OUT_DIR}")


if __name__ == "__main__":
    main()
