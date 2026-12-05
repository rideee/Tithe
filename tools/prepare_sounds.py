"""Copies the needed sounds from the unpacked sound packs into assets/sounds.

Usage: python tools/prepare_sounds.py <folder with the unpacked packs>

The folder holds (all CC0, see ASSETS.md):
  impact/            kenney_impact-sounds.zip
  rpgaudio/          kenney_rpg-audio.zip
  interface/         kenney_interface-sounds.zip
  rpg_sound_pack/    rpg_sound_pack.zip (artisticdude, OpenGameArt)
  combat150/         150gameeffectsounds.zip (OpenGameArt)
  fire-1_0.ogg, Forest_Ambience.mp3, death pain grunts.wav (OpenGameArt)
  medieval/          English Longbow Shoot.wav, Scythian Recurve Shoot.wav and
                     Crossbow Shoot.wav from medieval_sfx_textures_1_of_2.7z
                     (Still North Media, OpenGameArt)
  portal/            magical_1_0.ogg (JaggedStone) and teleport.wav (Ogrebane),
                     OpenGameArt
  female/            female_scream_1, female_hurt_grunts_groans_1 (AuraVoice) and
                     screams_0 (WuxiaScrub), OpenGameArt; their ogg files are
                     first decoded to wav with tools/ogg_to_wav.gd
  music/             the music tracks named in MUSIC (OpenGameArt)

Ogg and mp3 files are copied as they are. Wav files become mono 16-bit at
22050 Hz with silence cut off, which keeps the repository small; recordings
with many voices are cut into single sounds where the sound is loud.
Only the Python standard library is used.
"""

import array
import pathlib
import shutil
import sys
import wave

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
MUSIC_OUT = OUT.parent / "music"
RATE = 22050

# Name in the game -> files (relative to the packs folder, found by file name).
COPY = {
    "swing": ["swing.wav", "swing2.wav", "swing3.wav"],
    "hit": ["knifeSlice.ogg", "knifeSlice2.ogg", "chop.ogg"],
    "hit_heavy": ["impactPunch_heavy_000.ogg", "impactPunch_heavy_001.ogg", "impactPunch_heavy_002.ogg"],
    "punch": ["impactPunch_medium_000.ogg", "impactPunch_medium_001.ogg", "impactPunch_medium_002.ogg"],
    "block": ["impactPlank_medium_000.ogg", "impactPlank_medium_001.ogg", "impactWood_heavy_001.ogg"],
    "bolt_hit": ["impactWood_heavy_002.ogg", "impactWood_heavy_003.ogg"],
    "fire_blast": ["Fire Spell Impact 1_s06.wav", "Fire Spell Impact 2_s06.wav"],
    "poison": ["slime_000_48kHz_16bit_0.5s_691d3d6e_s04.wav"],
    "roll": ["cloth1.ogg", "cloth2.ogg", "cloth3.ogg"],
    "level_up": ["Healing Spell Impact 1_s08.wav"],
    "portal_open": ["magical_1_0.ogg"],
    "portal_use": ["teleport.wav"],
    "potion": ["bubble.wav", "bubble2.wav"],
    "tonic": ["bottle.wav"],
    "gold": ["handleCoins.ogg", "handleCoins2.ogg"],
    "pickup": ["handleSmallLeather.ogg", "handleSmallLeather2.ogg"],
    "item_drop": ["dropLeather.ogg"],
    "equip": ["armor-light.wav", "chainmail1.wav", "cloth-heavy.wav"],
    "ui_click": ["click_001.ogg", "click_002.ogg"],
    "ui_error": ["error_004.ogg"],
    "campfire": ["fire-1_0.ogg"],
    "forest": ["Forest_Ambience.mp3"],
}
# Background music, copied as it is: name in the game -> file.
MUSIC = {
    "dark_forest": "GameMusic_ForestTheme_24_0.mp3",
    "lament": "Lament_for_a_Warriors_Soul.mp3",
    "cathedral": "forest_2_0.ogg",
    "exploration": "Exploration_0.mp3",
}
# Single sounds cut out of recordings with many takes: name -> [(file, start, end seconds)].
GRUNTS = "death pain grunts.wav"
GROANS = "female_hurt_grunts_groans_1.wav"
SCREAMS = "screams_0.wav"
CUT = {
    "hurt": [(GRUNTS, 6.9, 7.4), (GRUNTS, 8.3, 9.15), (GRUNTS, 27.55, 28.5), (GRUNTS, 29.8, 30.35),
             (GRUNTS, 38.8, 39.35), (GRUNTS, 42.9, 43.45)],
    "death": [(GRUNTS, 0.45, 1.95), (GRUNTS, 14.4, 16.15), (GRUNTS, 17.4, 18.65), (GRUNTS, 20.35, 21.95)],
    "war_cry": [(GRUNTS, 3.9, 6.15)],
    "hurt_female": [(GROANS, 2.06, 2.66), (GROANS, 3.64, 4.08), (GROANS, 7.78, 8.52), (GROANS, 9.78, 10.1)],
    "death_female": [("female_scream_1.wav", 0.6, 1.4), (SCREAMS, 0.04, 0.9), (SCREAMS, 1.78, 2.6), (SCREAMS, 3.44, 4.3)],
    "arrow_shot": [("English Longbow Shoot.wav", 1.2, 1.6), ("Scythian Recurve Shoot.wav", 0.17, 0.57),
                   ("Scythian Recurve Shoot.wav", 3.22, 3.62)],
    "bolt_shot": [("Crossbow Shoot.wav", 0.27, 0.67), ("Crossbow Shoot.wav", 2.41, 2.81), ("Crossbow Shoot.wav", 2.89, 3.29)],
}


def find(root: pathlib.Path, name: str) -> pathlib.Path:
    for path in root.rglob(name):
        if not path.name.startswith("._"):
            return path
    raise FileNotFoundError(name)


def read_mono(path: pathlib.Path) -> tuple[list[float], int]:
    with wave.open(str(path)) as source:
        channels, width, rate = source.getnchannels(), source.getsampwidth(), source.getframerate()
        data = source.readframes(source.getnframes())
    if width == 2:
        values = array.array("h", data)
        scale = 32768.0
    elif width == 3:
        values = [int.from_bytes(data[i:i + 3], "little", signed=True) for i in range(0, len(data), 3)]
        scale = 8388608.0
    else:
        raise ValueError(f"{path.name}: {width * 8}-bit wav")
    mono = [sum(values[i:i + channels]) / channels / scale for i in range(0, len(values), channels)]
    return mono, rate


def resample(samples: list[float], rate: int) -> list[float]:
    step = rate / RATE
    result = []
    position = 0.0
    while position < len(samples) - 1:
        i = int(position)
        part = position - i
        result.append(samples[i] * (1.0 - part) + samples[i + 1] * part)
        position += step
    return result


def trim(samples: list[float], level: float = 0.01) -> list[float]:
    loud = [i for i, value in enumerate(samples) if abs(value) > level]
    if not loud:
        return samples
    start, end = max(loud[0] - RATE // 200, 0), min(loud[-1] + RATE // 20, len(samples))
    return samples[start:end]


def fade(samples: list[float]) -> list[float]:
    length = min(RATE // 100, len(samples) // 4)
    for i in range(length):
        samples[i] *= i / length
        samples[-1 - i] *= i / length
    return samples


def write(path: pathlib.Path, samples: list[float]) -> None:
    peak = max((abs(value) for value in samples), default=1.0) or 1.0
    gain = min(1.0, 0.98 / peak)
    data = array.array("h", (int(max(-1.0, min(1.0, value * gain)) * 32767) for value in samples))
    with wave.open(str(path), "wb") as target:
        target.setnchannels(1)
        target.setsampwidth(2)
        target.setframerate(RATE)
        target.writeframes(data.tobytes())


def main() -> None:
    root = pathlib.Path(sys.argv[1])
    if OUT.exists():
        for old in OUT.iterdir():
            if old.suffix in (".wav", ".ogg", ".mp3"):
                old.unlink()
    OUT.mkdir(parents=True, exist_ok=True)
    for name, files in COPY.items():
        for number, file in enumerate(files, 1):
            source = find(root, file)
            target = OUT / f"{name}_{number}{source.suffix}" if len(files) > 1 else OUT / f"{name}{source.suffix}"
            if source.suffix == ".wav":
                samples, rate = read_mono(source)
                write(target.with_suffix(".wav"), fade(trim(resample(samples, rate))))
            else:
                shutil.copyfile(source, target)
            print(target.name)
    MUSIC_OUT.mkdir(parents=True, exist_ok=True)
    for name, file in MUSIC.items():
        source = find(root, file)
        shutil.copyfile(source, MUSIC_OUT / f"{name}{source.suffix}")
        print(name + source.suffix)
    recordings = {}
    for name, parts in CUT.items():
        for number, (file, start, end) in enumerate(parts, 1):
            if file not in recordings:
                recordings[file] = read_mono(find(root, file))
            samples, rate = recordings[file]
            piece = resample(samples[int(start * rate):int(end * rate)], rate)
            target = OUT / (f"{name}_{number}.wav" if len(parts) > 1 else f"{name}.wav")
            write(target, fade(trim(piece)))
            print(target.name)


if __name__ == "__main__":
    main()
