"""Turn Michał's collector performances into heavier, aggressive game candidates.

Keeps the original timing and performance. Uses a local phase-vocoder pitch shift,
voice EQ, mild saturation, active-level matching and a soft peak limiter.
Originals remain untouched in packs/voice-comparison/recordings.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import wave

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "packs" / "voice-comparison" / "recordings"
OUTPUT = ROOT / "packs" / "voice-comparison" / "collector-performance-heavy"
PITCH_FACTOR = 0.89
EXPECTED = {
    *(f"shout.collector_{index}" for index in range(1, 4)),
    *(f"shout.collector_taunt_{index}" for index in range(1, 5)),
    *(f"shout.collector_spin_{index}" for index in range(1, 3)),
}


def read_wav(path: Path) -> tuple[np.ndarray, int]:
    with wave.open(str(path), "rb") as source:
        assert source.getnchannels() == 1 and source.getsampwidth() == 2
        rate = source.getframerate()
        samples = np.frombuffer(source.readframes(source.getnframes()), dtype="<i2")
    return samples.astype(np.float64) / 32768, rate


def trim_silence(samples: np.ndarray, rate: int) -> np.ndarray:
    peak = max(float(np.max(np.abs(samples))), 1e-6)
    active = np.flatnonzero(np.abs(samples) > max(0.003, peak * 0.018))
    if not len(active):
        return samples
    padding = round(rate * 0.07)
    return samples[max(0, active[0] - padding):min(len(samples), active[-1] + padding)]


def phase_vocoder_stretch(samples: np.ndarray, rate: float) -> np.ndarray:
    """Change duration by `rate` while preserving pitch (rate > 1 is faster)."""
    n_fft = 2048
    hop = 512
    _, _, spectrum = signal.stft(
        samples, fs=1.0, window="hann", nperseg=n_fft,
        noverlap=n_fft - hop, nfft=n_fft, boundary="zeros", padded=True,
    )
    steps = np.arange(0, spectrum.shape[1] - 1, rate)
    frequencies = 2 * np.pi * hop * np.arange(n_fft // 2 + 1) / n_fft
    phase = np.angle(spectrum[:, 0])
    stretched = np.zeros((n_fft // 2 + 1, len(steps)), dtype=np.complex128)
    for column, step in enumerate(steps):
        left = int(step)
        right = min(left + 1, spectrum.shape[1] - 1)
        blend = step - left
        magnitude = (1 - blend) * np.abs(spectrum[:, left]) + blend * np.abs(spectrum[:, right])
        stretched[:, column] = magnitude * np.exp(1j * phase)
        advance = np.angle(spectrum[:, right] * np.conj(spectrum[:, left])) - frequencies
        advance -= 2 * np.pi * np.round(advance / (2 * np.pi))
        phase += frequencies + advance
    _, result = signal.istft(
        stretched, fs=1.0, window="hann", nperseg=n_fft,
        noverlap=n_fft - hop, nfft=n_fft, boundary=True,
    )
    return result


def pitch_shift(samples: np.ndarray, factor: float) -> np.ndarray:
    slower = signal.resample(samples, round(len(samples) / factor))
    restored = phase_vocoder_stretch(slower, 1 / factor)
    return signal.resample(restored, len(samples))


def low_shelf(samples: np.ndarray, rate: int, frequency: float, gain_db: float) -> np.ndarray:
    amplitude = 10 ** (gain_db / 40)
    omega = 2 * np.pi * frequency / rate
    cosine = np.cos(omega)
    alpha = np.sin(omega) / 2 * np.sqrt(2)
    root = 2 * np.sqrt(amplitude) * alpha
    b = [amplitude * ((amplitude + 1) - (amplitude - 1) * cosine + root),
         2 * amplitude * ((amplitude - 1) - (amplitude + 1) * cosine),
         amplitude * ((amplitude + 1) - (amplitude - 1) * cosine - root)]
    a = [(amplitude + 1) + (amplitude - 1) * cosine + root,
         -2 * ((amplitude - 1) + (amplitude + 1) * cosine),
         (amplitude + 1) + (amplitude - 1) * cosine - root]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], samples)


def peak_filter(samples: np.ndarray, rate: int, frequency: float, gain_db: float, q: float) -> np.ndarray:
    amplitude = 10 ** (gain_db / 40)
    omega = 2 * np.pi * frequency / rate
    alpha = np.sin(omega) / (2 * q)
    cosine = np.cos(omega)
    b = [1 + alpha * amplitude, -2 * cosine, 1 - alpha * amplitude]
    a = [1 + alpha / amplitude, -2 * cosine, 1 - alpha / amplitude]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], samples)


def process(samples: np.ndarray, rate: int) -> np.ndarray:
    samples = trim_silence(samples, rate)
    samples = pitch_shift(samples, PITCH_FACTOR)
    highpass = signal.butter(2, 48 / (rate / 2), btype="highpass", output="sos")
    samples = signal.sosfilt(highpass, samples)
    samples = low_shelf(samples, rate, 170, 2.5)
    samples = peak_filter(samples, rate, 2500, 4.0, 0.8)
    samples = peak_filter(samples, rate, 4300, 2.0, 1.0)
    samples = np.tanh(samples * 1.3) / np.tanh(1.3)
    active = np.abs(samples) > max(0.008, np.max(np.abs(samples)) * 0.03)
    rms = np.sqrt(np.mean(samples[active] ** 2)) if np.any(active) else np.sqrt(np.mean(samples ** 2))
    samples *= (10 ** (-17.5 / 20)) / max(rms, 1e-6)
    samples = np.tanh(samples / 0.88) * 0.88
    peak = max(float(np.max(np.abs(samples))), 1e-6)
    if peak > 0.89:
        samples *= 0.89 / peak
    return samples


def save_wav(path: Path, samples: np.ndarray, rate: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(rate)
        output.writeframes((np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes())


def install(records: list[dict]) -> None:
    destination = ROOT / "assets" / "voices" / "pl"
    manifest_path = destination / "voices.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    manifest["speakers"].pop("collector", None)
    retained = [row for row in manifest["recordings"] if row["key"] not in EXPECTED]
    for record in records:
        key = record["key"]
        shutil.copy2(OUTPUT / f"{key}.wav", destination / f"{key}.wav")
        retained.append({
            **record, "speaker": "collector", "voice": "Michał — processed performance",
            "processing": "performance-heavy-v1",
        })
    manifest["recordings"] = retained
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"Installed {len(records)} processed performances in {destination}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true", help="Copy approved performances into game assets")
    args = parser.parse_args()
    found = {path.stem for path in SOURCE.glob("*.wav")}
    missing = EXPECTED - found
    if missing:
        raise RuntimeError("Missing collector recordings: " + ", ".join(sorted(missing)))
    records = []
    for key in sorted(EXPECTED):
        samples, rate = read_wav(SOURCE / f"{key}.wav")
        processed = process(samples, rate)
        save_wav(OUTPUT / f"{key}.wav", processed, rate)
        records.append({"key": key, "sample_rate": rate, "seconds": round(len(processed) / rate, 3)})
        print(f"HEAVY {key}: {len(samples) / rate:.2f}s -> {len(processed) / rate:.2f}s")
    (OUTPUT / "generation.json").write_text(json.dumps({
        "source": "Michał's local performances", "pitch_factor": PITCH_FACTOR,
        "processing": "phase-vocoder pitch shift, voice EQ, mild saturation, active RMS -17.5 dBFS, soft limiting",
        "recordings": records,
    }, ensure_ascii=False, indent=2), encoding="utf-8")
    if args.install:
        install(records)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
