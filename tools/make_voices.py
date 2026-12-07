"""Generate the Polish dialogue and intro recordings with local Supertonic 3.

Usage, with the isolated environment already prepared under packs:
  godot --headless --path . res://tools/voice_lines.tscn | packs/voice-comparison/.venv/Scripts/python.exe tools/make_voices.py

The list from tools/voice_lines.gd says who says which text key. Each key
(and its ".f" variant for heroines) becomes assets/voices/pl/<key>.wav.
Texts with values filled in during play ({gold} and so on) are left out.
Output is mono 16-bit WAV at the model's native 44100 Hz.

No TTS network request is made. The archived, pinned weights live outside the
repository in packs/voice-comparison/supertonic-assets. See ASSETS.md for the
MIT/OpenRAIL-M source terms and docs/dialogi-i-glosy.md for writing guidelines.
Ask Michał before generating or replacing any game voice recordings.
"""

from __future__ import annotations

import hashlib
import json
import pathlib
import sys
import wave

import numpy as np
from supertonic import TTS

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "voices" / "pl"
MODEL_DIR = ROOT / "packs" / "voice-comparison" / "supertonic-assets"
REVISION = "aafc6e32416a594460b32413efc49d7fe4ce6d46"
# Speaker -> Supertonic preset and speech speed. These are the first casting
# choices for playtesting; change them here and regenerate after approval.
SPEAKERS = {
    "narrator": ("M5", 0.96),
}
# Lower every voice by two semitones. A proportionally faster synthesis pass
# compensates for the longer pitched waveform, preserving each chosen tempo.
PITCH_FACTOR = 0.89
TOTAL_STEPS = 16


def lower_pitch(data: np.ndarray) -> np.ndarray:
    flat = np.asarray(data).reshape(-1)
    return np.interp(
        np.arange(0, len(flat) - 1, PITCH_FACTOR), np.arange(len(flat)), flat
    )


def texts() -> dict[str, str]:
    found = {}
    for line in (ROOT / "lang" / "pl.txt").read_text(encoding="utf-8").splitlines():
        if " = " in line and not line.startswith("#"):
            key, text = line.split(" = ", 1)
            found[key.strip()] = text.strip()
    return found


def save(path: pathlib.Path, data: np.ndarray, rate: int) -> None:
    data = np.asarray(data).reshape(-1)
    data = data / max(float(np.abs(data).max()), 1e-6) * 0.8
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes((np.clip(data, -1, 1) * 32767).astype("<i2").tobytes())


def main() -> int:
    tts = TTS(model="supertonic-3", model_dir=MODEL_DIR, auto_download=False)
    all_texts = texts()
    OUT.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT / "voices.json"
    previous = json.loads(manifest_path.read_text(encoding="utf-8"))["recordings"] if manifest_path.exists() else []
    # NPC dialogue is intentionally text-only; preserve only intro and the
    # separately managed collector performances in the current manifest.
    records = [row for row in previous if row["key"].startswith(("intro.", "shout.collector"))]
    for line in sys.stdin:
        parts = line.rstrip("\r\n").split("\t")
        if len(parts) != 3 or parts[0] != "LINE":
            continue
        speaker, key = parts[1], parts[2]
        voice_name, speed = SPEAKERS[speaker]
        style = tts.get_voice_style(voice_name)
        for variant in (key, key + ".f"):
            text = all_texts.get(variant, "")
            if not text or "{" in text:
                continue
            text_hash = hashlib.sha256(text.encode("utf-8")).hexdigest()
            settings_hash = hashlib.sha256(json.dumps({
                "voice": voice_name, "speed": speed,
                "pitch_factor": PITCH_FACTOR, "steps": TOTAL_STEPS,
            }, sort_keys=True).encode("utf-8")).hexdigest()
            existing = next((row for row in previous if row["key"] == variant), None)
            if existing and existing.get("settings_sha256") == settings_hash and existing["text_sha256"] == text_hash and (OUT / (variant + ".wav")).exists():
                print(f"SKIP {variant} (text unchanged)")
                continue
            # The model's Polish indexer does not accept typographic opening
            # quotes; straight quotes preserve the displayed game text.
            spoken_text = text.replace("„", '"').replace("”", '"')
            wav, duration = tts.synthesize(
                spoken_text, voice_style=style, lang="pl",
                speed=speed / PITCH_FACTOR, total_steps=TOTAL_STEPS
            )
            wav = lower_pitch(wav)
            save(OUT / (variant + ".wav"), wav, tts.sample_rate)
            records.append({
                "key": variant,
                "speaker": speaker,
                "voice": voice_name,
                "speed": speed,
                "pitch_factor": PITCH_FACTOR,
                "steps": TOTAL_STEPS,
                "settings_sha256": settings_hash,
                "seconds": round(float(duration[0]), 3),
                "sample_rate": tts.sample_rate,
                "text_sha256": text_hash,
            })
            print(f"VOICE {variant} {voice_name} {records[-1]['seconds']:.2f}s")
    manifest = {
        "engine": "Supertonic 3",
        "revision": REVISION,
        "steps": TOTAL_STEPS,
        "pitch_factor": PITCH_FACTOR,
        "speakers": SPEAKERS,
        "recordings": list({row["key"]: row for row in records}.values()),
    }
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"Generated {len({row['key'] for row in records})} game recordings")
    return 0 if records else 1


if __name__ == "__main__":
    raise SystemExit(main())
