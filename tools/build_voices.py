"""Vorläufige Stimmen und Geräusche der Story.
Aufruf (Projektordner):  python tools/build_voices.py <ordner mit thorsten-low und kerstin-low> [kennung ...]
Braucht piper-tts, numpy, scipy, soundfile. Stimmen: https://github.com/rhasspy/piper/releases/tag/v0.0.2, beide aus CC0-Aufnahmen (Thorsten-Voice, dataset-voice-kerstin).
Ergebnis: assets/audio/story/<kennung>.ogg, dazu Kartmotor, Klopfen, Atem, Rauschen, Grillen und das Lied."""
import json, os, sys, unicodedata
import numpy as np, soundfile as sf
from scipy import signal
from piper import PiperVoice, SynthesisConfig

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/audio/story"); SR = 32000
WHO = {  # Modell, Tonhöhe in Halbtönen, Sprechdauer, Funk
    "Rolf": ("thorsten-low", -3.2, 1.22, 0), "Elias": ("thorsten-low", 0.6, 1.02, 1), "Jojo": ("kerstin-low", 4.6, 0.98, 0), "Mila": ("kerstin-low", 2.2, 0.95, 0), "Ruth": ("kerstin-low", -2.4, 1.10, 0)}
rng = np.random.default_rng(3)


def norm(a, peak=.82): return a / max(np.abs(a).max(), 1e-6) * peak
def band(a, lo, hi, o=3): return signal.sosfilt(signal.butter(o, [lo, hi], 'band', fs=SR, output='sos'), a)
def save(n, a, q=None): sf.write(os.path.join(OUT, n + ".ogg"), a.astype('f'), SR, format="OGG", subtype="VORBIS")
def wav(n, a): sf.write(os.path.join(OUT, n + ".wav"), a.astype('f'), SR, subtype="PCM_16")


def speak(v, ph, cfg):
    """Piper zerlegt ç in zwei Zeichen, das Modell kennt nur eines: ohne das Zusammensetzen fehlt jedes „ich“"""
    q = list(unicodedata.normalize('NFC', ''.join(ph))); miss = [c for c in q if c not in v.config.phoneme_id_map]; assert not miss, miss
    a = v.phoneme_ids_to_audio(v.phonemes_to_ids(q), cfg); a = a[0] if isinstance(a, tuple) else a; return norm(np.asarray(a, 'f'), .9)


def voices(folder, only):
    made = {}
    for k in ("kapitel1",):
        for key, (who, text) in json.load(open(os.path.join(ROOT, f"data/story/{k}.json")))["saetze"].items():
            if only and key not in only: continue
            m, semi, slow, radio = WHO[who]
            if m not in made: made[m] = PiperVoice.load(os.path.join(folder, m, f"de-{m}.onnx"))
            f = 2 ** (semi / 12); v = made[m]; parts = [speak(v, q, SynthesisConfig(length_scale=slow * f, noise_scale=.70, noise_w_scale=.85)) for q in v.phonemize(text)]; rate = made[m].config.sample_rate
            gap = np.zeros(int(rate * f * (.34 if who == "Rolf" else .20)), 'f'); a = np.concatenate([q for p in parts for q in (p, gap)])      # Tonhöhe über die Abspielrate, Dauer vorher ausgeglichen
            n = int(len(a) * SR / (rate * f)); a = signal.resample(a, n); a = signal.sosfilt(signal.butter(2, 85, 'high', fs=SR, output='sos'), a)
            env = np.sqrt(signal.fftconvolve(a ** 2, np.hanning(1600) / 800, 'same').clip(1e-9)); a = a * (np.maximum(env, .02) / .1) ** -.35      # Lautheit angleichen
            if radio: a = np.tanh(band(a, 420, 2900) * 4) * .5 + band(rng.normal(size=len(a)), 600, 4000) * .02
            save(key, norm(a)); print(key, round(len(a) / SR, 1), "s", who)


def loop(a, x=1600): f = np.linspace(0, 1, x); a = a.copy(); a[:x] = a[:x] * np.sqrt(f) + a[-x:] * np.sqrt(1 - f); return a[:-x]


def engine():
    """Einzylinder-Viertakter bei 3000 Umdrehungen: 25 Zündungen je Sekunde, jede etwas anders, durch Auspuff und Blech gefärbt"""
    for name, soft in (("kart_last", 0), ("kart_leer", 1)):
        T = 2.4; n = int(T * SR); a = np.zeros(n + SR); per = SR / 25
        for k in range(int(T * 25)):
            at = int(k * per + rng.normal(0, 14)) % n; amp = 1 + rng.normal(0, .09 if not soft else .22); L = 1500; t = np.arange(L) / SR
            p = amp * (np.exp(-t * (210 if not soft else 330)) * np.sin(2 * np.pi * (112 + 130 * np.exp(-t * 90)) * t) + (.55 if not soft else .16) * np.exp(-t * 520) * rng.normal(size=L)); a[at:at + L] += p
            q = int(at + per * .5); a[q:q + 500] += .13 * amp * np.exp(-np.arange(500) / 70) * rng.normal(size=500)      # Ansaugen, Ventile
        a[:SR] += a[n:]; a = a[:n]; w = np.tile(a, 3); y = w * .5
        for f0, b, g in ((168, 60, 1.0), (420, 110, .75), (910, 220, .5 if not soft else .2), (1900, 600, .34 if not soft else .1)): y += g * signal.sosfilt(signal.butter(2, [f0 - b / 2, f0 + b / 2], 'band', fs=SR, output='sos'), w) * 2.4
        y = np.tanh(y * (1.5 if not soft else 1.0)); wav(name, norm(y[n:2 * n], .7))


def effects():
    t = np.arange(int(.5 * SR)) / SR; k = lambda: np.sin(2 * np.pi * 210 * t) * np.exp(-t * 55) + .5 * np.sin(2 * np.pi * 540 * t) * np.exp(-t * 95) + .35 * rng.normal(size=len(t)) * np.exp(-t * 260); a = np.zeros(int(.95 * SR)); a[:len(t)] += k(); a[int(.30 * SR):int(.30 * SR) + len(t)] += k() * .9; save("klopfen", norm(a, .75))
    n = int(6 * SR); t = np.arange(n) / SR; ph = (t % 3) / 3; e = np.where(ph < .42, np.sin(np.pi * np.minimum(ph / .42, 1)).clip(0) ** 1.5 * .7, np.where(ph > .5, np.sin(np.pi * (ph - .5) / .5).clip(0) ** 1.3, 0)); w = rng.normal(size=n); save("atem", norm(band(w, 350, 1500) * e * (ph < .45) + band(w, 220, 900) * e * (ph >= .45), .5))
    n = int(3 * SR); save("rauschen", loop(norm(band(rng.normal(size=n), 700, 3600) * (.7 + .3 * np.abs(signal.sosfilt(signal.butter(1, 4, fs=SR, output='sos'), rng.normal(size=n))) * 20), .30)))
    n = int(12 * SR); t = np.arange(n) / SR; a = band(rng.normal(size=n), 180, 700) * .05 * (1 + .5 * np.sin(2 * np.pi * t / 6))      # Sommerabend: Blätter, Grillen, ferne Vögel
    for f, r, g, o in ((4300, 21, .05, 0), (4720, 24, .035, .4), (3950, 18, .03, .7)): a += g * np.sin(2 * np.pi * f * t) * np.clip(np.sin(2 * np.pi * r * t), 0, 1) ** 2 * (signal.square(2 * np.pi * (t / 1.5 + o), .62) > 0)
    for _ in range(9):
        at = rng.uniform(.3, 10.5); f = rng.uniform(2300, 3400)
        for q in range(rng.integers(2, 6)): L = int(.09 * SR); u = np.arange(L) / SR; i = int((at + q * .14) * SR); s = np.sin(2 * np.pi * (f + 700 * np.sin(u * 60 + q)) * u) * np.hanning(L) * rng.uniform(.02, .06); a[i:i + L] += s[:max(0, len(a) - i)]
    save("abend", loop(norm(a, .5), 9000))
    n = int(8 * SR); t = np.arange(n) / SR; a = band(rng.normal(size=n), 300, 1900) * .25      # Zuschauer
    for _ in range(90): at = rng.uniform(0, 7); L = int(rng.uniform(.3, .9) * SR); i = int(at * SR); u = np.arange(L) / SR; f = rng.uniform(170, 420); s = signal.sawtooth(2 * np.pi * (f + 30 * np.sin(u * 5)) * u); a[i:i + L] += (band(s, 500, 1700) * np.hanning(L) * .22)[:n - i]
    save("menge", loop(norm(a, .5), 9000))


def note(f, dur, vel):
    """Filzklavier: abklingende Teiltöne, leicht verstimmt, weicher Anschlag"""
    t = np.arange(int((dur + 2.2) * SR)) / SR; a = np.zeros(len(t))
    for k in range(1, 9): fk = f * k * np.sqrt(1 + 4e-4 * k * k); a += sum(np.sin(2 * np.pi * fk * d * t + k) for d in (.9994, 1.0005)) * np.exp(-t * (1.0 + .55 * k) * (f / 260) ** .4) / k ** 1.75 * vel ** (1 + .12 * k)
    a *= 1 - np.exp(-t * 260); a += band(rng.normal(size=len(t)), 200, 900) * np.exp(-t * 60) * .03 * vel; return a * np.clip((dur + 2.2 - t) / 1.2, 0, 1)


def song():
    """Das Lied, das Elias summt: schlichte Melodie in D-Dur über fallendem Bass, 72 Schläge je Minute"""
    B = 60 / 72; hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    mel = [(0, 74, 1.5), (1.5, 73, .5), (2, 69, 2), (4, 71, 1.5), (5.5, 69, .5), (6, 66, 2), (8, 67, 1), (9, 69, 1), (10, 71, 1), (11, 74, 1), (12, 73, 1.5), (13.5, 71, .5), (14, 69, 2), (16, 74, 1.5), (17.5, 76, .5), (18, 78, 2), (20, 76, 1.5), (21.5, 74, .5), (22, 71, 2), (24, 69, 1), (25, 71, 1), (26, 73, 1), (27, 69, 1), (28, 74, 4)]
    bass = [(0, 50, (57, 66)), (4, 49, (57, 64)), (8, 47, (55, 62)), (12, 45, (57, 61)), (16, 47, (54, 62)), (20, 43, (55, 59)), (24, 45, (55, 61)), (28, 38, (57, 66))]
    a = np.zeros(int((32 * B + 5) * SR))
    def put(at, m, d, v): s = note(hz(m), d * B, v); i = int((at * B + abs(rng.normal(0, .012))) * SR); a[i:i + len(s)] += s[:len(a) - i]
    for at, m, d in mel: put(at, m, d, .62 + .1 * (at % 4 == 0))
    for at, m, up in bass:
        put(at, m, 3.6, .5)
        for k, q in enumerate((*up, up[0], *up[::-1], up[0], up[1])): put(at + .5 + k * .5, q, .6, .24)
    ir = rng.normal(size=int(2.4 * SR)) * np.exp(-np.arange(int(2.4 * SR)) / SR * 2.6); ir = signal.sosfilt(signal.butter(2, 3200, fs=SR, output='sos'), ir); wet = signal.fftconvolve(a, ir)[:len(a)]; save("lied", norm(a / np.abs(a).max() + .28 * wet / np.abs(wet).max(), .7))


os.makedirs(OUT, exist_ok=True); only = sys.argv[2:]; voices(sys.argv[1], only)
if not only: engine(); effects(); song()
