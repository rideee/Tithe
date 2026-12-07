"""Generate tax-collector voice candidates without changing game recordings.

Usage:
  packs/voice-comparison/.venv/Scripts/python.exe tools/refine_collector_voice.py

All candidates use Supertonic 3 with 16 synthesis steps and the same Polish
battle cry. Outputs stay in ignored packs/voice-comparison/collector-* folders.
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from supertonic import TTS

from make_voices import MODEL_DIR, REVISION, save, texts
from compare_voices import load_lines, update_availability

ROOT = Path(__file__).resolve().parent.parent
PACKS = ROOT / "packs" / "voice-comparison"
KEY = "shout.collector_3"
CANDIDATES = {
    "collector-m1-low": ("M1", 1.04, 0.89),
    "collector-m2-low": ("M2", 1.04, 0.89),
    "collector-m3-low": ("M3", 1.04, 0.89),
    "collector-m5-low": ("M5", 1.04, 0.89),
    "collector-m2-deep": ("M2", 1.02, 0.84),
    "collector-m5-deep": ("M5", 1.02, 0.84),
    "collector-m3-hard": ("M3", 1.12, 0.89),
}


def lower_pitch(data: np.ndarray, factor: float) -> np.ndarray:
    flat = np.asarray(data).reshape(-1)
    return np.interp(
        np.arange(0, len(flat) - 1, factor), np.arange(len(flat)), flat
    )


def main() -> int:
    text = texts()[KEY]
    tts = TTS(model="supertonic-3", model_dir=MODEL_DIR, auto_download=False)
    for name, (voice, speed, pitch) in CANDIDATES.items():
        folder = PACKS / name
        folder.mkdir(parents=True, exist_ok=True)
        wav, duration = tts.synthesize(
            text, voice_style=tts.get_voice_style(voice), lang="pl",
            speed=speed / pitch, total_steps=16,
        )
        save(folder / f"{KEY}.wav", lower_pitch(wav, pitch), tts.sample_rate)
        (folder / "generation.json").write_text(json.dumps({
            "engine": "Supertonic 3", "revision": REVISION, "steps": 16,
            "key": KEY, "voice": voice, "speed": speed, "pitch_factor": pitch,
            "seconds_before_pitch": round(float(duration[0]), 3),
        }, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"COLLECTOR {name} {voice} speed={speed} pitch={pitch}")
    update_availability(load_lines())
    print(f"Generated {len(CANDIDATES)} collector candidates")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
