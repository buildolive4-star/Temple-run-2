#!/usr/bin/env python3
"""
Pre-bakes crisp, upbeat, energetic & pleasant WAV sound effects and looping
Insta Run Adventure music into assets/audio/ with zero runtime CPU lag.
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
        env = math.exp(-t * 13.5)
        f1 = 1318.5 if t < 0.06 else 1760.0  # E6 -> A6 bright bell chime
        s = (
            math.sin(2.0 * math.pi * f1 * t) * 0.54
            + math.sin(2.0 * math.pi * (f1 * 2.0) * t) * 0.24 * math.exp(-t * 19.0)
            + math.sin(2.0 * math.pi * (f1 * 3.0) * t) * 0.10 * math.exp(-t * 25.0)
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
        freq = 210.0 + 480.0 * (u ** 0.72)
        phase += 2.0 * math.pi * freq / SR
        env = math.sin(math.pi * min(1.0, u)) * math.exp(-t * 4.2)
        whoosh = rng.uniform(-1.0, 1.0) * 0.12 * math.exp(-t * 13.0)
        s = math.sin(phase) * 0.56 + whoosh
        out.append(s * env * 0.88)
    save_wav(OUT_DIR / "sfx_jump.wav", out)


def bake_slide() -> None:
    dur = 0.32
    n = int(SR * dur)
    rng = random.Random(202)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        noise = rng.uniform(-1.0, 1.0)
        cutoff = 0.28 - 0.16 * u
        lp = lp + cutoff * (noise - lp)
        env = math.sin(math.pi * min(1.0, u)) * (1.0 - 0.35 * u)
        thump = math.sin(2.0 * math.pi * (145.0 - 72.0 * u) * t) * math.exp(-t * 15.0) * 0.28
        out.append((lp * 0.72 + thump) * env * 0.82)
    save_wav(OUT_DIR / "sfx_slide.wav", out)


def bake_swipe() -> None:
    dur = 0.11
    n = int(SR * dur)
    rng = random.Random(303)
    out = []
    lp = 0.0
    phase = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        noise = rng.uniform(-1.0, 1.0)
        lp = lp + 0.34 * (noise - lp)
        freq = 360.0 + 280.0 * math.sin(math.pi * u)
        phase += 2.0 * math.pi * freq / SR
        env = math.sin(math.pi * u)
        out.append((lp * 0.38 + math.sin(phase) * 0.26) * env * 0.72)
    save_wav(OUT_DIR / "sfx_swipe.wav", out)


def bake_crash() -> None:
    dur = 0.60
    n = int(SR * dur)
    rng = random.Random(404)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        noise = rng.uniform(-1.0, 1.0)
        lp = lp + 0.18 * (noise - lp)
        boom = math.sin(2.0 * math.pi * (92.0 * math.exp(-t * 4.0) + 34.0) * t) * math.exp(-t * 4.5)
        gong = (
            math.sin(2.0 * math.pi * 165.0 * t) * 0.30
            + math.sin(2.0 * math.pi * 248.0 * t) * 0.18
            + math.sin(2.0 * math.pi * 392.0 * t) * 0.10
        ) * math.exp(-t * 3.8)
        crunch = lp * math.exp(-t * 9.5) * 0.62
        out.append(math.tanh((boom * 0.85 + crunch + gong * 0.50) * 1.12) * 0.88)
    save_wav(OUT_DIR / "sfx_crash.wav", out)


def bake_click() -> None:
    dur = 0.075
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 50.0)
        s = math.sin(2.0 * math.pi * 784.0 * t) * 0.52 + math.sin(2.0 * math.pi * 1174.7 * t) * 0.28
        out.append(s * env * 0.72)
    save_wav(OUT_DIR / "sfx_click.wav", out)


def _midi_to_hz(m: int) -> float:
    return 440.0 * (2.0 ** ((m - 69) / 12.0))


def bake_bgm_temple() -> None:
    """
    Seamless 15-second (128 BPM = 32 beats = 8 bars) upbeat, joyful, energetic
    Adventure-Pop / Tropical Kalimba & Heroic Synth melody!
    Progression (C Major / A Minor heroic uplifting loop):
      Bar 1-2: Fmaj7 -> G6  | Bar 3-4: Am7 -> Em7
      Bar 5-6: Fmaj7 -> G6  | Bar 7-8: Cmaj7 -> Gsus4 -> G
    """
    bpm = 128.0
    beat_sec = 60.0 / bpm
    step_sec = beat_sec * 0.5  # Eighth notes (0.234375s)
    total_steps = 64  # 8 full bars = 15.0 seconds seamless loop
    dur = total_steps * step_sec
    n = int(round(SR * dur))
    rng = random.Random(909)

    # Chord roots (MIDI) per bar (8 bars)
    bar_chords = [
        (53, [65, 69, 72, 76]),  # Fmaj7
        (55, [67, 71, 74, 76]),  # G6
        (57, [69, 72, 76, 79]),  # Am7
        (52, [64, 67, 71, 74]),  # Em7
        (53, [65, 69, 72, 76]),  # Fmaj7
        (55, [67, 71, 74, 79]),  # G
        (48, [64, 67, 72, 76]),  # Cmaj7
        (55, [62, 67, 71, 74]),  # G turnaround
    ]

    # Bright, catchy, joyful heroic adventure melody (MIDI notes, 0 = rest), 64 eighth-note steps
    melody = [
        # Bar 1 (Fmaj7)
        72, 0, 76, 79, 76, 0, 74, 72,
        # Bar 2 (G6)
        74, 0, 76, 79, 81, 0, 79, 76,
        # Bar 3 (Am7)
        81, 0, 79, 76, 72, 0, 74, 76,
        # Bar 4 (Em7)
        74, 0, 71, 67, 71, 74, 76, 0,
        # Bar 5 (Fmaj7) - energetic high hook!
        76, 0, 79, 81, 84, 0, 81, 79,
        # Bar 6 (G)
        83, 0, 81, 79, 76, 0, 79, 81,
        # Bar 7 (Cmaj7) - triumphant peak!
        84, 0, 83, 79, 76, 0, 72, 76,
        # Bar 8 (G turnaround back into Bar 1)
        79, 76, 74, 71, 74, 0, 76, 0,
    ]

    # Sparkling kalimba/marimba 16th-note arpeggio pattern offsets within chord
    arp_pattern = [0, 1, 2, 3, 2, 1, 3, 2]

    out = [0.0] * n
    lp_shaker = 0.0
    lp_pad = 0.0
    bass_phase = 0.0

    for i in range(n):
        t = i / SR
        step_f = t / step_sec
        step_idx = int(step_f) % total_steps
        st = t - int(step_f) * step_sec
        bar_idx = (step_idx // 8) % 8
        in_bar = step_idx % 8
        bass_midi, chord_notes = bar_chords[bar_idx]

        # 1. Warm lush pad chords (gentle triangle/sine blend with subtle chorus)
        pad = 0.0
        for ci, cm in enumerate(chord_notes):
            cf = _midi_to_hz(cm - 12)
            detune = 1.0 + (0.0022 if ci % 2 == 0 else -0.0022)
            pad += math.sin(2.0 * math.pi * cf * detune * t) * 0.048
        # Gentle sidechain ducking on quarter-note kicks for modern energetic bounce!
        beat_pos = (t % beat_sec) / beat_sec
        sidechain = 0.55 + 0.45 * min(1.0, beat_pos * 2.8)
        lp_pad = lp_pad + 0.14 * (pad - lp_pad)
        pad_out = lp_pad * sidechain

        # 2. Bouncy punchy bassline (octave groove on eighth notes)
        bass_note = bass_midi if (in_bar % 2 == 0) else (bass_midi + 12)
        bf = _midi_to_hz(bass_note - 12)
        bass_phase += 2.0 * math.pi * bf / SR
        bass_env = min(1.0, st * 65.0) * math.exp(-st * 6.5)
        bass_wave = math.sin(bass_phase) * 0.65 + math.sin(bass_phase * 2.0) * 0.22
        bass_out = bass_wave * bass_env * 0.28

        # 3. Sparkling tropical kalimba / marimba pluck arpeggio (16th-note shimmer)
        sub_step_sec = step_sec * 0.5
        sub_idx = int(t / sub_step_sec)
        sub_t = t - sub_idx * sub_step_sec
        arp_midi = chord_notes[arp_pattern[sub_idx % len(arp_pattern)]]
        af = _midi_to_hz(arp_midi)
        arp_env = min(1.0, sub_t * 140.0) * math.exp(-sub_t * 17.0)
        arp_out = (
            math.sin(2.0 * math.pi * af * sub_t) * 0.14
            + math.sin(2.0 * math.pi * (af * 2.0) * sub_t) * 0.05 * math.exp(-sub_t * 28.0)
        ) * arp_env

        # 4. Catchy, warm, uplifting lead melody (soft flute-bell synth with silky vibrato)
        m_midi = melody[step_idx]
        lead_out = 0.0
        if m_midi > 0:
            mf = _midi_to_hz(m_midi) * (1.0 + 0.0045 * math.sin(2.0 * math.pi * 5.6 * t))
            m_env = min(1.0, st * 55.0) * math.exp(-st * 3.8)
            # Soft rounded harmonic blend (pleasant, zero harshness!)
            lead_out = (
                math.sin(2.0 * math.pi * mf * st) * 0.26
                + math.sin(2.0 * math.pi * (mf * 2.0) * st) * 0.08 * math.exp(-st * 9.0)
                + math.sin(2.0 * math.pi * (mf * 0.5) * st) * 0.06
            ) * m_env

        # 5. Energetic modern adventure drums (punchy kick + crisp clap/snare + bouncy hi-hat)
        drum = 0.0
        if in_bar % 2 == 0:
            # Four-on-the-floor energetic punchy kick
            kf = 128.0 * math.exp(-st * 30.0) + 48.0
            drum += math.sin(2.0 * math.pi * kf * st) * math.exp(-st * 15.0) * 0.34
        noise = rng.uniform(-1.0, 1.0)
        lp_shaker = lp_shaker + 0.38 * (noise - lp_shaker)
        hp_noise = noise - lp_shaker
        if in_bar == 2 or in_bar == 6:
            # Crisp upbeat clap/snare on beats 2 & 4
            drum += hp_noise * math.exp(-st * 26.0) * 0.22
            drum += math.sin(2.0 * math.pi * 195.0 * st) * math.exp(-st * 28.0) * 0.14
        # Energetic off-beat tropical shaker / hi-hat
        hat_amp = 0.095 if (in_bar % 2 == 1) else 0.042
        drum += hp_noise * math.exp(-sub_t * 48.0) * hat_amp

        # Smooth 18ms loop cross-fade edges for 100% click-free looping
        seam = 1.0
        if t < 0.018:
            seam = t / 0.018
        elif dur - t < 0.018:
            seam = (dur - t) / 0.018

        mix = pad_out + bass_out + arp_out + lead_out + drum
        out[i] = math.tanh(mix * 1.05) * 0.58 * seam

    save_wav(OUT_DIR / "bgm_temple.wav", out)


def main() -> None:
    bake_coin()
    bake_jump()
    bake_slide()
    bake_swipe()
    bake_crash()
    bake_click()
    bake_bgm_temple()
    print(f"Baked 7 energetic adventure audio WAV files into {OUT_DIR}")


if __name__ == "__main__":
    main()
