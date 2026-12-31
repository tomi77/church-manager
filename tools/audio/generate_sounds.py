#!/usr/bin/env python3
"""Generuje krótkie efekty dźwiękowe gry (spec 23, etap 9c-2).

Uruchomienie z katalogu projektu: python3 tools/audio/generate_sounds.py [KATALOG]
Sama biblioteka standardowa i stałe ziarno: drugie uruchomienie daje te same pliki.
"""

import array
import math
import random
import sys
import wave
from pathlib import Path

RATE = 22050
PEAK = 0.8				# najwyższa próbka po wyrównaniu
FADE_IN = 0.002			# sekundy; chronią przed trzaskiem
FADE_OUT = 0.03
DEFAULT_DIR = Path(__file__).resolve().parents[2] / "assets" / "audio"

# Głośność (RMS najgłośniejszych 50 ms); kliknięcie jest cichsze, bo pada najczęściej.
LOUDNESS = 0.2
CLICK_LOUDNESS = 0.08

NOTES = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def pitch(name):
	"""Częstotliwość nuty, np. "A4" = 440 Hz, "Eb4"."""
	semitone = NOTES[name[0]] - (1 if "b" in name else 0) + 12 * (int(name[-1]) - 4)
	return 440.0 * 2 ** (semitone / 12)


def silence(seconds):
	return [0.0] * int(RATE * seconds)


def add(track, start, sound, gain=1.0):
	offset = int(RATE * start)
	for i, value in enumerate(sound):
		if offset + i < len(track):
			track[offset + i] += value * gain


def tone(freq, seconds, partials, decay, attack=0.004, end_freq=None):
	"""Suma składowych (krotność, siła, szybkość gaśnięcia) z miękkim początkiem."""
	out = []
	phases = [0.0] * len(partials)
	count = int(RATE * seconds)
	for i in range(count):
		t = i / RATE
		f = freq if end_freq is None else freq * (end_freq / freq) ** (i / count)
		value = 0.0
		for n, (ratio, level, speed) in enumerate(partials):
			if f * ratio < RATE / 2:
				phases[n] += 2 * math.pi * f * ratio / RATE
				value += level * math.sin(phases[n]) * math.exp(-t * decay * speed)
		out.append(value * min(1.0, t / attack))
	return out


def bell(freq, seconds, decay=3.0):
	return tone(freq, seconds, [(0.5, 0.3, 0.6), (1, 1.0, 1), (2.0, 0.5, 1.6), (2.76, 0.35, 2.4), (5.4, 0.12, 5)], decay)


def horn(freq, seconds):
	"""Dęty: narasta, trwa i cichnie."""
	count = int(RATE * seconds)
	out = []
	for i in range(count):
		t = i / RATE
		envelope = min(1.0, t / 0.06) * min(1.0, (seconds - t) / 0.12)
		phase = 2 * math.pi * freq * t + 0.005 * freq / 5 * math.sin(2 * math.pi * 5 * t)
		value = sum(math.sin(phase * k) / k ** 1.5 for k in range(1, 8))
		out.append(value * envelope)
	return out


def drum(freq, seconds, rng):
	# Wyższe składowe słychać także w głośnikach laptopa, które nie grają basu.
	body = tone(freq * 1.8, seconds, [(1, 1.0, 1), (2.3, 0.5, 1.4), (3.6, 0.3, 2)], 9.0, 0.002, freq)
	skin = noise(0.04, 1500, 60.0, rng)
	add(body, 0, skin, 0.4)
	return body


def noise(seconds, cutoff, decay, rng, attack=0.002):
	"""Szum po prostym filtrze dolnoprzepustowym."""
	k = 1 - math.exp(-2 * math.pi * cutoff / RATE)
	low = 0.0
	out = []
	for i in range(int(RATE * seconds)):
		t = i / RATE
		low += k * (rng.uniform(-1, 1) - low)
		out.append(low * math.exp(-t * decay) * min(1.0, t / attack))
	return out


def click(rng):
	track = silence(0.07)
	add(track, 0, tone(950, 0.07, [(1, 1.0, 1), (2.3, 0.3, 2)], 70, 0.001))
	add(track, 0, noise(0.02, 4000, 200, rng, 0.0005), 0.3)
	return track


def turn_end(rng):
	track = silence(0.9)
	add(track, 0, bell(pitch("G4"), 0.9, 5))
	add(track, 0.12, bell(pitch("D5"), 0.78, 5), 0.7)
	return track


def war(rng):
	track = silence(1.7)
	for start in (0.0, 0.22, 0.44):
		add(track, start, drum(70, 0.4, rng), 0.9)
	add(track, 0.5, horn(pitch("D3"), 1.15), 0.45)
	add(track, 0.5, horn(pitch("A3"), 1.15), 0.35)
	return track


def battle_won(rng):
	track = silence(1.3)
	add(track, 0, noise(0.12, 6000, 30, rng), 0.5)
	for start, note, length in ((0.05, "G3", 0.2), (0.22, "C4", 0.2), (0.39, "E4", 0.85)):
		add(track, start, horn(pitch(note), length), 0.6)
	add(track, 0.39, horn(pitch("C4"), 0.85), 0.35)
	return track


def battle_lost(rng):
	track = silence(1.3)
	add(track, 0, noise(0.12, 6000, 30, rng), 0.5)
	for start, note, length in ((0.05, "E3", 0.3), (0.32, "Eb3", 0.3), (0.59, "C3", 0.65)):
		add(track, start, horn(pitch(note), length), 0.6)
	add(track, 0.59, drum(55, 0.6, rng), 0.7)
	return track


def conversion(rng):
	track = silence(1.7)
	for start, note in ((0.0, "C5"), (0.14, "E5"), (0.28, "G5"), (0.42, "C5")):
		add(track, start, bell(pitch(note), 1.25, 3), 0.6)
	return track


def disaster(rng):
	track = silence(1.8)
	add(track, 0, noise(1.8, 450, 1.6, rng, 0.12), 3.0)
	add(track, 0.05, tone(65, 1.6, [(1, 1.0, 1), (2, 0.6, 1), (3.1, 0.5, 1.2), (4.7, 0.3, 1.5)], 1.8, 0.1, 38), 0.8)
	add(track, 0.1, drum(45, 0.7, rng), 0.8)
	add(track, 0.55, drum(40, 0.7, rng), 0.6)
	return track


def victory(rng):
	track = silence(2.8)
	for start, note, length in ((0, "C4", 0.22), (0.2, "C4", 0.22), (0.4, "G4", 0.4), (0.78, "E4", 0.4)):
		add(track, start, horn(pitch(note), length), 0.6)
	for note in ("C4", "E4", "G4", "C5"):
		add(track, 1.16, horn(pitch(note), 1.4), 0.35)
	add(track, 1.16, bell(pitch("C5"), 1.6, 2), 0.5)
	return track


def defeat(rng):
	track = silence(2.8)
	for start, note, length in ((0, "A3", 0.55), (0.5, "F3", 0.55), (1.0, "D3", 1.5)):
		add(track, start, horn(pitch(note), length), 0.55)
	add(track, 1.0, horn(pitch("F3"), 1.5), 0.3)
	add(track, 1.0, bell(pitch("D3"), 1.7, 1.8), 0.7)
	return track


SOUNDS = {
	"click": click, "turn_end": turn_end, "war": war, "battle_won": battle_won, "battle_lost": battle_lost,
	"conversion": conversion, "disaster": disaster, "victory": victory, "defeat": defeat,
}


def loudest_rms(track):
	window = min(len(track), int(RATE * 0.05))
	return max(math.sqrt(sum(v * v for v in track[i:i + window]) / window)
			for i in range(0, len(track) - window + 1, max(1, window // 2)))


def master(track, loudness):
	mean = sum(track) / len(track)
	track = [v - mean for v in track]
	fade_in, fade_out = int(RATE * FADE_IN), int(RATE * min(FADE_OUT, len(track) / RATE / 3))
	for i in range(fade_in):
		track[i] *= i / fade_in
	for i in range(fade_out):
		track[-1 - i] *= i / fade_out
	gain = loudness / loudest_rms(track)
	gain = min(gain, PEAK / max(abs(v) for v in track))
	return [v * gain for v in track]


def save(path, track):
	samples = array.array("h", (int(round(v * 32767)) for v in track))
	if sys.byteorder == "big":
		samples.byteswap()
	with wave.open(str(path), "wb") as file:
		file.setnchannels(1)
		file.setsampwidth(2)
		file.setframerate(RATE)
		file.writeframes(samples.tobytes())


def main():
	target = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_DIR
	target.mkdir(parents=True, exist_ok=True)
	for name, build in SOUNDS.items():
		track = master(build(random.Random(name)), CLICK_LOUDNESS if name == "click" else LOUDNESS)
		save(target / (name + ".wav"), track)
		print("%-12s %.2f s  szczyt %.2f  głośność %.3f" % (
			name, len(track) / RATE, max(abs(v) for v in track), loudest_rms(track)))


if __name__ == "__main__":
	main()
