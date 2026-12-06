"""Makes the sounds of items falling to the ground in assets/sounds.

Usage: python tools/make_drop_sounds.py <folder with the decoded recordings>

The folder holds these CC0 recordings, decoded from ogg to wav first with
tools/ogg_to_wav.gd (see ASSETS.md):
  1484.wav, 1110.wav  "Gong, strong #2" and "Tibetan Bowl Struck #1",
                      BigSoundBank (Joseph Sardin)
  metal_hit_01.wav, metal_hit_03.wav, metal_sheet_05.wav, keys_02.wav,
  keys_03.wav         "100 CC0 metal and wood SFX", rubberduck, OpenGameArt

Ordinary drops are short and quiet, each kind of item with its own material:
dull metal for weapons, a jingle of a small chain for jewellery, synthesised
thick glass for potions (armour keeps the leather drop of the Kenney pack). A
legendary item strikes a gong a fourth lower than recorded, over a deep thump,
with the singing bowl an octave lower as a faint shimmer: one solid, heavy
sound like a loot filter alert, not a jingle, under two seconds. Mono 16-bit wav at 22050 Hz,
written with the Python standard library and numpy.
"""

import pathlib
import sys
import wave

import numpy as np

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 22050
RNG = np.random.default_rng(7)


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def lowpass(signal, cutoff):
    # One pole, run twice for a softer slope.
    alpha = 1.0 - np.exp(-2.0 * np.pi * cutoff / RATE)
    for _ in range(2):
        out = np.empty_like(signal)
        value = 0.0
        for i, sample in enumerate(signal):
            value += alpha * (sample - value)
            out[i] = value
        signal = out
    return signal


def partials(t, base, ratios, decays, gains, detune=0.0):
    sound = np.zeros_like(t)
    for ratio, decay, gain in zip(ratios, decays, gains):
        frequency = base * ratio * (1.0 + RNG.uniform(-detune, detune))
        sound += gain * np.sin(2 * np.pi * frequency * t + RNG.uniform(0, 2 * np.pi)) * np.exp(-t / decay)
    return sound


def thud(t, length, cutoff, gain):
    noise = RNG.standard_normal(len(t)) * np.exp(-t / length)
    return lowpass(noise, cutoff) * gain


def place(total, sound, at):
    sound = fade_out(sound.copy(), 0.1)
    start = int(at * RATE)
    end = min(len(total), start + len(sound))
    total[start:end] += sound[:end - start]


def reverb(signal, mix, seconds):
    # Schroeder: parallel combs, then two all-pass filters. The dry sound
    # fades out first: a cut tail clicks.
    signal = fade_out(signal.copy(), 0.15)
    wet = np.zeros(len(signal) + int(seconds * RATE))
    dry = np.concatenate([signal, np.zeros(len(wet) - len(signal))])
    for delay_ms, feedback in [(29.7, 0.80), (37.1, 0.78), (41.1, 0.76), (43.7, 0.74)]:
        delay = int(delay_ms / 1000 * RATE)
        comb = dry.copy()
        for start in range(delay, len(comb), delay):
            end = min(start + delay, len(comb))
            comb[start:end] += feedback * comb[start - delay:end - delay]
        wet += comb * 0.25
    for delay_ms, gain in [(5.0, 0.7), (1.7, 0.7)]:
        delay = int(delay_ms / 1000 * RATE)
        out = np.zeros_like(wet)
        for i in range(len(wet)):
            back = out[i - delay] if i >= delay else 0.0
            ahead = wet[i - delay] if i >= delay else 0.0
            out[i] = -gain * wet[i] + ahead + gain * back
        wet = out
    return dry * (1.0 - mix) + wet * mix


def fade_out(signal, seconds):
    count = min(len(signal), int(seconds * RATE))
    signal[-count:] *= np.linspace(1.0, 0.0, count) ** 2
    return signal


def save(name, signal, peak):
    signal = fade_out(signal, 0.05)
    signal = signal / np.abs(signal).max() * peak
    data = (np.clip(signal, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(str(OUT / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data)
    print(name, "%.2f s" % (len(signal) / RATE))


def load(name, pitch=1.0):
    """A recording as floats at RATE, started at its first loud sample and
    played `pitch` times faster (below 1: lower and longer)."""
    with wave.open(str(SOURCE / (name + ".wav"))) as file:
        rate = file.getframerate()
        data = np.frombuffer(file.readframes(file.getnframes()), "<i2").astype(float) / 32768.0
        if file.getnchannels() == 2:
            data = data.reshape(-1, 2).mean(1)
    data = data[np.argmax(np.abs(data) > np.abs(data).max() * 0.05):]
    # Low-pass before taking fewer samples, so nothing folds back as noise.
    data = lowpass(data, RATE * 0.45 * min(1.0, pitch))
    step = rate / RATE * pitch
    return np.interp(np.arange(0, len(data) - 1, step), np.arange(len(data)), data)


def recorded(name, cutoff, length):
    # Muffled and short: heard, but under the fight.
    sound = lowpass(load(name), cutoff)[:int(length * RATE)]
    return fade_out(sound, length * 0.4)


def glass(variant):
    # A potion: a short clink of thick glass with a dull knock.
    total = np.zeros(int(0.45 * RATE))
    base = [1650.0, 1900.0][variant]
    for at, gain in [(0.0, 1.0), (0.07, 0.3)]:
        t = time(0.35)
        tone = partials(t, base, [1.0, 1.58, 2.9, 4.4], [0.09, 0.06, 0.035, 0.02], [0.45, 0.3, 0.2, 0.1], 0.01)
        place(total, tone * gain + thud(t, 0.02, 700.0, 1.2) * gain, at)
    return reverb(total, 0.12, 0.2)


def legendary():
    # Under two seconds with the tail (the author: longer drags on).
    length = 1.4
    total = np.zeros(int(length * RATE))
    gong = load("1484", 0.75)[:len(total)]
    total[:len(gong)] += fade_out(gong, 1.0)
    bowl = load("1110", 0.5)[:len(total)]
    total[:len(bowl)] += fade_out(bowl, 1.1) * 0.25 * np.abs(gong).max() / np.abs(bowl).max()
    t = time(length)
    # The deep thump of something heavy landing, under the strike.
    boom = np.sin(2 * np.pi * (48.0 * t + 14.0 * (1 - np.exp(-t / 0.08)) * 0.08)) * np.exp(-t / 0.3)
    total += boom * (1 - np.exp(-t / 0.004)) * np.abs(gong).max() * 0.9
    place(total, thud(time(0.25), 0.03, 400.0, 1.0) * np.abs(gong).max() * 2.0, 0.0)
    return reverb(total, 0.2, 0.35)


if len(sys.argv) < 2:
    sys.exit(__doc__)
SOURCE = pathlib.Path(sys.argv[1])
for index, name in enumerate(["metal_hit_01", "metal_hit_03", "metal_sheet_05"]):
    save("drop_metal_%d" % (index + 1), recorded(name, 3500.0, 0.45), 0.6)
for index, name in enumerate(["keys_02", "keys_03"]):
    save("drop_jewel_%d" % (index + 1), recorded(name, 6000.0, 0.45), 0.5)
for variant in range(2):
    save("drop_glass_%d" % (variant + 1), glass(variant), 0.5)
save("drop_legendary", legendary(), 0.95)
