#!/usr/bin/env python3
"""Synthesize the FrontierOS 48kHz 16-bit mono PCM acoustic foley pack.

All cues are short (40-220ms), warmly low-pass filtered (no harsh digital
beeps), normalized around -14 LUFS RMS with a strict -2.0 dBFS peak ceiling,
and copied into both system/assets/foley/ and
apps/frontier-shell/src-tauri/resources/foley/.
"""

from __future__ import annotations

import math
import random
import shutil
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 48_000
TARGET_RMS_DBFS = -14.0
PEAK_CEIL_DBFS = -2.0


def db_to_linear(db: float) -> float:
    return 10.0 ** (db / 20.0)


def one_pole_lowpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = dt / (rc + dt)
    out: list[float] = []
    prev = 0.0
    for x in samples:
        prev = prev + alpha * (x - prev)
        out.append(prev)
    return out


def one_pole_highpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * cutoff_hz)
    dt = 1.0 / SAMPLE_RATE
    alpha = rc / (rc + dt)
    out: list[float] = []
    prev_y = 0.0
    prev_x = 0.0
    for x in samples:
        y = alpha * (prev_y + x - prev_x)
        prev_y = y
        prev_x = x
        out.append(y)
    return out


def apply_fade_edges(samples: list[float], fade_in_ms: float = 3.0, fade_out_ms: float = 8.0) -> list[float]:
    n = len(samples)
    fi = min(n, int(SAMPLE_RATE * fade_in_ms / 1000.0))
    fo = min(n, int(SAMPLE_RATE * fade_out_ms / 1000.0))
    out = list(samples)
    for i in range(fi):
        out[i] *= math.sin((i / max(1, fi)) * (math.pi / 2.0))
    for i in range(fo):
        idx = n - 1 - i
        out[idx] *= math.sin((i / max(1, fo)) * (math.pi / 2.0))
    return out


def normalize_lufs_safe(samples: list[float]) -> list[float]:
    """Normalize RMS to -14 dBFS while enforcing -2 dBFS peak safety."""
    if not samples:
        return samples
    rms = math.sqrt(sum(s * s for s in samples) / len(samples))
    peak = max(abs(s) for s in samples)
    if rms <= 1e-9 or peak <= 1e-9:
        return samples
    target_rms = db_to_linear(TARGET_RMS_DBFS)
    peak_ceil = db_to_linear(PEAK_CEIL_DBFS)
    gain = min(target_rms / rms, peak_ceil / peak)
    return [max(-0.99, min(0.99, s * gain)) for s in samples]


def write_wav_16bit_mono(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = bytearray()
    for s in samples:
        val = int(round(max(-1.0, min(1.0, s)) * 32767.0))
        pcm.extend(struct.pack("<h", val))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


def gen_window_focus(rng: random.Random) -> list[float]:
    """~85ms soft dry parchment page rustle."""
    n = int(SAMPLE_RATE * 0.085)
    raw: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Two-stroke paper grain envelope
        env = math.exp(-t * 42.0) * (1.0 - math.exp(-t * 280.0))
        grain = 0.65 + 0.35 * math.sin(2.0 * math.pi * 62.0 * t)
        raw.append(rng.uniform(-1.0, 1.0) * env * grain)
    shaped = one_pole_lowpass(one_pole_highpass(raw, 420.0), 2800.0)
    return apply_fade_edges(shaped, 4.0, 14.0)


def gen_window_minimize(rng: random.Random) -> list[float]:
    """~115ms warm leather satchel flap thud."""
    n = int(SAMPLE_RATE * 0.115)
    raw: list[float] = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 148.0 * math.exp(-t * 16.0) + 56.0
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        body = math.sin(phase) * math.exp(-t * 26.0)
        leather_brush = rng.uniform(-0.22, 0.22) * math.exp(-t * 48.0)
        raw.append(body + leather_brush)
    shaped = one_pole_lowpass(raw, 980.0)
    return apply_fade_edges(shaped, 2.0, 18.0)


def gen_window_restore(rng: random.Random) -> list[float]:
    """~90ms crisp leather/brass unsnap."""
    n = int(SAMPLE_RATE * 0.090)
    raw: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        snap = math.sin(2.0 * math.pi * 410.0 * t) * math.exp(-t * 68.0)
        brass_ring = 0.55 * math.sin(2.0 * math.pi * 1120.0 * t) * math.exp(-t * 52.0)
        leather = 0.38 * math.sin(2.0 * math.pi * 185.0 * t) * math.exp(-t * 36.0)
        puff = rng.uniform(-0.18, 0.18) * math.exp(-t * 75.0)
        raw.append(snap + brass_ring + leather + puff)
    shaped = one_pole_lowpass(raw, 2600.0)
    return apply_fade_edges(shaped, 1.5, 12.0)


def gen_power_ac_connect(rng: random.Random) -> list[float]:
    """~185ms warm brass lantern strike / match ignite."""
    n = int(SAMPLE_RATE * 0.185)
    raw: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Initial striker click + warm lantern glass/brass bloom
        strike = 0.45 * rng.uniform(-1.0, 1.0) * math.exp(-t * 95.0)
        flame_bloom = 0.28 * rng.uniform(-1.0, 1.0) * math.exp(-max(0.0, t - 0.025) * 24.0) * (1.0 if t > 0.01 else t / 0.01)
        chime = (
            0.50 * math.sin(2.0 * math.pi * 392.0 * t) * math.exp(-t * 16.0)
            + 0.34 * math.sin(2.0 * math.pi * 587.3 * t) * math.exp(-t * 20.0)
            + 0.20 * math.sin(2.0 * math.pi * 784.0 * t) * math.exp(-t * 26.0)
        )
        raw.append(strike + flame_bloom + chime)
    shaped = one_pole_lowpass(raw, 2400.0)
    return apply_fade_edges(shaped, 2.0, 22.0)


def gen_power_ac_disconnect(rng: random.Random) -> list[float]:
    """~140ms soft lantern wick snuff."""
    n = int(SAMPLE_RATE * 0.140)
    raw: list[float] = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 330.0 * math.exp(-t * 8.0) + 120.0
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        drop = 0.52 * math.sin(phase) * math.exp(-t * 24.0)
        air_snuff = 0.35 * rng.uniform(-1.0, 1.0) * math.exp(-t * 34.0) * (1.0 - math.exp(-t * 180.0))
        raw.append(drop + air_snuff)
    shaped = one_pole_lowpass(raw, 1550.0)
    return apply_fade_edges(shaped, 2.5, 20.0)


def gen_battery_low(rng: random.Random) -> list[float]:
    """~220ms low resonant distant iron camp bell."""
    n = int(SAMPLE_RATE * 0.220)
    raw: list[float] = []
    partials = [(220.0, 1.0, 11.0), (331.5, 0.55, 14.0), (528.0, 0.28, 19.0), (110.0, 0.45, 9.0)]
    for i in range(n):
        t = i / SAMPLE_RATE
        val = sum(amp * math.sin(2.0 * math.pi * f * t) * math.exp(-t * decay) for f, amp, decay in partials)
        hammer = 0.22 * rng.uniform(-1.0, 1.0) * math.exp(-t * 120.0)
        raw.append(val + hammer)
    shaped = one_pole_lowpass(raw, 1350.0)
    return apply_fade_edges(shaped, 2.0, 28.0)


def gen_usb_connect(rng: random.Random) -> list[float]:
    """~75ms metallic revolver cylinder click in (double detent)."""
    n = int(SAMPLE_RATE * 0.075)
    raw: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        c1 = math.sin(2.0 * math.pi * 920.0 * t) * math.exp(-t * 110.0)
        t2 = max(0.0, t - 0.024)
        c2 = (1.0 if t >= 0.024 else 0.0) * (
            0.85 * math.sin(2.0 * math.pi * 1340.0 * t2) * math.exp(-t2 * 95.0)
            + 0.45 * math.sin(2.0 * math.pi * 480.0 * t2) * math.exp(-t2 * 70.0)
        )
        transient = 0.20 * rng.uniform(-1.0, 1.0) * (math.exp(-t * 180.0) + (math.exp(-t2 * 180.0) if t >= 0.024 else 0.0))
        raw.append(c1 + c2 + transient)
    shaped = one_pole_lowpass(raw, 3100.0)
    return apply_fade_edges(shaped, 1.0, 10.0)


def gen_usb_disconnect(rng: random.Random) -> list[float]:
    """~80ms metallic revolver cylinder click out (descending detent)."""
    n = int(SAMPLE_RATE * 0.080)
    raw: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        c1 = 0.85 * math.sin(2.0 * math.pi * 1180.0 * t) * math.exp(-t * 105.0)
        t2 = max(0.0, t - 0.026)
        c2 = (1.0 if t >= 0.026 else 0.0) * (
            0.90 * math.sin(2.0 * math.pi * 640.0 * t2) * math.exp(-t2 * 85.0)
            + 0.40 * math.sin(2.0 * math.pi * 290.0 * t2) * math.exp(-t2 * 55.0)
        )
        transient = 0.20 * rng.uniform(-1.0, 1.0) * (math.exp(-t * 180.0) + (math.exp(-t2 * 160.0) if t >= 0.026 else 0.0))
        raw.append(c1 + c2 + transient)
    shaped = one_pole_lowpass(raw, 2800.0)
    return apply_fade_edges(shaped, 1.0, 12.0)


def gen_toast_telegram(rng: random.Random) -> list[float]:
    """~205ms warm antique brass camp bell / telegraph chime."""
    n = int(SAMPLE_RATE * 0.205)
    raw: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Brass harmonic bell (D5 + warm fifth A5) with soft felt mallet onset
        f1 = 587.33
        f2 = 880.0
        bell = (
            0.70 * math.sin(2.0 * math.pi * f1 * t) * math.exp(-t * 13.0)
            + 0.38 * math.sin(2.0 * math.pi * f2 * t) * math.exp(-t * 17.0)
            + 0.16 * math.sin(2.0 * math.pi * (f1 * 2.01) * t) * math.exp(-t * 28.0)
        )
        mallet = 0.18 * rng.uniform(-1.0, 1.0) * math.exp(-t * 150.0)
        raw.append(bell + mallet)
    shaped = one_pole_lowpass(raw, 2500.0)
    return apply_fade_edges(shaped, 2.0, 25.0)


CUES = {
    "window-focus.wav": gen_window_focus,
    "window-minimize.wav": gen_window_minimize,
    "window-restore.wav": gen_window_restore,
    "power-ac-connect.wav": gen_power_ac_connect,
    "power-ac-disconnect.wav": gen_power_ac_disconnect,
    "battery-low.wav": gen_battery_low,
    "usb-connect.wav": gen_usb_connect,
    "usb-disconnect.wav": gen_usb_disconnect,
    "toast-telegram.wav": gen_toast_telegram,
}


def main() -> None:
    foley_dir = Path(__file__).resolve().parent
    repo_root = foley_dir.parents[2]
    tauri_foley_dir = repo_root / "apps" / "frontier-shell" / "src-tauri" / "resources" / "foley"
    tauri_foley_dir.mkdir(parents=True, exist_ok=True)

    rng = random.Random(1899)
    for filename, synth_fn in CUES.items():
        samples = normalize_lufs_safe(synth_fn(rng))
        out_path = foley_dir / filename
        write_wav_16bit_mono(out_path, samples)
        shutil.copy2(out_path, tauri_foley_dir / filename)
        ms = (len(samples) / SAMPLE_RATE) * 1000.0
        print(f"WAV OK: {filename} ({ms:.1f}ms, {out_path.stat().st_size} B)")


if __name__ == "__main__":
    main()
