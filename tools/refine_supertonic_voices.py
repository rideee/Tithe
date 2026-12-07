"""Generate refined Supertonic comparisons without changing game recordings.

Usage:
  godot --headless --path . res://tools/voice_lines.tscn | packs/voice-comparison/.venv/Scripts/python.exe tools/refine_supertonic_voices.py

Uses 16 synthesis steps for all lines. Also creates three two-semitone-lower
narrator candidates, synthesised slightly faster first so the final tempo is
about 0.96x. Outputs stay in ignored packs/voice-comparison.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from supertonic import TTS

from make_voices import MODEL_DIR, REVISION, SPEAKERS, save, texts
from compare_voices import load_lines, update_availability

ROOT = Path(__file__).resolve().parent.parent
PACKS = ROOT / "packs" / "voice-comparison"
REFINED = PACKS / "supertonic-refined"


def lower_pitch(data: np.ndarray, factor: float = 0.89) -> np.ndarray:
    flat = np.asarray(data).reshape(-1)
    return np.interp(
        np.arange(0, len(flat) - 1, factor), np.arange(len(flat)), flat
    )


def synthesize(tts: TTS, text: str, voice: str, speed: float) -> tuple[np.ndarray, float]:
    style = tts.get_voice_style(voice)
    spoken_text = text.replace("„", '"').replace("”", '"')
    wav, duration = tts.synthesize(
        spoken_text, voice_style=style, lang="pl", speed=speed, total_steps=16
    )
    return wav, round(float(duration[0]), 3)


def write_manifest(folder: Path, records: list[dict]) -> None:
    (folder / "generation.json").write_text(json.dumps({
        "engine": "Supertonic 3", "revision": REVISION, "steps": 16,
        "recordings": records,
    }, ensure_ascii=False, indent=2), encoding="utf-8")


def main() -> int:
    tts = TTS(model="supertonic-3", model_dir=MODEL_DIR, auto_download=False)
    all_texts = texts()
    REFINED.mkdir(parents=True, exist_ok=True)
    records = []
    narrator_records: dict[str, list[dict]] = {f"narrator-{voice.lower()}-low": [] for voice in ("M3", "M4", "M5")}
    for line in sys.stdin:
        parts = line.rstrip("\r\n").split("\t")
        if len(parts) != 3 or parts[0] != "LINE":
            continue
        speaker, key = parts[1], parts[2]
        voice, speed = SPEAKERS[speaker]
        for variant in (key, key + ".f"):
            text = all_texts.get(variant, "")
            if not text or "{" in text:
                continue
            wav, seconds = synthesize(tts, text, voice, speed)
            save(REFINED / (variant + ".wav"), wav, tts.sample_rate)
            records.append({
                "key": variant, "voice": voice, "speed": speed, "seconds": seconds,
                "text_sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(),
            })
            print(f"REFINED {variant} {voice} {seconds:.2f}s")
            if speaker == "narrator":
                for candidate in ("M3", "M4", "M5"):
                    wav, seconds = synthesize(tts, text, candidate, 1.08)
                    wav = lower_pitch(wav)
                    folder = PACKS / f"narrator-{candidate.lower()}-low"
                    folder.mkdir(parents=True, exist_ok=True)
                    save(folder / (variant + ".wav"), wav, tts.sample_rate)
                    narrator_records[f"narrator-{candidate.lower()}-low"].append({
                        "key": variant, "voice": candidate, "synthesis_speed": 1.08,
                        "pitch_factor": 0.89, "seconds_before_pitch": seconds,
                        "text_sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(),
                    })
                    print(f"NARRATOR {candidate} {variant} {seconds:.2f}s")
    write_manifest(REFINED, records)
    for name, rows in narrator_records.items():
        write_manifest(PACKS / name, rows)
    print(f"Generated {len(records)} refined lines and {sum(map(len, narrator_records.values()))} narrator candidates")
    update_availability(load_lines())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
