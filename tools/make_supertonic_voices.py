"""Generate the local Polish Supertonic 3 comparison set.

Run with the dedicated environment, without network access to a TTS service:
  packs/voice-comparison/.venv/Scripts/python.exe tools/make_supertonic_voices.py

Optional filters: --voices M1,M2,F1 --lines intro.1 --force
Models and generated audio stay in the ignored packs/voice-comparison directory.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import time

from supertonic import TTS

from compare_voices import OUT_ROOT, ROOT, load_lines, update_availability

MODEL_DIR = OUT_ROOT / "supertonic-assets"
OUTPUT_DIR = OUT_ROOT / "supertonic"
REVISION = "aafc6e32416a594460b32413efc49d7fe4ce6d46"
VOICES = tuple(f"{gender}{number}" for gender in "MF" for number in range(1, 6))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--voices", help=f"Comma-separated voices: {', '.join(VOICES)}")
    parser.add_argument("--lines", help="Comma-separated dialogue keys")
    parser.add_argument("--force", action="store_true", help="Regenerate existing samples")
    args = parser.parse_args()

    voices = set(filter(None, (args.voices or ",".join(VOICES)).split(",")))
    unknown = voices.difference(VOICES)
    if unknown:
        parser.error("Unknown voices: " + ", ".join(sorted(unknown)))
    keys = set(filter(None, (args.lines or "").split(",")))
    lines = [line for line in load_lines() if not keys or line["key"] in keys]
    if not lines:
        parser.error("No comparison lines selected")

    tts = TTS(model="supertonic-3", model_dir=MODEL_DIR, auto_download=False)
    records = []
    failed = 0
    for voice in sorted(voices):
        style = tts.get_voice_style(voice)
        for line in lines:
            output = OUTPUT_DIR / voice / f"{line['key']}.wav"
            if output.exists() and not args.force:
                print(f"SKIP {voice} {line['key']}")
                continue
            try:
                started = time.perf_counter()
                wav, duration = tts.synthesize(
                    line["text"], voice_style=style, lang="pl", speed=1.0, total_steps=8
                )
                output.parent.mkdir(parents=True, exist_ok=True)
                tts.save_audio(wav, str(output))
                record = {
                    "provider": "supertonic",
                    "model": "supertonic-3",
                    "revision": REVISION,
                    "voice": voice,
                    "key": line["key"],
                    "text_sha256": hashlib.sha256(line["text"].encode("utf-8")).hexdigest(),
                    "seconds": round(float(duration[0]), 3),
                    "sample_rate": tts.sample_rate,
                    "generation_seconds": round(time.perf_counter() - started, 3),
                }
                records.append(record)
                print(f"OK   {voice} {line['key']} ({record['seconds']:.2f}s)")
            except Exception as error:
                failed += 1
                print(f"FAIL {voice} {line['key']}: {error}")

    manifest = OUTPUT_DIR / "generation.json"
    previous = json.loads(manifest.read_text(encoding="utf-8")) if manifest.exists() else []
    retained = [row for row in previous if not (row["voice"] in voices and row["key"] in keys)]
    manifest.write_text(
        json.dumps(retained + records, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    update_availability(load_lines())
    print(f"Finished: {len(records)} generated, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
