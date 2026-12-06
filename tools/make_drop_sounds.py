"""Synthesises the sounds of items falling to the ground into assets/sounds.

Usage: python tools/make_drop_sounds.py

Ordinary drops are short and quiet, each kind of item with its own material
(metal for weapons, a small ring for jewellery, glass for potions; armour keeps
the leather drop from the Kenney pack). A legendary item rings a low bell with
a rising shimmer and a long tail. Mono 16-bit wav at 22050 Hz, written by the
Python standard library and numpy. The sounds are own assets (CC BY-SA 4.0).
"""

import pathlib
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


def metal(variant):
    # A blade on the ground: a dull knock, a muted clink and a smaller bounce.
    total = np.zeros(int(0.55 * RATE))
    base = [820.0, 960.0][variant]
    for at, gain in [(0.0, 1.0), (0.085 + variant * 0.02, 0.35)]:
        t = time(0.45)
        clink = partials(t, base, [1.0, 2.71, 4.93, 7.2], [0.16, 0.08, 0.04, 0.025], [0.5, 0.35, 0.2, 0.1], 0.01)
        knock = thud(t, 0.025, 500.0, 2.0)
        place(total, (lowpass(clink, 3200.0) + knock) * gain, at)
    return reverb(total, 0.12, 0.25)


def jewel(variant):
    # A ring or an amulet: two light taps of a small bell.
    total = np.zeros(int(0.7 * RATE))
    base = [2350.0, 2600.0][variant]
    for at, gain in [(0.0, 1.0), (0.11, 0.45), (0.18, 0.2)]:
        t = time(0.5)
        place(total, partials(t, base, [1.0, 2.32, 4.1], [0.22, 0.09, 0.05], [0.5, 0.25, 0.1], 0.004) * gain, at)
    return reverb(total, 0.18, 0.3)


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
    # A low bell struck once, a deep swell under it and a rising shimmer of
    # small bells above, with a long tail: heard over a fight, not a jingle.
    length = 3.2
    total = np.zeros(int(length * RATE))
    t = time(length)
    bell = partials(t, 146.8, [0.5, 1.0, 1.19, 1.5, 2.0, 2.52, 3.0, 4.07],
            [1.6, 1.4, 0.9, 1.0, 0.8, 0.5, 0.4, 0.25], [0.5, 0.8, 0.35, 0.45, 0.4, 0.25, 0.18, 0.12], 0.002)
    strike = thud(time(0.3), 0.04, 900.0, 3.0)
    swell = np.sin(2 * np.pi * 73.4 * t) * (1 - np.exp(-t / 0.15)) * np.exp(-t / 1.1) * 0.6
    place(total, bell + swell, 0.0)
    place(total, strike, 0.0)
    # D major arpeggio, each note a small bell with a slightly detuned twin.
    for i, note in enumerate([587.3, 740.0, 880.0, 1174.7, 1480.0]):
        tn = time(length - 0.25 - i * 0.07)
        small = partials(tn, note, [1.0, 2.0, 3.01], [0.9, 0.4, 0.2], [0.22, 0.07, 0.03], 0.003)
        small += partials(tn, note * 1.004, [1.0], [0.8], [0.12])
        place(total, small * (0.9 - i * 0.08), 0.25 + i * 0.07)
    return reverb(total, 0.35, 1.2)


for variant in range(2):
    save("drop_metal_%d" % (variant + 1), metal(variant), 0.55)
    save("drop_jewel_%d" % (variant + 1), jewel(variant), 0.45)
    save("drop_glass_%d" % (variant + 1), glass(variant), 0.5)
save("drop_legendary", legendary(), 0.9)
