"""Speaks the Polish lines of the people and the intro into assets/voices/pl.

Usage (Piper and its two voices are outside the repository, see ASSETS.md):
  godot --headless --path . res://tools/voice_lines.tscn | <piper python> tools/make_voices.py <voices folder>

The list from tools/voice_lines.gd says who says which text key. Each key
(and its ".f" variant for heroines) becomes <key>.wav, spoken by Piper with
the voice of that speaker. There are only two Polish voices with free
licences (darkman, gosia), so the men differ by pitch: a line is spoken
faster by `rate` and then played back slower by the same factor, which keeps
the tempo and lowers the voice. Texts with values filled in during play
({gold} and so on) are left out. Mono 16-bit wav at 22050 Hz.
"""

import pathlib
import sys
import wave

import numpy as np
from piper import PiperVoice, SynthesisConfig

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "voices" / "pl"
RATE = 22050
## Speaker -> voice and pitch (below 1: deeper).
SPEAKERS = {
    "narrator": ("darkman", 0.86),
    "elder": ("darkman", 0.93),
    "monk": ("darkman", 1.0),
    "merchant": ("darkman", 1.07),
    "smith": ("darkman", 0.89),
    "hunter": ("gosia", 1.0),
}


def texts():
    found = {}
    for line in (ROOT / "lang" / "pl.txt").read_text(encoding="utf-8").splitlines():
        if " = " in line and not line.startswith("#"):
            key, text = line.split(" = ", 1)
            found[key.strip()] = text.strip()
    return found


def speak(voice, text, pitch):
    config = SynthesisConfig(length_scale=pitch)
    data = np.concatenate([chunk.audio_float_array for chunk in voice.synthesize(text, syn_config=config)])
    if pitch != 1.0:
        data = np.interp(np.arange(0, len(data) - 1, pitch), np.arange(len(data)), data)
    return data / max(np.abs(data).max(), 1e-6) * 0.8


def save(path, data):
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((np.clip(data, -1, 1) * 32767).astype("<i2").tobytes())


if len(sys.argv) < 2:
    sys.exit(__doc__)
folder = pathlib.Path(sys.argv[1])
voices = {name: PiperVoice.load(str(folder / ("pl_PL-%s-medium.onnx" % name))) for name in ["darkman", "gosia"]}
all_texts = texts()
OUT.mkdir(parents=True, exist_ok=True)
for line in sys.stdin:
    parts = line.rstrip("\r\n").split("\t")
    if len(parts) != 3 or parts[0] != "LINE":
        continue
    speaker, key = parts[1], parts[2]
    voice_name, pitch = SPEAKERS[speaker]
    for variant in [key, key + ".f"]:
        text = all_texts.get(variant, "")
        if not text or "{" in text:
            continue
        save(OUT / (variant + ".wav"), speak(voices[voice_name], text, pitch))
        print(variant)
