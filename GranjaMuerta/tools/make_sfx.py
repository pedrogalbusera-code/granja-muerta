#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
make_sfx.py — Sintetiza los SFX de la ETAPA 1 (SONIDOS.md) con numpy/scipy.

Por que sintetico y no descargado:
  - Los sonidos "de caricatura" del juego (el POP DE TOMATE de la muerte, ver
    seccion ⭐ de SONIDOS.md) NO existen tal cual en bancos CC0 — el propio diseno
    los rutea a generacion por IA. Sintetizarlos deja clavar el spec EXACTO
    (pop: 80-150 ms, cuerpo 200-500 Hz, chasquido 2-4 kHz, sin cola, mono) y el
    slotting de frecuencias por familia, cosa que un clip random de freesound no da.
  - Son 100% libres de licencia (generados aca, dominio publico / CC0).
  - Son PLACEHOLDERS a spec: se pisan por el archivo real sin tocar codigo
    (ver "Reemplazo sin codigo" en SONIDOS.md).

Salida: WAV mono 44.1k en <outdir> (raw). Despues normalize_audio.py los empareja
en loudness, recorta silencios y los pasa a .ogg dentro de assets/audio/<familia>/.

Uso:  python tools/make_sfx.py [outdir]   (default: <temp>/gm_sfx_raw)
"""
import os, sys, struct, math
import numpy as np
from scipy import signal

SR = 44100
RNG = np.random.default_rng(20260725)   # semilla fija -> reproducible

# ---------- helpers ----------

def _t(dur):
    return np.linspace(0.0, dur, int(SR * dur), endpoint=False)

def env_exp(n, attack=0.004, decay=0.10, floor=0.0):
    """Envolvente: ataque lineal rapido + caida exponencial. n = nº de muestras."""
    e = np.ones(n)
    a = max(1, int(SR * attack))
    e[:a] = np.linspace(0.0, 1.0, a)
    dec = np.exp(-np.linspace(0.0, 1.0, n) / max(1e-4, decay))
    e = e * dec
    return e / max(e.max(), 1e-9)

def env_ar(n, attack, release):
    """Envolvente ataque/caida triangular suave."""
    a = max(1, int(SR * attack)); r = max(1, int(SR * release))
    a = min(a, n); r = min(r, n - a) if n - a > 0 else 0
    e = np.ones(n)
    if a: e[:a] = np.linspace(0, 1, a)
    if r: e[n - r:] = np.linspace(1, 0, r)
    return e

def noise(n):
    return RNG.uniform(-1.0, 1.0, n)

def bandpass(x, lo, hi, order=2):
    lo = max(20.0, lo); hi = min(hi, SR * 0.5 - 100.0)
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return signal.filtfilt(b, a, x)

def lowpass(x, hi, order=2):
    b, a = signal.butter(order, min(hi, SR*0.5-100) / (SR / 2), btype="low")
    return signal.filtfilt(b, a, x)

def highpass(x, lo, order=2):
    b, a = signal.butter(order, max(20, lo) / (SR / 2), btype="high")
    return signal.filtfilt(b, a, x)

def sine_sweep(dur, f0, f1):
    t = _t(dur)
    # barrido exponencial de frecuencia -> "bloop" de pitch descendente
    k = (f1 / f0)
    phase = 2 * np.pi * f0 * dur * (k ** (t / dur) - 1) / math.log(k) if k != 1 else 2*np.pi*f0*t
    return np.sin(phase)

def sine(dur, f):
    return np.sin(2 * np.pi * f * _t(dur))

def soft_clip(x, drive=1.0):
    return np.tanh(x * drive)

def norm_peak(x, peak=0.9):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 1e-9 else x

def write_wav(path, x):
    x = norm_peak(np.asarray(x, dtype=np.float64), 0.95)
    pcm = np.clip(x, -1.0, 1.0)
    pcm = (pcm * 32767.0).astype("<i2")
    n = len(pcm)
    with open(path, "wb") as f:
        f.write(b"RIFF"); f.write(struct.pack("<I", 36 + n * 2)); f.write(b"WAVE")
        f.write(b"fmt "); f.write(struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data"); f.write(struct.pack("<I", n * 2)); f.write(pcm.tobytes())

# ---------- ENEMIGOS: pop de tomate (⭐ el sonido mas importante) ----------

def death_pop(body_f=340.0, decay=0.085, click_hi=3200.0, wet=0.5, seed_wobble=0.0):
    """80-150 ms. Cuerpo 200-500 Hz con pitch drop + chasquido 2-4 kHz + puff de aire.
    Nada de graves profundos (esos son de jefes/explosiones). Sin cola, mono."""
    dur = 0.11
    n = int(SR * dur)
    # cuerpo: bloop con caida de pitch (revienta y se desinfla)
    body = sine_sweep(dur, body_f * (1.15 + seed_wobble), body_f * 0.62)
    body += 0.35 * sine_sweep(dur, body_f * 2.0, body_f * 1.1)   # armonico -> "gordura"
    body *= env_exp(n, attack=0.002, decay=decay)
    # chasquido: micro-burst de ruido 2-4 kHz en el arranque (~8 ms)
    cl_n = int(SR * 0.012)
    click = bandpass(noise(cl_n), click_hi * 0.7, click_hi * 1.3)
    click *= env_exp(cl_n, attack=0.0005, decay=0.03)
    click_full = np.zeros(n); click_full[:cl_n] = click * 0.6
    # aire/puff humedo al final: ruido lowpass corto
    puff = lowpass(noise(n), 1400.0) * env_ar(n, 0.03, 0.05) * wet * 0.25
    x = body * 0.85 + click_full + puff
    x = highpass(x, 150.0)          # sin graves profundos
    x = soft_clip(x, 1.2)
    return x

def death_gorda():
    """Variante multi-kill: mas grave, un pelin mas larga y con mas 'splat'."""
    dur = 0.16
    n = int(SR * dur)
    body = sine_sweep(dur, 260.0, 150.0) + 0.4 * sine_sweep(dur, 480.0, 260.0)
    body *= env_exp(n, attack=0.002, decay=0.13)
    splat = lowpass(noise(n), 900.0) * env_ar(n, 0.01, 0.09) * 0.4
    cl_n = int(SR * 0.016)
    click = bandpass(noise(cl_n), 1600, 2600) * env_exp(cl_n, 0.0005, 0.04)
    cf = np.zeros(n); cf[:cl_n] = click * 0.5
    x = highpass(body * 0.9 + splat + cf, 110.0)
    return soft_clip(x, 1.3)

def impact(variant=0):
    """Golpe al enemigo: muy corto, humedo, seco. 40-70 ms. Medios."""
    dur = 0.055 + 0.012 * variant
    n = int(SR * dur)
    thud = sine_sweep(dur, 220 - 20*variant, 120) * env_exp(n, 0.001, 0.04)
    wet = bandpass(noise(n), 700, 2200 + 400*variant) * env_exp(n, 0.0008, 0.03) * 0.5
    x = highpass(thud * 0.8 + wet, 130.0)
    return soft_clip(x, 1.15)

# ---------- ARMAS (slotting de frecuencias por familia) ----------

def rifle_semiauto(variant=0):
    """Rifle semiauto/asalto: disparo medio, SECO, 60-120 ms. 'chac' no trueno.
    Medios-graves con un pico agudo. Sin cola."""
    dur = 0.10
    n = int(SR * dur)
    # cuerpo del fogonazo: ruido bandpass medios-graves con caida rapidisima
    body = bandpass(noise(n), 180, 1600) * env_exp(n, 0.0006, 0.05)
    # pico agudo (crack) breve
    crack = highpass(noise(n), 3500) * env_exp(n, 0.0004, 0.018) * 0.5
    # thump grave corto (pecho del disparo) — controlado, no explosion
    thump = sine_sweep(dur, 140, 70) * env_exp(n, 0.001, 0.03) * 0.5
    x = body * 0.9 + crack + thump
    x = highpass(x, 90.0)
    return soft_clip(x, 1.6)

def melee_ligero(variant=0):
    """Melee ligero: swish corto de hoja + impacto humedo. Medios-agudos."""
    dur = 0.11
    n = int(SR * dur)
    # swish: ruido con barrido de banda hacia abajo (silbido de hoja)
    sw = noise(n)
    sw = bandpass(sw, 1800, 6000) * (env_ar(n, 0.02, 0.06))
    sw *= np.linspace(1.0, 0.5, n)
    # impacto humedo al final (tick corto)
    hit_n = int(SR * 0.03); start = n - hit_n
    hit = bandpass(noise(hit_n), 600, 2500) * env_exp(hit_n, 0.0006, 0.02)
    hitf = np.zeros(n); hitf[start:] = hit * 0.7
    x = highpass(sw * 0.6 + hitf, 400.0)
    return soft_clip(x, 1.2)

def melee_pesado(variant=0):
    """Melee pesado: whoosh grave + golpe seco con peso. Medios-graves."""
    dur = 0.18
    n = int(SR * dur)
    whoosh = bandpass(noise(n), 250, 1400) * env_ar(n, 0.05, 0.10)
    whoosh *= np.linspace(0.7, 1.0, n)
    hit_n = int(SR * 0.05); start = int(n * 0.62)
    hit = (sine_sweep(0.05, 180, 70) * env_exp(hit_n, 0.001, 0.05)
           + lowpass(noise(hit_n), 700) * env_exp(hit_n, 0.001, 0.04) * 0.5)
    hitf = np.zeros(n); hitf[start:start+hit_n] = hit[:min(hit_n, n-start)]
    x = highpass(whoosh * 0.55 + hitf * 0.9, 110.0)
    return soft_clip(x, 1.3)

# ---------- JUGADOR ----------

def player_hurt(variant=0):
    """Recibir dano: corto, grave-medio, desagradable pero breve (~180 ms)."""
    dur = 0.20
    n = int(SR * dur)
    tone = sine_sweep(dur, 300 - 40*variant, 150) * env_exp(n, 0.003, 0.10)
    grit = bandpass(noise(n), 200, 1200) * env_exp(n, 0.002, 0.06) * 0.5
    x = highpass(tone * 0.8 + grit, 90.0)
    return soft_clip(x, 1.4)

def player_death():
    """Morir: descenso largo y triste, se desinfla (~800 ms). Evento raro."""
    dur = 0.85
    n = int(SR * dur)
    tone = sine_sweep(dur, 330, 70) * env_exp(n, 0.01, 0.55)
    tone += 0.4 * sine_sweep(dur, 165, 45) * env_exp(n, 0.01, 0.5)
    air = lowpass(noise(n), 1200) * env_ar(n, 0.05, 0.6) * 0.15
    x = highpass(tone * 0.8 + air, 60.0)
    return soft_clip(x, 1.1)

# ---------- PICKUPS / UI / META ----------

def coin(variant=0):
    """Moneda: 'ting' metalico corto y brillante, dos tonos (~140 ms)."""
    dur = 0.16
    n = int(SR * dur)
    f1, f2 = (1180.0, 1760.0) if variant == 0 else (1320.0, 1980.0)
    split = int(n * 0.42)
    x = np.zeros(n)
    x[:split] += sine(split / SR, f1) * env_exp(split, 0.001, 0.10)
    seg = n - split
    x[split:] += sine(seg / SR, f2) * env_exp(seg, 0.001, 0.10)
    x += 0.25 * sine(dur, f2 * 2.01) * env_exp(n, 0.001, 0.06)   # brillo metalico
    return highpass(x, 500.0)

def xp_gem(variant=0):
    """Gema XP: blip suave y cortisimo, sube un poco (~90 ms). Muy frecuente."""
    dur = 0.09
    n = int(SR * dur)
    x = sine_sweep(dur, 620 + 40*variant, 900 + 40*variant) * env_exp(n, 0.002, 0.07)
    x += 0.3 * sine_sweep(dur, 1240, 1800) * env_exp(n, 0.002, 0.05)
    return highpass(x, 300.0)

def level_up():
    """Subir de nivel: arpegio ascendente, celebratorio (~600 ms)."""
    notes = [523.25, 659.25, 783.99, 1046.5]   # Do Mi Sol Do (mayor)
    seg = 0.14
    parts = []
    for i, f in enumerate(notes):
        n = int(SR * seg)
        s = (sine(seg, f) + 0.5 * sine(seg, f * 2) + 0.25 * sine(seg, f * 3))
        s *= env_ar(n, 0.006, seg * 0.9)
        parts.append(s)
    x = np.concatenate(parts)
    # cola de brillo
    tail = sine(0.2, notes[-1] * 2) * env_exp(int(SR*0.2), 0.005, 0.12) * 0.4
    x = np.concatenate([x, tail])
    return x

def shop_buy():
    """Comprar: 'cha-ching' de confirmacion positiva (~240 ms)."""
    a = sine(0.09, 784.0) * env_exp(int(SR*0.09), 0.002, 0.08)          # Sol
    b = (sine(0.16, 1046.5) + 0.5*sine(0.16, 2093.0)) * env_exp(int(SR*0.16), 0.002, 0.12)  # Do agudo
    gap = np.zeros(int(SR*0.02))
    x = np.concatenate([a, gap, b])
    x += np.concatenate([np.zeros(int(SR*0.11)), 0.3*sine(len(x)/SR-0.11, 3140.0)*env_exp(len(x)-int(SR*0.11),0.002,0.09)])
    return highpass(x, 350.0)

def wave_start():
    """Inicio de ronda: swell telegrafico grave + tambor (~600 ms)."""
    dur = 0.6
    n = int(SR * dur)
    horn = (sine_sweep(dur, 110, 165) + 0.5*sine_sweep(dur, 220, 330)) * env_ar(n, 0.12, 0.35)
    drum_n = int(SR * 0.14)
    drum = sine_sweep(0.14, 160, 55) * env_exp(drum_n, 0.001, 0.09)
    drum += lowpass(noise(drum_n), 400) * env_exp(drum_n, 0.001, 0.06) * 0.5
    x = np.zeros(n)
    x += horn * 0.5
    x[:drum_n] += drum * 0.9
    return soft_clip(highpass(x, 45.0), 1.1)

# ---------- registro de salida ----------

BUILDERS = {
    # familia/carpeta : [(nombre_archivo, fn), ...]
    "enemigos": [
        ("muerte_1", lambda: death_pop(340, 0.085, 3200, 0.5, 0.00)),
        ("muerte_2", lambda: death_pop(300, 0.075, 2800, 0.7, 0.05)),   # mas aguado
        ("muerte_3", lambda: death_pop(420, 0.095, 3600, 0.3, -0.05)),  # mas seco/agudo
        ("muerte_4", lambda: death_pop(360, 0.11, 3000, 0.55, 0.02)),   # con crujidito
        ("muerte_gorda", death_gorda),
        ("impacto_1", lambda: impact(0)),
        ("impacto_2", lambda: impact(1)),
        ("impacto_3", lambda: impact(2)),
    ],
    "armas": [
        ("rifle_semiauto_a", lambda: rifle_semiauto(0)),
        ("rifle_semiauto_b", lambda: rifle_semiauto(1)),
        ("melee_ligero_a", lambda: melee_ligero(0)),
        ("melee_ligero_b", lambda: melee_ligero(1)),
        ("melee_pesado_a", lambda: melee_pesado(0)),
        ("melee_pesado_b", lambda: melee_pesado(1)),
    ],
    "jugador": [
        ("hurt_1", lambda: player_hurt(0)),
        ("hurt_2", lambda: player_hurt(1)),
        ("muerte", player_death),
    ],
    "pickups": [
        ("moneda_1", lambda: coin(0)),
        ("moneda_2", lambda: coin(1)),
        ("xp_1", lambda: xp_gem(0)),
        ("xp_2", lambda: xp_gem(1)),
    ],
    "ui": [
        ("level_up", level_up),
        ("comprar", shop_buy),
        ("ronda_inicio", wave_start),
    ],
}

def main():
    outdir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.environ.get("TEMP", "/tmp"), "gm_sfx_raw")
    total = 0
    for fam, items in BUILDERS.items():
        d = os.path.join(outdir, fam)
        os.makedirs(d, exist_ok=True)
        for name, fn in items:
            x = fn()
            write_wav(os.path.join(d, name + ".wav"), x)
            total += 1
    print("make_sfx: %d WAV -> %s" % (total, outdir))

if __name__ == "__main__":
    main()
