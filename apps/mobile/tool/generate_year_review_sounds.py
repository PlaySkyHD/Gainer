#!/usr/bin/env python3
"""Erzeugt die Sounds des Jahresrückblicks als WAV (16 Bit, 44,1 kHz, mono).

Braucht NumPy. Der Startwert des Rauschens ist fest: gleicher Aufruf, gleiche
Dateien. Die Reihenfolge in `main` bestimmt das Rauschen und bleibt deshalb.
Aufruf: python3 tool/generate_year_review_sounds.py [zielordner]
"""

import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100
IMPACT_AT = 0.9  # So lange zählt die Karte hoch (yearVolumeCountDuration).
TARGET = Path(__file__).resolve().parent.parent / "assets/sounds/year_review"

rng = np.random.default_rng(26)


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def band(signal, low, high):
    """Weicher Bandpass über das Spektrum."""
    spectrum = np.fft.rfft(signal)
    freqs = np.fft.rfftfreq(len(signal), 1 / RATE)
    gain = (1 + (low / np.maximum(freqs, 1)) ** 4) * (1 + (freqs / high) ** 4)
    return np.fft.irfft(spectrum / gain, len(signal))


def noise(count, low, high):
    return band(rng.standard_normal(count), low, high)


def add(track, sound, start, level=1.0):
    first = int(start * RATE)
    count = min(len(sound), len(track) - first)
    track[first : first + count] += level * sound[:count]


def with_room(signal, wet, seconds):
    """Kurzer Hall aus abklingendem Rauschen."""
    t = times(seconds)
    response = noise(len(t), 250, 5000) * np.exp(-t * 6 / seconds)
    response /= np.sqrt((response**2).sum())
    size = len(signal) + len(response)
    tail = np.fft.irfft(np.fft.rfft(signal, size) * np.fft.rfft(response, size), size)
    return np.pad(signal, (0, len(response))) + wet * tail


def finish(signal, peak, seconds):
    """Kürzt, blendet gegen Knackser ein und aus und setzt den Pegel."""
    out = signal[: int(seconds * RATE)].copy()
    fade_out = int(min(0.25, seconds * 0.25) * RATE)
    out[-fade_out:] *= np.cos(np.linspace(0, np.pi / 2, fade_out)) ** 2
    fade_in = int(0.002 * RATE)
    out[:fade_in] *= np.linspace(0, 1, fade_in)
    return out * peak / np.abs(out).max()


def bell(freq, seconds):
    t = times(seconds)
    partials = ((1, 1, 3.5), (2, 0.35, 5), (3.01, 0.15, 8), (5.4, 0.06, 16))
    tone = sum(level * np.sin(2 * np.pi * freq * factor * t) * np.exp(-t * decay) for factor, level, decay in partials)
    return tone * (1 - np.exp(-t * 400))


def thud():
    """Dumpfer Aufprall; die Obertöne tragen ihn über iPhone-Lautsprecher."""
    t = times(0.6)
    freq = 62 + 110 * np.exp(-t * 28)
    out = np.tanh(2.2 * np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.exp(-t * 9))
    out += 0.5 * noise(len(t), 150, 1100) * np.exp(-t * 45)
    for metal, level in ((523, 0.10), (1187, 0.07), (1893, 0.04)):
        out += level * np.sin(2 * np.pi * metal * t) * np.exp(-t * 14)
    return with_room(out, 0.12, 0.4)


def count():
    """Ticken, das langsamer wird, dann der Aufprall."""
    out = np.zeros(int(1.9 * RATE))
    t = times(0.03)
    ticks = 22
    for i in range(ticks):
        tick = np.sin(2 * np.pi * (1300 + 22 * i) * t) + 0.4 * noise(len(t), 2000, 6000)
        add(out, tick * np.exp(-t * 220), IMPACT_AT * (i / ticks) ** 1.5, 0.16 + 0.10 * i / ticks)
    add(out, thud(), IMPACT_AT)
    return finish(out, 0.8, 1.75)


def chord():
    out = np.zeros(int(1.6 * RATE))
    for i, freq in enumerate((523.25, 659.25, 783.99, 1174.66)):
        add(out, bell(freq, 1.6), 0.045 * i, 0.8 - 0.1 * i)
    return finish(with_room(out, 0.3, 0.9), 0.5, 1.6)


def finale():
    out = np.zeros(int(2.4 * RATE))
    final_at = 0.56
    for i, freq in enumerate((392, 523.25, 659.25, 783.99)):
        add(out, bell(freq, 1.2), 0.13 * i, 0.55)
    for freq, level in ((261.63, 0.7), (523.25, 0.6), (659.25, 0.5), (783.99, 0.5), (1046.5, 0.6), (1318.5, 0.25)):
        add(out, bell(freq, 1.8), final_at, level)
    t = times(1.7)
    pad = sum(np.sin(2 * np.pi * freq * detune * t) for freq in (261.63, 392, 523.25) for detune in (0.998, 1.002))
    add(out, pad * np.minimum(t / 0.12, 1) * np.exp(-t * 2.2), final_at, 0.14)
    add(out, thud(), final_at, 0.45)
    return finish(with_room(out, 0.3, 1.3), 0.65, 2.6)


def step():
    """Plopp: weicher, runder Ton, der kurz ansteigt."""
    t = times(0.22)
    freq = 330 + 260 * (1 - np.exp(-t * 45))
    tone = np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.exp(-t * 24) * (1 - np.exp(-t * 500))
    return finish(with_room(tone, 0.12, 0.3), 0.3, 0.35)


def save(folder, name, signal):
    with wave.open(str(folder / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((signal * 32767).astype("<i2").tobytes())


def main():
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else TARGET
    folder.mkdir(parents=True, exist_ok=True)
    rng.standard_normal(int(RATE * 0.5))  # Verworfener Entwurf, hält das Rauschen gleich.
    counted = count()
    save(folder, "count", counted)
    save(folder, "impact", counted[int(IMPACT_AT * RATE) :])
    save(folder, "chord", chord())
    save(folder, "finale", finale())
    rng.standard_normal(int(RATE * 0.22))  # Wie oben.
    save(folder, "step", step())


if __name__ == "__main__":
    main()
