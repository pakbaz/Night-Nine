#!/usr/bin/env python3
"""Build the last wind on Veyr (original take) from ElevenLabs sound-effect masters.

Combines wind, hollow tower resonance, rising and receding departure engines, and a
quiet open-air silence tail into one continuous 17.5 s take played in Interlude 1
(p_veyr.record) and Chapter 10 (c10_live.third).
Masters and provenance: game/assets/audio/sources/veyr-wind/.
"""
import hashlib
import json
from pathlib import Path

import numpy as np
import pyloudnorm
import soundfile as sf
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
MASTERS = ROOT / "game/assets/audio/sources/veyr-wind"
PROVENANCE = "game/assets/audio/sources/veyr-wind/veyr-wind.json"
OUT = ROOT / "game/assets/audio/effects/veyr_wind.wav"
RATE = 24000
TOTAL_SECONDS = 17.5
N = int(TOTAL_SECONDS * RATE)


def db(value: float) -> float:
    return 10.0 ** (value / 20.0)


def load_master(name: str, expected_sha256: str) -> np.ndarray:
    path = MASTERS / name
    assert hashlib.sha256(path.read_bytes()).hexdigest() == expected_sha256, name
    samples, rate = sf.read(path, always_2d=True)
    assert rate == RATE and samples.shape[1] == 2, (name, rate, samples.shape)
    sos_hp = signal.butter(3, 32.0, btype="highpass", fs=RATE, output="sos")
    return signal.sosfiltfilt(sos_hp, samples.astype(np.float64), axis=0)


def norm_rms(samples: np.ndarray, target_db: float) -> np.ndarray:
    rms = np.sqrt(np.mean(samples ** 2)) + 1e-12
    return samples * (db(target_db) / rms)


def lp(samples: np.ndarray, cutoff: float) -> np.ndarray:
    sos = signal.butter(3, cutoff, btype="lowpass", fs=RATE, output="sos")
    return signal.sosfiltfilt(sos, samples, axis=0)


def hp(samples: np.ndarray, cutoff: float) -> np.ndarray:
    sos = signal.butter(2, cutoff, btype="highpass", fs=RATE, output="sos")
    return signal.sosfiltfilt(sos, samples, axis=0)


def air_sheen(samples: np.ndarray, boost_db: float) -> np.ndarray:
    band = lp(hp(samples, 900.0), 4800.0)
    return samples + band * (db(boost_db) - 1.0)


def tile_seamless(samples: np.ndarray, total_samples: int, xfade_s: float = 0.8) -> np.ndarray:
    xf = int(xfade_s * RATE)
    step = len(samples) - xf
    out = np.zeros((total_samples + len(samples), 2), dtype=np.float64)
    w_in = np.sin(np.linspace(0, np.pi / 2, xf))[:, None]
    w_out = np.cos(np.linspace(0, np.pi / 2, xf))[:, None]
    pos = 0
    first = True
    while pos < total_samples:
        chunk = samples.copy()
        if not first:
            chunk[:xf] *= w_in
            out[pos:pos + xf] *= w_out
        out[pos:pos + len(chunk)] += chunk
        pos += step
        first = False
    return out[:total_samples]


def smooth_env(times, values) -> np.ndarray:
    t = np.arange(N) / RATE
    out = np.zeros(N, dtype=np.float64)
    for i in range(len(times) - 1):
        t0, t1 = times[i], times[i + 1]
        v0, v1 = values[i], values[i + 1]
        mask = (t >= t0) & (t <= t1)
        u = (t[mask] - t0) / max(1e-9, t1 - t0)
        s = 0.5 * (1.0 - np.cos(np.pi * u))
        out[mask] = v0 + (v1 - v0) * s
    out[t < times[0]] = values[0]
    out[t > times[-1]] = values[-1]
    return out[:, None]


def place(buf: np.ndarray, clip: np.ndarray, start_s: float, fade_in: float = 0.5, fade_out: float = 0.5, gain_db: float = 0.0):
    i0 = int(round(start_s * RATE))
    c = clip.copy() * db(gain_db)
    fi = min(int(fade_in * RATE), len(c) // 2)
    fo = min(int(fade_out * RATE), len(c) // 2)
    if fi > 0:
        c[:fi] *= np.sin(np.linspace(0, np.pi / 2, fi))[:, None] ** 2
    if fo > 0:
        c[-fo:] *= np.cos(np.linspace(0, np.pi / 2, fo))[:, None] ** 2
    i1 = min(len(buf), i0 + len(c))
    if i1 > i0:
        buf[i0:i1] += c[:i1 - i0]


def open_terrace_space(samples: np.ndarray) -> np.ndarray:
    wet = np.zeros_like(samples)
    taps = [(0.047, 0.14, 0.06), (0.093, 0.05, 0.12), (0.168, 0.08, 0.04), (0.241, 0.03, 0.06)]
    soft = lp(samples, 1800.0)
    for delay_s, gl, gr in taps:
        d = int(delay_s * RATE)
        if d < len(samples):
            wet[d:, 0] += soft[:-d, 1] * gl
            wet[d:, 1] += soft[:-d, 0] * gr
    return samples + wet


def build() -> dict:
    masters = json.loads((ROOT / PROVENANCE).read_text())["masters"]
    wind_nat = norm_rms(air_sheen(load_master("wind-natural-bed.wav", masters["wind-natural-bed.wav"]["sha256"]), 4.5), -20.5)
    wind_twr = norm_rms(load_master("wind-tower-hum.wav", masters["wind-tower-hum.wav"]["sha256"]), -23.0)
    wind_gst = norm_rms(air_sheen(load_master("wind-gust.wav", masters["wind-gust.wav"]["sha256"]), 3.5), -20.0)
    wind_air = norm_rms(lp(load_master("wind-high-air.wav", masters["wind-high-air.wav"]["sha256"]), 2600.0), -23.0)
    eng_ign = norm_rms(load_master("engine-ignition.wav", masters["engine-ignition.wav"]["sha256"]), -15.5)
    eng_roar = norm_rms(load_master("engine-ascent.wav", masters["engine-ascent.wav"]["sha256"]), -13.5)
    eng_tail = norm_rms(load_master("engine-recede.wav", masters["engine-recede.wav"]["sha256"]), -15.5)
    quiet_air = norm_rms(load_master("quiet-after.wav", masters["quiet-after.wav"]["sha256"]), -47.0)

    mix = np.zeros((N, 2), dtype=np.float64)

    bed_nat = tile_seamless(wind_nat, N, 0.7)
    env_nat = smooth_env(
        [0.0, 0.55, 1.6, 2.6, 3.6, 4.9, 5.8, 7.6, 9.4, 11.4, 12.7, 13.7, 14.4, 17.5],
        [0.0, 0.72, 1.05, 0.65, 1.15, 0.75, 0.62, 0.50, 0.40, 0.58, 0.72, 0.25, 0.0, 0.0],
    )
    mix += bed_nat * env_nat

    bed_twr = tile_seamless(wind_twr, N, 0.8)
    env_twr = smooth_env(
        [0.0, 0.9, 2.0, 3.6, 5.2, 7.8, 10.4, 12.2, 13.5, 14.3, 17.5],
        [0.0, 0.55, 0.75, 0.82, 0.55, 0.32, 0.20, 0.45, 0.16, 0.0, 0.0],
    )
    mix += bed_twr * env_twr * db(-4.5)

    bed_air = tile_seamless(wind_air, N, 0.6)
    env_air = smooth_env(
        [0.0, 1.2, 1.9, 2.8, 3.8, 5.0, 11.9, 12.8, 13.8, 14.3, 17.5],
        [0.0, 0.0, 0.26, 0.08, 0.34, 0.06, 0.0, 0.22, 0.04, 0.0, 0.0],
    )
    mix += bed_air * env_air * db(-8.5)

    place(mix, wind_gst, start_s=1.2, fade_in=0.9, fade_out=1.2, gain_db=-1.5)
    place(mix, wind_gst, start_s=10.8, fade_in=1.2, fade_out=1.6, gain_db=-6.0)

    eng_bus = np.zeros((N, 2), dtype=np.float64)
    place(eng_bus, eng_ign, start_s=5.3, fade_in=1.4, fade_out=1.2, gain_db=+1.0)
    place(eng_bus, eng_roar, start_s=6.6, fade_in=1.8, fade_out=1.5, gain_db=+2.8)
    place(eng_bus, lp(eng_roar, 560.0), start_s=7.7, fade_in=1.5, fade_out=1.8, gain_db=+0.2)
    place(eng_bus, eng_tail, start_s=8.5, fade_in=1.6, fade_out=1.7, gain_db=+1.6)

    env_eng = smooth_env(
        [0.0, 5.2, 6.4, 7.8, 8.9, 9.7, 11.1, 12.3, 13.4, 14.1, 17.5],
        [0.0, 0.0, 0.34, 0.78, 1.05, 0.94, 0.48, 0.18, 0.03, 0.0, 0.0],
    )
    eng_far = lp(eng_bus, 380.0)
    far_mix = smooth_env([0.0, 9.3, 12.9, 17.5], [0.0, 0.0, 0.86, 0.86])
    mix += (eng_bus * (1.0 - far_mix) + eng_far * far_mix) * env_eng

    mix = open_terrace_space(mix)

    bed_quiet = tile_seamless(quiet_air, N, 0.7)
    env_quiet = smooth_env(
        [0.0, 0.4, 14.3, 16.5, 17.5],
        [0.0, 0.75, 0.75, 0.55, 0.0],
    )
    mix += bed_quiet * env_quiet

    sos_warm = signal.butter(2, 5800.0, btype="lowpass", fs=RATE, output="sos")
    mix = signal.sosfiltfilt(sos_warm, mix, axis=0)

    meter = pyloudnorm.Meter(RATE)
    mix *= db(-18.0 - meter.integrated_loudness(mix))
    if np.abs(mix).max() > 0.87:
        mix = 0.87 * np.tanh(mix / 0.87)
    mix[-int(0.06 * RATE):] *= np.linspace(1.0, 0.0, int(0.06 * RATE))[:, None]

    sf.write(OUT, mix, RATE, subtype="PCM_16")
    info = sf.info(OUT)
    return {
        "veyr_wind": {
            "file": "res://assets/audio/effects/veyr_wind.wav",
            "sha256": hashlib.sha256(OUT.read_bytes()).hexdigest(),
            "seconds": round(info.frames / info.samplerate, 4),
            "provenance": PROVENANCE,
        }
    }


if __name__ == "__main__":
    built = build()
    path = ROOT / "game/assets/audio/soundscape-manifest.json"
    manifest = json.loads(path.read_text())
    manifest.update(built)
    path.write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps({name: entry["seconds"] for name, entry in built.items()}))
