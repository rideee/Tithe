"""Generate a controlled Polish voice comparison for Tithe using only stdlib.

Examples (credentials stay in environment variables, never in the repository):
  python tools/compare_voices.py --provider elevenlabs --list-voices
  python tools/compare_voices.py --provider azure --list-voices
  python tools/compare_voices.py --provider google --list-voices
  python tools/compare_voices.py --provider elevenlabs
  python tools/compare_voices.py --provider azure --speakers elder,smith
  python tools/compare_voices.py --provider google --lines intro.1,dialog.hunter.who
  python tools/compare_voices.py --report

ElevenLabs: ELEVENLABS_API_KEY, ELEVENLABS_VOICE_MALE, ELEVENLABS_VOICE_FEMALE.
  Optional: ELEVENLABS_MODEL (default eleven_multilingual_v2) and
  ELEVENLABS_VOICE_NARRATOR / ELDER / MONK / MERCHANT / SMITH / HUNTER.
Azure: AZURE_SPEECH_KEY, AZURE_SPEECH_REGION. Optional voice overrides use the
  same AZURE_VOICE_* naming; defaults are pl-PL-MarekNeural / ZofiaNeural.
Google: GOOGLE_TTS_API_KEY. Optional GOOGLE_VOICE_* overrides; defaults are
  pl-PL-Chirp3-HD-Charon / Leda and model Chirp 3 HD.

Cloud samples are written to packs/voice-comparison (ignored by git). Existing
Piper game recordings remain untouched in assets/voices/pl.
"""

from __future__ import annotations

import argparse
from array import array
import base64
import hashlib
import json
import math
import os
from pathlib import Path
import sys
import urllib.error
import urllib.parse
import urllib.request
import wave

ROOT = Path(__file__).resolve().parent.parent
LINES_PATH = ROOT / "tools" / "voice_comparison" / "lines.json"
PIPER_DIR = ROOT / "assets" / "voices" / "pl"
OUT_ROOT = ROOT / "packs" / "voice-comparison"
CREDENTIALS_PATH = OUT_ROOT / "credentials.json"
PROVIDERS = ("elevenlabs", "azure", "google")


def load_credentials() -> None:
    if not CREDENTIALS_PATH.exists():
        return
    values = json.loads(CREDENTIALS_PATH.read_text(encoding="utf-8"))
    for name, value in values.items():
        if name.isidentifier() and isinstance(value, str) and value:
            os.environ.setdefault(name, value)


def load_lines() -> list[dict]:
    lines = json.loads(LINES_PATH.read_text(encoding="utf-8"))
    game_texts = {}
    for row in (ROOT / "lang" / "pl.txt").read_text(encoding="utf-8").splitlines():
        if " = " in row and not row.startswith("#"):
            key, text = row.split(" = ", 1)
            game_texts[key.strip()] = text.strip()
    for line in lines:
        if game_texts.get(line["key"]) != line["text"]:
            raise RuntimeError(f"Comparison text no longer matches lang/pl.txt: {line['key']}")
    return lines


def require_env(*names: str) -> None:
    missing = [name for name in names if not os.environ.get(name)]
    if missing:
        raise RuntimeError("Missing environment variables: " + ", ".join(missing))


def voice_for(prefix: str, line: dict, default_male: str, default_female: str) -> str:
    specific = f"{prefix}_VOICE_{line['speaker'].upper()}"
    gender = f"{prefix}_VOICE_{line['gender'].upper()}"
    return os.environ.get(specific) or os.environ.get(gender) or (
        default_male if line["gender"] == "male" else default_female
    )


def request(url: str, *, headers: dict | None = None, payload: dict | None = None) -> bytes:
    data = None if payload is None else json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers=headers or {})
    try:
        with urllib.request.urlopen(req, timeout=120) as response:
            return response.read()
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")[:1500]
        raise RuntimeError(f"HTTP {error.code}: {detail}") from None


def save_pcm(path: Path, pcm: bytes, sample_rate: int) -> None:
    if not pcm or len(pcm) % 2:
        raise RuntimeError("Provider returned empty or invalid 16-bit PCM audio")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(sample_rate)
        output.writeframes(pcm)


def elevenlabs(line: dict, output: Path) -> dict:
    require_env("ELEVENLABS_API_KEY")
    voice_id = voice_for("ELEVENLABS", line, "", "")
    if not voice_id:
        raise RuntimeError(
            "Set ELEVENLABS_VOICE_MALE/FEMALE or per-speaker voice IDs; use --list-voices"
        )
    model = os.environ.get("ELEVENLABS_MODEL", "eleven_multilingual_v2")
    rate = 22050
    body = request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{urllib.parse.quote(voice_id)}?output_format=pcm_{rate}",
        headers={
            "xi-api-key": os.environ["ELEVENLABS_API_KEY"],
            "Accept": "application/octet-stream",
            "Content-Type": "application/json",
        },
        payload={
            "text": line["text"],
            "model_id": model,
            "language_code": "pl",
            "voice_settings": {"stability": 0.5, "similarity_boost": 0.75},
        },
    )
    save_pcm(output, body, rate)
    return {"voice": voice_id, "model": model, "sample_rate": rate}


def azure(line: dict, output: Path) -> dict:
    require_env("AZURE_SPEECH_KEY", "AZURE_SPEECH_REGION")
    region = os.environ["AZURE_SPEECH_REGION"]
    voice = voice_for("AZURE", line, "pl-PL-MarekNeural", "pl-PL-ZofiaNeural")
    rate = 24000
    ssml = (
        '<speak version="1.0" xml:lang="pl-PL">'
        f'<voice name="{voice}">{line["text"]}</voice></speak>'
    )
    req = urllib.request.Request(
        f"https://{region}.tts.speech.microsoft.com/cognitiveservices/v1",
        data=ssml.encode("utf-8"),
        headers={
            "Ocp-Apim-Subscription-Key": os.environ["AZURE_SPEECH_KEY"],
            "Content-Type": "application/ssml+xml; charset=utf-8",
            "X-Microsoft-OutputFormat": "riff-24khz-16bit-mono-pcm",
            "User-Agent": "TitheVoiceComparison",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as response:
            body = response.read()
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")[:1500]
        raise RuntimeError(f"HTTP {error.code}: {detail}") from None
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(body)
    return {"voice": voice, "model": "Azure neural", "sample_rate": rate}


def google(line: dict, output: Path) -> dict:
    require_env("GOOGLE_TTS_API_KEY")
    voice = voice_for("GOOGLE", line, "pl-PL-Chirp3-HD-Charon", "pl-PL-Chirp3-HD-Leda")
    rate = 24000
    key = urllib.parse.quote(os.environ["GOOGLE_TTS_API_KEY"])
    response = json.loads(request(
        f"https://texttospeech.googleapis.com/v1/text:synthesize?key={key}",
        headers={"Content-Type": "application/json; charset=utf-8"},
        payload={
            "input": {"text": line["text"]},
            "voice": {"languageCode": "pl-PL", "name": voice},
            "audioConfig": {"audioEncoding": "LINEAR16", "sampleRateHertz": rate},
        },
    ))
    decoded = base64.b64decode(response["audioContent"])
    if decoded.startswith(b"RIFF"):
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_bytes(decoded)
    else:
        save_pcm(output, decoded, rate)
    return {"voice": voice, "model": "Chirp 3 HD", "sample_rate": rate}


def list_voices(provider: str) -> None:
    if provider == "elevenlabs":
        require_env("ELEVENLABS_API_KEY")
        result = json.loads(request(
            "https://api.elevenlabs.io/v1/voices",
            headers={"xi-api-key": os.environ["ELEVENLABS_API_KEY"]},
        ))
        for voice in result.get("voices", []):
            labels = voice.get("labels") or {}
            print(voice["voice_id"], voice["name"], labels.get("language", ""), labels.get("accent", ""))
    elif provider == "azure":
        require_env("AZURE_SPEECH_KEY", "AZURE_SPEECH_REGION")
        region = os.environ["AZURE_SPEECH_REGION"]
        result = json.loads(request(
            f"https://{region}.tts.speech.microsoft.com/cognitiveservices/voices/list",
            headers={"Ocp-Apim-Subscription-Key": os.environ["AZURE_SPEECH_KEY"]},
        ))
        for voice in result:
            if voice.get("Locale") == "pl-PL":
                print(voice["ShortName"], voice.get("Gender", ""), voice.get("VoiceType", ""))
    else:
        require_env("GOOGLE_TTS_API_KEY")
        key = urllib.parse.quote(os.environ["GOOGLE_TTS_API_KEY"])
        result = json.loads(request(
            f"https://texttospeech.googleapis.com/v1/voices?languageCode=pl-PL&key={key}"
        ))
        for voice in result.get("voices", []):
            print(voice["name"], ",".join(voice.get("languageCodes", [])), voice.get("ssmlGender", ""))


def update_availability(lines: list[dict]) -> None:
    availability = {}
    for line in lines:
        entry = {"piper": (PIPER_DIR / f"{line['key']}.wav").exists()}
        entry.update({name: (OUT_ROOT / name / f"{line['key']}.wav").exists() for name in PROVIDERS})
        entry["supertonic"] = {
            voice: (OUT_ROOT / "supertonic" / voice / f"{line['key']}.wav").exists()
            for voice in (f"{gender}{number}" for gender in "MF" for number in range(1, 6))
        }
        entry["refined"] = (OUT_ROOT / "supertonic-refined" / f"{line['key']}.wav").exists()
        for voice in ("m3", "m4", "m5"):
            entry[f"narrator-{voice}-low"] = (
                OUT_ROOT / f"narrator-{voice}-low" / f"{line['key']}.wav"
            ).exists()
        for candidate in ("m1-low", "m2-low", "m3-low", "m5-low", "m2-deep", "m5-deep", "m3-hard"):
            entry[f"collector-{candidate}"] = (
                OUT_ROOT / f"collector-{candidate}" / f"{line['key']}.wav"
            ).exists()
        entry["collector-performance-original"] = (
            OUT_ROOT / "recordings" / f"{line['key']}.wav"
        ).exists()
        entry["collector-performance-heavy"] = (
            OUT_ROOT / "collector-performance-heavy" / f"{line['key']}.wav"
        ).exists()
        availability[line["key"]] = entry
    (ROOT / "tools" / "voice_comparison" / "availability.json").write_text(
        json.dumps(availability, indent=2), encoding="utf-8"
    )


def audio_metrics(path: Path) -> dict:
    with wave.open(str(path), "rb") as source:
        channels = source.getnchannels()
        width = source.getsampwidth()
        rate = source.getframerate()
        frames = source.getnframes()
        raw = source.readframes(frames)
    if width != 2:
        return {"seconds": round(frames / rate, 2), "sample_rate": rate, "channels": channels}
    samples = array("h", raw)
    if sys.byteorder != "little":
        samples.byteswap()
    if not samples:
        return {"seconds": 0, "sample_rate": rate, "channels": channels}
    peak = max(abs(value) for value in samples) / 32768
    rms = math.sqrt(sum(value * value for value in samples) / len(samples)) / 32768
    db = lambda value: round(20 * math.log10(max(value, 1e-9)), 1)
    return {
        "seconds": round(frames / rate, 2),
        "sample_rate": rate,
        "channels": channels,
        "peak_dbfs": db(peak),
        "rms_dbfs": db(rms),
    }


def report(lines: list[dict]) -> None:
    result = {}
    for line in lines:
        entry = {}
        paths = {"piper": PIPER_DIR / f"{line['key']}.wav"}
        paths.update({name: OUT_ROOT / name / f"{line['key']}.wav" for name in PROVIDERS})
        paths.update({
            f"supertonic-{voice}": OUT_ROOT / "supertonic" / voice / f"{line['key']}.wav"
            for voice in (f"{gender}{number}" for gender in "MF" for number in range(1, 6))
        })
        for provider, path in paths.items():
            if path.exists():
                entry[provider] = audio_metrics(path)
        result[line["key"]] = entry
    print(json.dumps(result, ensure_ascii=False, indent=2))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", choices=PROVIDERS)
    parser.add_argument("--list-voices", action="store_true")
    parser.add_argument("--speakers", help="Comma-separated speaker IDs")
    parser.add_argument("--lines", help="Comma-separated dialogue keys")
    parser.add_argument("--force", action="store_true", help="Regenerate existing samples")
    parser.add_argument("--report", action="store_true", help="Print durations and audio levels")
    args = parser.parse_args()
    load_credentials()
    lines = load_lines()
    update_availability(lines)
    if args.report:
        report(lines)
        return 0
    if not args.provider:
        parser.error("Choose --provider or --report")
    if args.list_voices:
        list_voices(args.provider)
        return 0
    speakers = set(filter(None, (args.speakers or "").split(",")))
    keys = set(filter(None, (args.lines or "").split(",")))
    selected = [line for line in lines if (not speakers or line["speaker"] in speakers)
                and (not keys or line["key"] in keys)]
    if not selected:
        raise RuntimeError("No comparison lines selected")
    generate = {"elevenlabs": elevenlabs, "azure": azure, "google": google}[args.provider]
    failed = 0
    for line in selected:
        output = OUT_ROOT / args.provider / f"{line['key']}.wav"
        if output.exists() and not args.force:
            print(f"SKIP {line['key']} (already generated)")
            continue
        try:
            settings = generate(line, output)
            settings["text_sha256"] = hashlib.sha256(line["text"].encode("utf-8")).hexdigest()
            (OUT_ROOT / args.provider / "generation.json").write_text(
                json.dumps({"provider": args.provider, **settings}, ensure_ascii=False, indent=2),
                encoding="utf-8",
            )
            print(f"OK   {line['key']} -> {output.relative_to(ROOT)}")
        except Exception as error:
            failed += 1
            print(f"FAIL {line['key']}: {error}", file=sys.stderr)
    update_availability(lines)
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
