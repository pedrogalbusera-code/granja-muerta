#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
audio_demo.py — Renderiza OFFLINE una "ronda" de ejemplo para poder ESCUCHAR el
audio sin abrir el juego. NO es el motor: es un mixdown que imita sus reglas
(data/audio.json) lo suficiente para juzgar como suena todo junto:
  - dispara varias armas a su cadencia,
  - pops de muerte con escalera de pitch por racha + multi-kill "gordo",
  - monedas / gemas XP, un level-up, dano al jugador, inicio de ronda,
  - aplica la mezcla por categoria (base_db), pitch jitter por disparo y
    un limitador suave global.
Sale un WAV/OGG estereo. Con ffmpeg showwaves se arma un video corto (ver abajo).

Uso:  python tools/audio_demo.py [salida.wav] [segundos]
"""
import os, sys, json, subprocess, tempfile
import numpy as np
from scipy.io import wavfile

SR = 44100
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(HERE, "assets", "audio")
CFG = json.load(open(os.path.join(HERE, "data", "audio.json"), encoding="utf-8"))
RNG = np.random.default_rng(7)

def db(x):
    return 10.0 ** (x / 20.0)

def load(rel):
    p = os.path.join(AUDIO, rel)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False); tmp.close()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), tmp.name], check=True)
    _, d = wavfile.read(tmp.name); os.unlink(tmp.name)
    return d.astype(np.float64) / 32768.0

def resample(x, ratio):
    """pitch_scale: reproduce mas rapido/lento (como AudioStreamPlayer.pitch_scale)."""
    if abs(ratio - 1.0) < 1e-3:
        return x
    n = max(1, int(len(x) / ratio))
    idx = np.clip(np.arange(n) * ratio, 0, len(x) - 1)
    lo = np.floor(idx).astype(int); fr = idx - lo
    hi = np.clip(lo + 1, 0, len(x) - 1)
    return x[lo] * (1 - fr) + x[hi] * fr

class Mix:
    def __init__(self, dur):
        self.buf = np.zeros((int(SR * dur), 2))
        self.cache = {}
    def get(self, rel):
        if rel not in self.cache:
            self.cache[rel] = load(rel)
        return self.cache[rel]
    def play(self, rel, t, gain_db=0.0, pitch=1.0, pan=0.0):
        x = resample(self.get(rel), pitch) * db(gain_db)
        i = int(SR * t)
        j = min(len(self.buf), i + len(x))
        if j <= i:
            return
        seg = x[:j - i]
        pan = float(np.clip(pan, -1, 1))                  # pan de potencia constante
        l = np.sqrt(0.5 * (1 - pan)); r = np.sqrt(0.5 * (1 + pan))
        self.buf[i:j, 0] += seg * l
        self.buf[i:j, 1] += seg * r

def cat_db(cat):
    return float(CFG["categories"].get(cat, {}).get("base_db", -6.0))

def fam(name):
    return CFG["families"][name]

def ev(name):
    return CFG["events"][name]

def pj(rng2):
    return RNG.uniform(rng2[0], rng2[1])

def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "gm_round.wav")
    dur = float(sys.argv[2]) if len(sys.argv) > 2 else 26.0
    m = Mix(dur)
    wdb = cat_db("weapon"); pop = cat_db("zombie_pop")

    # --- inicio de ronda ---
    m.play(ev("wave_start")["files"][0], 0.15, cat_db("alert"), 1.0, 0.0)

    # --- guion de la ronda: 3 tramos con armas distintas para oir el caracter ---
    # tramo 1 (2-9s): pistola seca + melee ligero, horda creciente
    # tramo 2 (9-17s): rifle semiauto + escopeta, mas kills (racha)
    # tramo 3 (17-25s): subfusil rapido + francotirador puntual, multi-kills
    def weapon_stream(name, t0, t1, period, pan=0.0, jitter=0.4):
        f = fam(name); files = f["files"]; t = t0
        while t < t1:
            m.play(files[RNG.integers(len(files))], t, wdb + RNG.uniform(-1, 0), pj(f["pitch"]), pan)
            t += period * (1 + jitter * RNG.uniform(-1, 1))

    weapon_stream("pistola", 2.0, 9.0, 0.34, pan=-0.3)
    weapon_stream("melee_ligero", 3.0, 9.5, 0.42, pan=0.3)
    weapon_stream("rifle_semiauto", 9.0, 17.0, 0.20, pan=-0.2)
    weapon_stream("escopeta", 9.5, 17.0, 0.9, pan=0.35)
    weapon_stream("subfusil", 17.0, 24.5, 0.09, pan=0.1)
    weapon_stream("francotirador", 17.5, 24.5, 1.3, pan=-0.35)

    # --- pops de muerte con escalera de pitch por racha + multi-kills ---
    deaths = ev("muerte"); gorda = ev("muerte_gorda")
    R = CFG["rules"]
    t = 2.6; ladder = 0.0; last = -10.0
    while t < 25.0:
        # racha: kills seguidos suben el pitch; se resetea si pasa >1s
        if t - last > R["pop_ladder_reset_ms"] / 1000.0:
            ladder = 0.0
        gap = RNG.uniform(0.08, 0.5) if t < 17 else RNG.uniform(0.05, 0.28)
        multikill = RNG.random() < (0.10 if t < 12 else 0.22)
        if multikill:
            ladder = min(R["pop_ladder_cap"], ladder + R["pop_ladder_step"] * 6)
            m.play(gorda["files"][0], t, pop + gorda.get("gain_db", 0), pj(gorda["pitch"]) * (1 + ladder), RNG.uniform(-.4, .4))
        else:
            ladder = min(R["pop_ladder_cap"], ladder + R["pop_ladder_step"])
            size_pitch = RNG.uniform(0.85, 1.15)   # bicho chico/grande
            m.play(deaths["files"][RNG.integers(len(deaths["files"]))], t,
                   pop, pj(deaths["pitch"]) * (1 + ladder) * size_pitch, RNG.uniform(-.5, .5))
        last = t; t += gap

    # --- pickups: monedas y XP salpicados ---
    coin = ev("coin"); xp = ev("xp")
    for k in range(40):
        t = RNG.uniform(3.0, 25.0)
        if RNG.random() < 0.6:
            m.play(xp["files"][RNG.integers(len(xp["files"]))], t, cat_db("pickup") + xp.get("gain_db", 0), pj(xp["pitch"]), RNG.uniform(-.4, .4))
        else:
            m.play(coin["files"][RNG.integers(len(coin["files"]))], t, cat_db("pickup"), pj(coin["pitch"]), RNG.uniform(-.4, .4))

    # --- level-up (el que fallaba) bien audible a mitad de ronda ---
    m.play(ev("level_up")["files"][0], 12.5, cat_db("meta"), 1.0, 0.0)
    # --- un par de golpes recibidos ---
    for t in (7.5, 19.0):
        m.play(ev("player_hurt")["files"][RNG.integers(2)], t, cat_db("player"), 1.0, 0.0)

    # --- limitador suave global + normalizacion de pico ---
    x = m.buf
    x = np.tanh(x * 0.9)
    x = x / max(np.max(np.abs(x)), 1e-9) * 0.97
    wavfile.write(out, SR, (x * 32767).astype("<i2"))
    print("audio_demo -> %s  (%.1fs, estereo)" % (out, dur))

if __name__ == "__main__":
    main()
