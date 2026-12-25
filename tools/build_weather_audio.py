"""Regen, Gischt und Donner aus freien Aufnahmen (Quellen: CREDITS.md) nach assets/audio. Aufruf im Projektordner, braucht ffmpeg und numpy: python3 tools/build_weather_audio.py
Fehlende Aufnahmen: hq-Vorschau von freesound.org/s/<Nummer> als .tools/audio/fs_<Nummer>.mp3 ablegen."""
import subprocess, wave
import numpy as np

SR = 44100


def load(n): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f".tools/audio/fs_{n}.mp3", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "f4").astype(float)


def band(x, lo, hi):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt((1 + (lo / f) ** 6) * (1 + (f / hi) ** 6)), len(x))


def save(name, x, rms=None):
    x = x * (10 ** (rms / 20) / np.sqrt(np.mean(x ** 2)) if rms else 0.85 / np.abs(x).max())
    x = np.tanh(x * 1.0) if np.abs(x).max() > 0.95 else x
    with wave.open(f"assets/audio/{name}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).round().astype("<i2").tobytes())
    print(name, "%.1f s" % (len(x) / SR), "Spitze %.2f" % np.abs(x).max())


def steady(x, sec):
    """Gleichmäßigster Abschnitt"""
    n = int(sec * SR); h = SR // 10; e = np.log(np.sqrt(np.add.reduceat(x ** 2, np.arange(0, len(x) - h, h)) / h) + 1e-6); k = n // h
    return x[int(np.argmin([e[i:i + k].std() for i in range(len(e) - k)])) * h:][:n]


def loop(x, fade=0.8):
    """Ende mit gleicher Leistung in den Anfang blenden"""
    k = int(fade * SR); t = np.linspace(0, np.pi / 2, k); head = x[:k] * np.sin(t) + x[-k:] * np.cos(t)
    return np.concatenate([head, x[k:-k]])


save("rain_loop", loop(steady(band(load(624645), 180, 15000), 9.0)), -20)
save("spray_loop", loop(steady(band(load(684097), 260, 14000), 7.0)), -18)
for i, n in enumerate((619717, 375999)):
    x = band(load(n), 25, 14000); h = SR // 20; e = np.add.reduceat(x ** 2, np.arange(0, len(x) - h, h)); at = max(int(np.argmax(e)) * h - int(0.35 * SR), 0); y = x[at:at + int(7.5 * SR)].copy(); k = int(2.5 * SR); y[-k:] *= np.linspace(1, 0, k) ** 1.5; m = int(0.03 * SR); y[:m] *= np.linspace(0, 1, m)
    save(f"thunder_{i + 1}", y)
