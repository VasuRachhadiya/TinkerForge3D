"""Generate lightweight synthesized mechanical WAV SFX + gentle marimba/music-box BGM.
Zero external copyrighted audio assets required!
"""
import math
import os
import random
import struct
import wave

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)

SR = 22050  # Compact mobile-friendly sample rate (clean highs, tiny AAB footprint)


def save_wav(name: str, samples: list[float]) -> None:
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            buf.extend(struct.pack("<h", int(v * 32767.0)))
        wf.writeframes(bytes(buf))
    kb = os.path.getsize(path) / 1024.0
    print(f"[AUDIO] {name}: {kb:.1f} KB")


def env_ad(t: float, dur: float, attack: float = 0.005, power: float = 3.0) -> float:
    if t < attack:
        return t / max(attack, 1e-6)
    rem = max(0.0, 1.0 - (t - attack) / max(dur - attack, 1e-6))
    return rem ** power


def gen_ratchet() -> None:
    dur = 0.14
    n = int(SR * dur)
    rng = random.Random(101)
    out = []
    for i in range(n):
        t = i / SR
        click = math.sin(2.0 * math.pi * (880 + t * 2400) * t) * env_ad(t, 0.035, 0.001, 4.0)
        tick2 = math.sin(2.0 * math.pi * 1320 * max(0.0, t - 0.045)) * (env_ad(t - 0.045, 0.045, 0.001, 4.0) if t >= 0.045 else 0.0)
        noise = (rng.random() * 2 - 1) * 0.12 * env_ad(t, 0.025, 0.001, 3.0)
        out.append((click * 0.5 + tick2 * 0.35 + noise) * 0.7)
    save_wav("ratchet.wav", out)


def gen_tray_clink() -> None:
    dur = 0.24
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        s = (
            math.sin(2 * math.pi * 1840 * t) * 0.45
            + math.sin(2 * math.pi * 2760 * t) * 0.30
            + math.sin(2 * math.pi * 4120 * t) * 0.18
        ) * env_ad(t, dur, 0.002, 3.6)
        out.append(s * 0.55)
    save_wav("tray_clink.wav", out)


def gen_brush_fizz() -> None:
    dur = 0.22
    n = int(SR * dur)
    rng = random.Random(202)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        raw = rng.random() * 2 - 1
        hp = raw - prev * 0.65
        prev = raw
        env = math.sin(math.pi * (t / dur)) ** 0.8
        shimmer = math.sin(2 * math.pi * 3200 * t) * 0.08
        out.append((hp * 0.32 + shimmer) * env * 0.6)
    save_wav("brush_fizz.wav", out)


def gen_snap_chime() -> None:
    dur = 0.36
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        # Warm brass harmonic fifth chime
        s = (
            math.sin(2 * math.pi * 587.33 * t) * 0.45 * env_ad(t, dur, 0.003, 2.2)
            + math.sin(2 * math.pi * 880.00 * t) * 0.32 * env_ad(t, dur, 0.003, 2.8)
            + math.sin(2 * math.pi * 1174.66 * t) * 0.22 * env_ad(t, dur, 0.003, 3.5)
        )
        out.append(s * 0.65)
    save_wav("snap_chime.wav", out)


def gen_clunk() -> None:
    dur = 0.18
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        freq = 160.0 - 70.0 * (t / dur)
        s = (math.sin(2 * math.pi * freq * t) * 0.7 + math.sin(2 * math.pi * freq * 1.6 * t) * 0.2) * env_ad(t, dur, 0.002, 2.5)
        out.append(s * 0.65)
    save_wav("clunk.wav", out)


def gen_air_hiss() -> None:
    dur = 0.35
    n = int(SR * dur)
    rng = random.Random(303)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        white = rng.random() * 2 - 1
        lp = lp * 0.3 + white * 0.7
        env = math.sin(math.pi * min(1.0, t / dur)) * (1.0 - t / dur * 0.4)
        out.append(lp * env * 0.35)
    save_wav("air_hiss.wav", out)


def gen_ignite() -> None:
    dur = 0.65
    n = int(SR * dur)
    rng = random.Random(404)
    out = []
    for i in range(n):
        t = i / SR
        whoosh = (rng.random() * 2 - 1) * 0.25 * math.sin(math.pi * (t / dur))
        rise = math.sin(2 * math.pi * (140 + 520 * (t / dur) ** 1.4) * t) * 0.35 * env_ad(t, dur, 0.06, 1.8)
        bell = math.sin(2 * math.pi * 660 * max(0.0, t - 0.15)) * (0.28 * env_ad(t - 0.15, 0.5, 0.01, 2.5) if t >= 0.15 else 0.0)
        out.append((whoosh + rise + bell) * 0.7)
    save_wav("ignite.wav", out)


def gen_sputter() -> None:
    dur = 0.58
    n = int(SR * dur)
    rng = random.Random(505)
    out = []
    for i in range(n):
        t = i / SR
        wobble = math.sin(2 * math.pi * 16 * t) * 0.5 + 0.5
        pitch = 220.0 - 115.0 * (t / dur) + math.sin(2 * math.pi * 24 * t) * 18.0
        tone = math.sin(2 * math.pi * pitch * t) * 0.45 * wobble
        puff = (rng.random() * 2 - 1) * 0.22 * (1.0 if int(t * 14) % 2 == 0 else 0.2)
        out.append((tone + puff) * env_ad(t, dur, 0.01, 1.4) * 0.72)
    save_wav("sputter.wav", out)


def gen_victory() -> None:
    dur = 1.15
    notes = [(523.25, 0.0), (659.25, 0.11), (783.99, 0.22), (1046.50, 0.34)]
    n = int(SR * dur)
    out = [0.0] * n
    for freq, start in notes:
        si = int(start * SR)
        for i in range(si, n):
            t = (i - si) / SR
            d = dur - start
            s = (
                math.sin(2 * math.pi * freq * t) * 0.5
                + math.sin(2 * math.pi * freq * 2.0 * t) * 0.22
                + math.sin(2 * math.pi * freq * 3.0 * t) * 0.08
            ) * env_ad(t, d, 0.005, 2.2)
            out[i] += s * 0.38
    save_wav("victory.wav", out)


def gen_ui_tap() -> None:
    dur = 0.07
    n = int(SR * dur)
    out = [math.sin(2 * math.pi * 720 * (i / SR)) * env_ad(i / SR, dur, 0.002, 4.0) * 0.45 for i in range(n)]
    save_wav("ui_tap.wav", out)


def gen_coin() -> None:
    dur = 0.26
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        f = 987.77 if t < 0.075 else 1318.51
        out.append(math.sin(2 * math.pi * f * t) * env_ad(t if t < 0.075 else t - 0.075, 0.18, 0.002, 2.8) * 0.55)
    save_wav("coin.wav", out)


def gen_dial_detent() -> None:
    dur = 0.065
    n = int(SR * dur)
    out = [
        (math.sin(2 * math.pi * 1180 * (i / SR)) * 0.55 + math.sin(2 * math.pi * 2360 * (i / SR)) * 0.25)
        * env_ad(i / SR, dur, 0.001, 5.0)
        * 0.5
        for i in range(n)
    ]
    save_wav("dial_detent.wav", out)


def gen_workshop_bgm() -> None:
    # Warm gentle sunlit marimba / music-box loop (12 seconds, seamless loop)
    dur = 12.0
    n = int(SR * dur)
    out = [0.0] * n
    # F major warm watchmaker motif
    scale = [
        (261.63, 0.0), (329.63, 0.5), (392.00, 1.0), (329.63, 1.5),
        (293.66, 2.0), (349.23, 2.5), (440.00, 3.0), (349.23, 3.5),
        (329.63, 4.0), (392.00, 4.5), (523.25, 5.0), (392.00, 5.5),
        (293.66, 6.0), (349.23, 6.5), (440.00, 7.0), (523.25, 7.5),
        (261.63, 8.0), (349.23, 8.5), (440.00, 9.0), (392.00, 9.5),
        (329.63, 10.0), (392.00, 10.5), (293.66, 11.0), (329.63, 11.5),
    ]
    for freq, start in scale:
        si = int(start * SR)
        note_dur = 1.35
        for k in range(int(note_dur * SR)):
            idx = (si + k) % n
            t = k / SR
            env = env_ad(t, note_dur, 0.008, 2.6)
            tone = (
                math.sin(2 * math.pi * freq * t) * 0.65
                + math.sin(2 * math.pi * freq * 2.0 * t) * 0.16
                + math.sin(2 * math.pi * freq * 4.0 * t) * 0.04
            )
            out[idx] += tone * env * 0.14
    # Subtle warm pad bed (seamless harmonics of 1/12 Hz)
    for i in range(n):
        t = i / SR
        pad = (
            math.sin(2 * math.pi * 130.81 * t) * 0.045
            + math.sin(2 * math.pi * 196.00 * t) * 0.032
        ) * (0.75 + 0.25 * math.sin(2 * math.pi * (t / dur)))
        out[i] += pad
    save_wav("workshop_bgm.wav", out)


if __name__ == "__main__":
    gen_ratchet()
    gen_tray_clink()
    gen_brush_fizz()
    gen_snap_chime()
    gen_clunk()
    gen_air_hiss()
    gen_ignite()
    gen_sputter()
    gen_victory()
    gen_ui_tap()
    gen_coin()
    gen_dial_detent()
    gen_workshop_bgm()
    print("All audio assets generated.")
