#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
make_sfx.py — Sintetiza TODOS los SFX del juego (SONIDOS.md) con numpy/scipy.

Filosofia de sintesis (reescrito en la fase 19.G-fix, "el audio suena mal"):
  El problema del primer pase era que los sonidos salian HUECOS ("como picar en
  Minecraft"): un solo oscilador/ruido con una envolvente exponencial pelada.
  Un sonido creible se arma por CAPAS con roles distintos, igual que un sonido real:
    - ATAQUE / transiente: el "click" o "crack" que le da definicion y pega. Dura
      poquisimo (1-15 ms) pero es lo primero que oye el cerebro; sin el, todo suena
      lejano y flojo.
    - CUERPO: el grueso tonal/ruidoso que le da tamano y caracter (la banda de
      frecuencia propia de cada familia — el "slotting" anti-barro de SONIDOS.md).
    - AIRE / cola: el "swish", el puff humedo o la cola/eco. Le da vida y lo saca de
      lo sintetico. En los pops NO hay cola (se acumularia); en armas grandes si.
  Sobre eso: envolventes con ATAQUE SUAVE (medio coseno, no un escalon), saturacion
  suave (tanh) para pegar y armonicos, y VARIACION entre variantes (cada archivo usa
  otra semilla/parametros de "material", no solo pitch). El motor ademas varia pitch
  por disparo (data/audio.json).

Por que sintetico y no descargado: los sonidos "de caricatura" del juego (el POP DE
TOMATE de la muerte) no existen tal cual en bancos CC0 — el diseno los rutea a
generacion. Sintetizarlos clava el spec EXACTO y el slotting de frecuencias por
familia. 100% CC0 (generados aca). Son placeholders a spec: se pisan por el archivo
real sin tocar codigo (ver "Reemplazo sin codigo" en SONIDOS.md).

Salida: WAV mono 44.1k en <outdir> (raw). Despues normalize_audio.py los empareja en
loudness, recorta silencios y los pasa a .ogg dentro de assets/audio/<familia>/.

Uso:  python tools/make_sfx.py [outdir]   (default: <temp>/gm_sfx_raw)
"""
import os, sys, struct, math
import numpy as np
from scipy import signal

SR = 44100
RNG = np.random.default_rng(20260725)   # semilla fija -> reproducible

# ---------- helpers base ----------

def _t(dur):
    return np.linspace(0.0, dur, int(SR * dur), endpoint=False)

def noise(n):
    return RNG.uniform(-1.0, 1.0, n)

def _smooth_attack(e, attack):
    """Aplica un ataque de MEDIO COSENO (arranque suave, sin click de escalon)."""
    a = min(max(1, int(SR * attack)), len(e))
    ramp = 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, a))   # 0->1 con S-curve
    e[:a] *= ramp
    return e

def env_perc(n, attack=0.003, decay=0.10, curve=1.0):
    """Envolvente percusiva: ataque suave (coseno) + caida exponencial.
    curve>1 = caida mas 'redonda' al principio (mas natural que la exp pelada)."""
    dec = np.exp(-np.linspace(0.0, 1.0, n) / max(1e-4, decay))
    if curve != 1.0:
        dec = dec ** curve
    e = _smooth_attack(dec.copy(), attack)
    m = e.max()
    return e / m if m > 1e-9 else e

def env_ar(n, attack, release, sustain=1.0):
    """Ataque suave + meseta + release suave (para swishes/cuerpos sostenidos)."""
    a = min(max(1, int(SR * attack)), n)
    r = min(max(1, int(SR * release)), max(0, n - a))
    e = np.full(n, float(sustain))
    if a:
        e[:a] = np.linspace(0, 1, a) ** 1.5 * sustain
        e[:a] = 0.5 - 0.5 * np.cos(np.linspace(0, math.pi, a))
        e[:a] *= sustain
    if r:
        e[n - r:] = np.linspace(1, 0, r) ** 1.4 * sustain
    return e

def bandpass(x, lo, hi, order=2):
    lo = max(20.0, lo); hi = min(hi, SR * 0.5 - 100.0)
    if hi <= lo:
        hi = lo + 50.0
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return signal.filtfilt(b, a, x)

def lowpass(x, hi, order=2):
    b, a = signal.butter(order, min(hi, SR * 0.5 - 100) / (SR / 2), btype="low")
    return signal.filtfilt(b, a, x)

def highpass(x, lo, order=2):
    b, a = signal.butter(order, max(20, lo) / (SR / 2), btype="high")
    return signal.filtfilt(b, a, x)

def sine_sweep(dur, f0, f1):
    t = _t(dur)
    k = (f1 / f0)
    if k == 1:
        return np.sin(2 * np.pi * f0 * t)
    phase = 2 * np.pi * f0 * dur * (k ** (t / dur) - 1) / math.log(k)
    return np.sin(phase)

def sine(dur, f):
    return np.sin(2 * np.pi * f * _t(dur))

def partials(dur, f, weights, detune=0.0):
    """Suma de armonicos con pesos (cuerpo mas rico que un seno pelado).
    detune desafina levemente los armonicos altos -> menos 'sintetico'."""
    n = int(SR * dur)
    out = np.zeros(n)
    for i, w in enumerate(weights):
        h = i + 1
        d = 1.0 + detune * (h - 1) * (RNG.uniform(-1, 1))
        out[:] += w * np.sin(2 * np.pi * f * h * d * _t(dur))
    return out

def soft_clip(x, drive=1.0):
    return np.tanh(x * drive)

def norm_peak(x, peak=0.95):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 1e-9 else x

def place(dst, src, start):
    """Suma src dentro de dst empezando en 'start' (recorta si se pasa)."""
    a = max(0, start)
    b = min(len(dst), start + len(src))
    if b > a:
        dst[a:b] += src[(a - start):(b - start)]
    return dst

def click(n_total, hi_lo=2500.0, hi_hi=6500.0, dur=0.006, decay=0.02, amp=1.0):
    """Transiente agudo: micro-burst de ruido pasa-banda con ataque instantaneo."""
    cn = int(SR * dur)
    c = bandpass(noise(cn), hi_lo, hi_hi) * env_perc(cn, attack=0.0003, decay=decay)
    out = np.zeros(n_total)
    out[:cn] = c[:cn] * amp
    return out

def echo(x, taps):
    """Cola/eco: suma copias retrasadas y atenuadas (para francotirador/explosivo)."""
    out = x.copy()
    for delay_ms, gain in taps:
        d = int(SR * delay_ms / 1000.0)
        pad = np.zeros(len(x) + d)
        pad[:len(x)] = out if len(out) == len(x) else out[:len(x)]
        # re-encuadrar: alargamos out a la longitud maxima
        need = len(x) + d
        if len(out) < need:
            out = np.concatenate([out, np.zeros(need - len(out))])
        tap = np.zeros(need)
        tap[d:d + len(x)] = x * gain
        out += tap
    return out

def write_wav(path, x):
    x = norm_peak(np.asarray(x, dtype=np.float64), 0.95)
    pcm = np.clip(x, -1.0, 1.0)
    pcm = (pcm * 32767.0).astype("<i2")
    n = len(pcm)
    with open(path, "wb") as f:
        f.write(b"RIFF"); f.write(struct.pack("<I", 36 + n * 2)); f.write(b"WAVE")
        f.write(b"fmt "); f.write(struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data"); f.write(struct.pack("<I", n * 2)); f.write(pcm.tobytes())

# ================================================================= ENEMIGOS
# El "pop de tomate": golpe humedo + toque de aire, cortisimo, sin graves profundos.

def death_pop(body_f=340.0, decay=0.085, click_hi=3200.0, wet=0.5, wobble=0.0, material="normal"):
    """80-150 ms. Cuerpo 200-500 Hz con caida de pitch (revienta y se desinfla) +
    chasquido 2-4 kHz + puff de aire humedo. Cada variante cambia el 'material'."""
    dur = 0.11
    n = int(SR * dur)
    # CUERPO: bloop con caida de pitch + armonico para 'gordura' (no un seno pelado)
    body = sine_sweep(dur, body_f * (1.18 + wobble), body_f * 0.60)
    body += 0.40 * sine_sweep(dur, body_f * 2.0, body_f * 1.05)
    body += 0.18 * sine_sweep(dur, body_f * 3.0, body_f * 1.6)
    body *= env_perc(n, attack=0.0016, decay=decay, curve=1.3)
    # ATAQUE: chasquido humedo (banda media-alta) instantaneo
    x = body * 0.85 + click(n, click_hi * 0.6, click_hi * 1.4, dur=0.010, decay=0.03, amp=0.55)
    # AIRE: puff humedo lowpass corto al final -> "splat" ligero
    puff = lowpass(noise(n), 1500.0) * env_ar(n, 0.02, 0.05, 0.9) * wet * 0.30
    if material == "aguado":
        puff *= 1.6
    elif material == "seco":
        puff *= 0.4
    elif material == "crujido":                     # un crujidito extra a mitad
        cr = bandpass(noise(n), 1200, 3000) * env_perc(n, 0.0, 0.02) * 0.25
        x = place(x, cr[:int(n * 0.4)], int(n * 0.35))
    x = x + puff
    x = highpass(x, 150.0)                           # SIN graves profundos (son de jefes)
    return soft_clip(x, 1.25)

def death_gorda():
    """Multi-kill / elite: mas grave, un pelin mas larga, con mas 'splat' y peso."""
    dur = 0.16
    n = int(SR * dur)
    body = sine_sweep(dur, 260.0, 140.0) + 0.45 * sine_sweep(dur, 470.0, 250.0)
    body += 0.2 * sine_sweep(dur, 700, 380)
    body *= env_perc(n, attack=0.002, decay=0.13, curve=1.3)
    splat = lowpass(noise(n), 1000.0) * env_ar(n, 0.006, 0.10, 0.9) * 0.45
    x = body * 0.9 + splat + click(n, 1400, 2800, dur=0.014, decay=0.04, amp=0.5)
    x = highpass(x, 120.0)
    return soft_clip(x, 1.35)

def impact(variant=0):
    """Golpe al enemigo: muy corto, humedo, seco. 45-75 ms. Medios. Transiente fuerte."""
    dur = 0.06 + 0.012 * variant
    n = int(SR * dur)
    thud = sine_sweep(dur, 230 - 20 * variant, 110) * env_perc(n, 0.0006, 0.035, 1.2)
    wet = bandpass(noise(n), 700, 2400 + 400 * variant) * env_perc(n, 0.0004, 0.022) * 0.55
    x = thud * 0.8 + wet + click(n, 1800, 4500, dur=0.004, decay=0.012, amp=0.5)
    x = highpass(x, 140.0)
    return soft_clip(x, 1.2)

# ================================================================= ARMAS DE FUEGO
# Motor comun: ATAQUE (crack agudo) + CUERPO (ruido en su banda) + LOW (thump grave
# breve) + COLA (opcional). Cada familia elige banda/graves/cola para su caracter.

def gun(dur, band, decay, low_f=110.0, low_amt=0.5, low_dec=0.03,
        crack_hi=(3500, 7000), crack_amt=0.5, crack_dec=0.016, hp=90.0,
        drive=1.6, body_amt=0.9, tail=None, grit=0.0):
    """Disparo generico por capas. 'tail' = lista de (delay_ms, gain) para eco/cola."""
    n = int(SR * dur)
    # CUERPO: ruido en la banda de la familia, caida rapidisima ('chac' no trueno)
    body = bandpass(noise(n), band[0], band[1]) * env_perc(n, 0.0005, decay, curve=1.1)
    body *= body_amt
    # LOW: pecho del disparo, controlado (no explosion)
    low = sine_sweep(dur, low_f * 1.4, low_f * 0.7) * env_perc(n, 0.001, low_dec, 1.2) * low_amt
    # ATAQUE: crack agudo instantaneo
    cr = click(n, crack_hi[0], crack_hi[1], dur=0.005, decay=crack_dec, amp=crack_amt)
    x = body + low + cr
    if grit > 0.0:                                   # suciedad low-mid (MG, escopeta)
        x += bandpass(noise(n), 120, 700) * env_perc(n, 0.001, decay * 1.3) * grit
    x = highpass(x, hp)
    x = soft_clip(x, drive)
    if tail:
        x = echo(x, tail)
    return x

def pistola(variant=0):
    """9mm SECO: 'pop' corto y definido, poco grave, sin cola. ~65 ms."""
    return gun(0.065, band=(400, 2600 + 200 * variant), decay=0.045,
               low_f=95, low_amt=0.35, low_dec=0.022,
               crack_hi=(3800, 7500), crack_amt=0.55, crack_dec=0.012,
               hp=110, drive=1.7, body_amt=0.85)

def rifle_semiauto(variant=0):
    """Semiauto/asalto: disparo medio SECO con mas pecho que la pistola. ~95 ms."""
    return gun(0.095, band=(220, 2000), decay=0.058,
               low_f=115 - 8 * variant, low_amt=0.5, low_dec=0.03,
               crack_hi=(3200, 6800), crack_amt=0.5, crack_dec=0.016,
               hp=95, drive=1.7, body_amt=0.9,
               tail=[(26, 0.14)])                    # micro-slap, apenas cuerpo

def rifle_cerrojo(variant=0):
    """Cerrojo (Kar98/Mosin): disparo potente + CERROJO metalico despues. ~230 ms."""
    dur = 0.11
    shot = gun(dur, band=(180, 1800), decay=0.07,
               low_f=100, low_amt=0.6, low_dec=0.045,
               crack_hi=(2800, 6000), crack_amt=0.55, crack_dec=0.02,
               hp=80, drive=1.7, body_amt=0.95)
    # dos "ticks" metalicos del cerrojo (atras-adelante)
    out = np.concatenate([shot, np.zeros(int(SR * 0.13))])
    tick_a = bandpass(noise(int(SR * 0.02)), 2200, 5200) * env_perc(int(SR * 0.02), 0.0003, 0.014) * 0.28
    tick_b = bandpass(noise(int(SR * 0.02)), 1800, 4200) * env_perc(int(SR * 0.02), 0.0003, 0.016) * 0.32
    place(out, tick_a, int(SR * (dur + 0.02 + 0.01 * variant)))
    place(out, tick_b, int(SR * (dur + 0.075)))
    return out

def subfusil(variant=0):
    """Subfusil (PPSh/P90): disparo CHICO y rapido, mas agudo, cortisimo. ~45 ms."""
    return gun(0.045, band=(500, 3200 + 300 * variant), decay=0.03,
               low_f=80, low_amt=0.28, low_dec=0.016,
               crack_hi=(4200, 8500), crack_amt=0.5, crack_dec=0.010,
               hp=140, drive=1.6, body_amt=0.8)

def ametralladora(variant=0):
    """MG42: disparo GRUESO y sucio, low-mid pesado, cadencia brutal. ~90 ms."""
    return gun(0.09, band=(150, 1600), decay=0.06,
               low_f=95, low_amt=0.65, low_dec=0.04,
               crack_hi=(2600, 6000), crack_amt=0.45, crack_dec=0.018,
               hp=80, drive=2.0, body_amt=0.95, grit=0.4)

def escopeta(variant=0):
    """BOOM: mucho mas GRAVE y ancho, ruido broadband, cola media + bombeo. ~180 ms."""
    boom = gun(0.15, band=(80, 1300), decay=0.11,
               low_f=70, low_amt=0.9, low_dec=0.07,
               crack_hi=(2000, 5000), crack_amt=0.4, crack_dec=0.02,
               hp=45, drive=1.7, body_amt=1.0, grit=0.35)
    out = np.concatenate([boom, np.zeros(int(SR * 0.03))])
    # bombeo (pump) opcional: dos clicks de metal/madera 90 ms despues
    if variant == 0:
        pump = bandpass(noise(int(SR * 0.03)), 900, 3000) * env_perc(int(SR * 0.03), 0.0004, 0.02) * 0.25
        place(out, pump, int(SR * 0.12))
    return out

def francotirador(variant=0):
    """Barrett/AWM: disparo ENORME con cola/eco. Grave + slap-back. ~350 ms."""
    return gun(0.13, band=(120, 1700), decay=0.10,
               low_f=85, low_amt=0.95, low_dec=0.08,
               crack_hi=(2400, 6500), crack_amt=0.6, crack_dec=0.022,
               hp=55, drive=1.6, body_amt=1.0,
               tail=[(90, 0.30), (200, 0.14)])       # eco de campo abierto

def explosivo(variant=0):
    """Granada/C4/RPG: detonacion GRAVE + debris. Sub profundo + crackle. ~320 ms."""
    dur = 0.22
    n = int(SR * dur)
    sub = sine_sweep(dur, 90, 40) * env_perc(n, 0.003, 0.16, 1.4) * 1.0
    body = lowpass(noise(n), 900) * env_perc(n, 0.001, 0.13) * 0.8
    crack = click(n, 1500, 5000, dur=0.008, decay=0.03, amp=0.5)
    x = highpass(sub + body + crack, 35.0)
    x = soft_clip(x, 1.9)
    # debris: crepitar de escombros que decae despues del golpe
    debris = bandpass(noise(n), 500, 3500) * env_ar(n, 0.06, 0.14, 0.5) * 0.22
    x = x + debris
    return echo(x, [(120, 0.18)])

def energia(variant=0):
    """Laser/tesla/microondas: zumbido electrico sintetico, agudo. 3-8 kHz. ~120 ms."""
    dur = 0.12
    n = int(SR * dur)
    # tono FM descendente (zap) + detune para 'electrico'
    base = 900 + 120 * variant
    zap = np.sin(2 * np.pi * (base + 300 * np.exp(-np.linspace(0, 6, n))) * _t(dur))
    zap += 0.5 * np.sin(2 * np.pi * (base * 2.01) * _t(dur) * (1 + 0.02 * np.sin(2 * np.pi * 60 * _t(dur))))
    zap *= env_perc(n, 0.001, 0.05)
    fizz = highpass(noise(n), 3500) * env_perc(n, 0.0005, 0.04) * 0.35   # chispa
    x = highpass(zap * 0.8 + fizz, 300.0)
    return soft_clip(x, 1.5)

def improvisado(variant=0):
    """Botella/jeringa/mechero/bong: vidrio + fuego sucio. Tink agudo + hiss. ~140 ms."""
    dur = 0.14
    n = int(SR * dur)
    # tink de vidrio: dos parciales altos inarmonicos con caida rapida
    f = 2100 + 400 * variant
    glass = (np.sin(2 * np.pi * f * _t(dur)) + 0.6 * np.sin(2 * np.pi * f * 2.76 * _t(dur))
             + 0.3 * np.sin(2 * np.pi * f * 5.4 * _t(dur)))
    glass *= env_perc(n, 0.0006, 0.05, 1.2)
    hiss = bandpass(noise(n), 400, 3000) * env_ar(n, 0.01, 0.10, 0.6) * 0.3   # fuego/aire sucio
    x = highpass(glass * 0.6 + hiss + click(n, 3000, 7000, 0.004, 0.012, 0.35), 350.0)
    return soft_clip(x, 1.3)

# ================================================================= MELEE
# swish de aire + impacto con CUERPO (transiente fuerte + ruido filtrado + decay corto)

def melee_ligero(variant=0):
    """Cuchillo/facon: swish agudo cortito + impacto humedo seco. Medios-agudos. ~100 ms."""
    dur = 0.10
    n = int(SR * dur)
    hit_at = int(n * 0.5)
    # AIRE: swish (silbido de hoja) que sube hacia el impacto
    sw = bandpass(noise(n), 2200, 7000) * env_ar(n, 0.02, 0.05, 0.7)
    sw *= np.linspace(0.5, 1.0, n)
    sw[hit_at:] *= 0.3
    # IMPACTO: tick humedo con cuerpo (banda media + transiente)
    hn = n - hit_at
    hit = bandpass(noise(hn), 700, 3000) * env_perc(hn, 0.0004, 0.02)
    hit += sine_sweep(hn / SR, 320, 160) * env_perc(hn, 0.0006, 0.02) * 0.4   # cuerpo
    x = sw * 0.45
    place(x, hit * 0.9, hit_at)
    place(x, click(hn, 2500, 6000, 0.004, 0.012, 0.4), hit_at)
    x = highpass(x, 350.0)
    return soft_clip(x, 1.25)

def melee_pesado(variant=0):
    """Hacha/maza: whoosh grave + golpe seco CON PESO. Medios-graves. ~180 ms."""
    dur = 0.18
    n = int(SR * dur)
    hit_at = int(n * 0.55)
    whoosh = bandpass(noise(n), 250, 1500) * env_ar(n, 0.05, 0.08, 0.7)
    whoosh *= np.linspace(0.5, 1.0, n)
    whoosh[hit_at:] *= 0.25
    hn = n - hit_at
    thud = sine_sweep(hn / SR, 190, 65) * env_perc(hn, 0.001, 0.05, 1.3)
    thud += lowpass(noise(hn), 800) * env_perc(hn, 0.001, 0.035) * 0.5
    x = whoosh * 0.5
    place(x, thud * 0.95, hit_at)
    place(x, click(hn, 1200, 3500, 0.006, 0.018, 0.35), hit_at)
    x = highpass(x, 90.0)
    return soft_clip(x, 1.35)

def melee_granja(variant=0):
    """Horquilla/guadana/pala: madera/metal viejo, rustico y torpe. ~150 ms."""
    dur = 0.15
    n = int(SR * dur)
    hit_at = int(n * 0.5)
    whoosh = bandpass(noise(n), 400, 2200) * env_ar(n, 0.04, 0.07, 0.6)
    whoosh[hit_at:] *= 0.3
    hn = n - hit_at
    # golpe de metal viejo: resonancia media 'destemplada' (inarmonica) + madera lowpass
    clank = (np.sin(2 * np.pi * 430 * _t(hn / SR)) + 0.6 * np.sin(2 * np.pi * 430 * 2.4 * _t(hn / SR)))
    clank *= env_perc(hn, 0.0008, 0.05, 1.2)
    wood = lowpass(noise(hn), 1200) * env_perc(hn, 0.0008, 0.03) * 0.5
    x = whoosh * 0.4
    place(x, (clank * 0.5 + wood) * 0.9, hit_at)
    place(x, click(hn, 1500, 4000, 0.005, 0.014, 0.35), hit_at)
    x = highpass(x, 150.0)
    return soft_clip(x, 1.3)

def melee_cortante(variant=0):
    """Espada/machete: corte largo y limpio + 'shing' metalico. Medios-agudos. ~160 ms."""
    dur = 0.16
    n = int(SR * dur)
    hit_at = int(n * 0.45)
    # corte largo: barrido de banda descendente, mas 'liso' que el melee ligero
    slice_ = bandpass(noise(n), 1800, 6500) * env_ar(n, 0.03, 0.09, 0.7)
    slice_ *= np.linspace(0.6, 1.0, n)
    # shing: parcial agudo metalico con cola cortita
    hn = n - hit_at
    shing = (np.sin(2 * np.pi * 3200 * _t(hn / SR)) + 0.5 * np.sin(2 * np.pi * 4800 * _t(hn / SR)))
    shing *= env_perc(hn, 0.0006, 0.06) * 0.4
    body = bandpass(noise(hn), 600, 2500) * env_perc(hn, 0.0005, 0.025) * 0.5
    x = slice_ * 0.5
    place(x, (shing + body) * 0.8, hit_at)
    x = highpass(x, 400.0)
    return soft_clip(x, 1.2)

# ================================================================= JUGADOR

def player_hurt(variant=0):
    """Recibir dano: corto, grave-medio, desagradable pero breve (~200 ms)."""
    dur = 0.20
    n = int(SR * dur)
    tone = sine_sweep(dur, 300 - 40 * variant, 150) * env_perc(n, 0.003, 0.10, 1.2)
    tone += 0.4 * sine_sweep(dur, 150 - 20 * variant, 80) * env_perc(n, 0.003, 0.09)
    grit = bandpass(noise(n), 200, 1300) * env_perc(n, 0.002, 0.06) * 0.5
    x = highpass(tone * 0.8 + grit + click(n, 800, 2500, 0.004, 0.015, 0.3), 85.0)
    return soft_clip(x, 1.4)

def player_death():
    """Morir: descenso largo y triste, se desinfla (~850 ms). Evento raro."""
    dur = 0.85
    n = int(SR * dur)
    tone = sine_sweep(dur, 330, 68) * env_perc(n, 0.01, 0.55)
    tone += 0.4 * sine_sweep(dur, 165, 42) * env_perc(n, 0.01, 0.5)
    tone += 0.15 * sine_sweep(dur, 495, 100) * env_perc(n, 0.01, 0.4)
    air = lowpass(noise(n), 1200) * env_ar(n, 0.05, 0.55, 0.5) * 0.14
    x = highpass(tone * 0.8 + air, 55.0)
    return soft_clip(x, 1.15)

# ================================================================= PICKUPS / UI
# Moneda y XP: al jugador le gustan pero sonaban ASPERAS -> ataque suave + brillo.

def coin(variant=0):
    """Moneda: 'ting' metalico corto y BRILLANTE (campanita), dos tonos. ~180 ms.
    Ataque suavizado (no click aspero) + un armonico de brillo agradable."""
    dur = 0.18
    n = int(SR * dur)
    f1, f2 = (1200.0, 1800.0) if variant == 0 else (1350.0, 2020.0)
    split = int(n * 0.38)
    x = np.zeros(n)
    # dos golpes de campanita: cada uno con parciales de campana (brillo, no aspereza)
    def bell(nn, f):
        s = (np.sin(2 * np.pi * f * _t(nn / SR))
             + 0.5 * np.sin(2 * np.pi * f * 2.0 * _t(nn / SR))
             + 0.25 * np.sin(2 * np.pi * f * 3.01 * _t(nn / SR)))
        return s * env_perc(nn, attack=0.004, decay=0.11, curve=1.1)   # ataque SUAVE
    x[:split] += bell(split, f1)
    x[split:] += bell(n - split, f2) * 1.05
    # brillo: shimmer agudo suave y detuneado, pasado por lowpass para no picar
    shimmer = (np.sin(2 * np.pi * f2 * 2.0 * _t(dur)) + 0.6 * np.sin(2 * np.pi * f2 * 3.0 * _t(dur)))
    shimmer *= env_perc(n, attack=0.006, decay=0.09) * 0.18
    x = x + lowpass(shimmer, 9000.0)
    x = highpass(x, 500.0)
    x = lowpass(x, 12000.0)                          # recorta el filo aspero de arriba
    return x

def xp_gem(variant=0):
    """Gema XP: blip suave y cortisimo que sube, con brillo. ~100 ms. Muy frecuente."""
    dur = 0.10
    n = int(SR * dur)
    f0 = 640 + 40 * variant
    x = sine_sweep(dur, f0, f0 * 1.5) * env_perc(n, attack=0.005, decay=0.07, curve=1.1)
    x += 0.35 * sine_sweep(dur, f0 * 2, f0 * 3) * env_perc(n, attack=0.006, decay=0.05) * 1.0
    x += 0.12 * sine_sweep(dur, f0 * 3, f0 * 4.5) * env_perc(n, 0.006, 0.04)   # brillo
    x = highpass(x, 300.0)
    x = lowpass(x, 11000.0)                          # sin aspereza en el tope
    return x

def level_up():
    """Subir de nivel = POWER-UP: subidon ascendente, brillante y CORTO (~500 ms).
    No un arpegio lento: un 'whoosh' de energia que sube + resolucion brillante con
    chispa. Uno de los mejores momentos del juego -> se tiene que sentir el subidon."""
    dur = 0.50
    n = int(SR * dur)
    # 1) WHOOSH ASCENDENTE: barrido de tono que sube (energia juntandose), con armonicos
    up = 0.28   # los primeros 280 ms suben
    un = int(SR * up)
    rise = (sine_sweep(up, 300, 1150) + 0.5 * sine_sweep(up, 600, 2300)
            + 0.25 * sine_sweep(up, 900, 3450))
    rise *= np.linspace(0.15, 1.0, un) ** 1.5 * env_ar(un, 0.02, 0.04, 1.0)
    # chispa de ruido que sube con el whoosh (aire brillante)
    spark = highpass(noise(un), 4000) * np.linspace(0.0, 0.5, un) * 0.3
    x = np.zeros(n)
    place(x, (rise * 0.6 + spark), 0)
    # 2) RESOLUCION: acorde mayor brillante que "estalla" al llegar arriba (Do-Mi-Sol agudo)
    hit = int(SR * (up - 0.02))
    cn = n - hit
    chord = np.zeros(cn)
    for f in [1046.5, 1318.5, 1568.0, 2093.0]:
        chord += np.sin(2 * np.pi * f * _t(cn / SR)) + 0.35 * np.sin(2 * np.pi * f * 2 * _t(cn / SR))
    chord *= env_perc(cn, attack=0.003, decay=0.16, curve=1.1) * 0.5
    ding = click(cn, 3000, 8000, dur=0.006, decay=0.02, amp=0.4)   # chispa del estallido
    place(x, chord + ding, hit)
    x = highpass(x, 250.0)
    x = lowpass(x, 14000.0)
    return soft_clip(x, 1.2)

def shop_buy():
    """Comprar = CAJA REGISTRADORA: 'ka-ching' cortito pero inconfundible (~240 ms).
    Chunk mecanico del cajon + campanita metalica brillante (la campana de la caja)."""
    dur = 0.24
    n = int(SR * dur)
    x = np.zeros(n)
    # 1) CHUNK del cajon/teclas: golpe mecanico corto (madera/metal), transiente + cuerpo bajo
    chunk = (sine_sweep(0.03, 240, 90) * env_perc(int(SR * 0.03), 0.0006, 0.02, 1.2) * 0.7
             + bandpass(noise(int(SR * 0.03)), 800, 3500) * env_perc(int(SR * 0.03), 0.0004, 0.012) * 0.5)
    place(x, chunk, 0)
    # 2) CAMPANITA (ding! de la caja): campana metalica inarmonica, brillante, ~150 ms
    at = int(SR * 0.045)
    bn = n - at
    f = 1900.0
    bell = (np.sin(2 * np.pi * f * _t(bn / SR))
            + 0.7 * np.sin(2 * np.pi * f * 2.76 * _t(bn / SR))   # parciales de campana (inarmonicos)
            + 0.4 * np.sin(2 * np.pi * f * 5.40 * _t(bn / SR))
            + 0.2 * np.sin(2 * np.pi * f * 8.93 * _t(bn / SR)))
    bell *= env_perc(bn, attack=0.001, decay=0.11, curve=1.1)
    place(x, bell * 0.55, at)
    x = highpass(x, 200.0)
    x = lowpass(x, 13500.0)
    return soft_clip(x, 1.15)

def wave_complete():
    """Fin de ronda = LOGRO SUTIL: brillo corto, agradable, NADA estridente (~320 ms).
    Suena ~20x por run -> tiene que acompanar, no protagonizar. Dos notas que suben
    (una tercera mayor) con campanita suave y una chispa muy leve."""
    dur = 0.32
    n = int(SR * dur)
    x = np.zeros(n)
    def bell(nn, f, amp):
        s = (np.sin(2 * np.pi * f * _t(nn / SR))
             + 0.45 * np.sin(2 * np.pi * f * 2 * _t(nn / SR))
             + 0.18 * np.sin(2 * np.pi * f * 3.01 * _t(nn / SR)))
        return s * env_perc(nn, attack=0.006, decay=0.13, curve=1.1) * amp   # ataque suave
    split = int(n * 0.32)
    place(x, bell(n - split, 1046.5, 0.9), split)     # Do agudo (2da nota, la que "resuelve")
    place(x, bell(n, 830.6, 0.7), 0)                  # Mi (1ra nota, mas suave)
    # chispa muy leve arriba (brillo agradable, no aspero)
    spark = lowpass(highpass(noise(n), 5000), 11000) * env_perc(n, 0.01, 0.06) * 0.10
    x = x + spark
    x = highpass(x, 400.0)
    x = lowpass(x, 12000.0)
    return x * 0.9

def tier_up():
    """Escalon de categoria = MEJORA/REFUERZO: la build crece. Distinto a la compra y
    un poco mas IMPORTANTE (~520 ms). Swell ascendente con cuerpo (quinta de poder) +
    acorde brillante que resuelve arriba. Mas sustancia que el 'ka-ching' de compra."""
    dur = 0.52
    n = int(SR * dur)
    x = np.zeros(n)
    # 1) SWELL de refuerzo: dos tonos (quinta: raiz + 3:2) que crecen desde abajo -> potencia
    sw = 0.30
    sn = int(SR * sw)
    root = 392.0   # Sol
    swell = (np.sin(2 * np.pi * root * _t(sw))
             + 0.8 * np.sin(2 * np.pi * root * 1.5 * _t(sw))     # quinta -> "power chord"
             + 0.4 * np.sin(2 * np.pi * root * 2 * _t(sw))
             + 0.2 * np.sin(2 * np.pi * root * 3 * _t(sw)))
    swell *= np.linspace(0.1, 1.0, sn) ** 1.3 * env_ar(sn, 0.03, 0.06, 1.0)
    place(x, swell * 0.5, 0)
    # 2) RESOLUCION brillante arriba (acorde mayor una octava+ arriba) -> "subio de nivel la build"
    at = int(SR * (sw - 0.03))
    cn = n - at
    chord = np.zeros(cn)
    for f in [784.0, 987.8, 1174.7, 1568.0]:          # Sol-Si-Re-Sol (mayor, brillante)
        chord += np.sin(2 * np.pi * f * _t(cn / SR)) + 0.3 * np.sin(2 * np.pi * f * 2 * _t(cn / SR))
    chord *= env_perc(cn, attack=0.004, decay=0.18, curve=1.1) * 0.42
    sparkle = highpass(noise(cn), 4500) * env_perc(cn, 0.002, 0.05) * 0.14
    place(x, chord + sparkle, at)
    x = highpass(x, 180.0)
    x = lowpass(x, 13500.0)
    return soft_clip(x, 1.15)

def wave_start():
    """Inicio de ronda: swell telegrafico grave + tambor (~600 ms)."""
    dur = 0.6
    n = int(SR * dur)
    horn = (sine_sweep(dur, 110, 165) + 0.5 * sine_sweep(dur, 220, 330)
            + 0.25 * sine_sweep(dur, 330, 495)) * env_ar(n, 0.12, 0.32, 1.0)
    drum_n = int(SR * 0.14)
    drum = sine_sweep(0.14, 165, 55) * env_perc(drum_n, 0.001, 0.09, 1.2)
    drum += lowpass(noise(drum_n), 450) * env_perc(drum_n, 0.001, 0.06) * 0.5
    x = horn * 0.5
    place(x, drum * 0.9, 0)
    return soft_clip(highpass(x, 45.0), 1.1)

# ---------- registro de salida ----------

BUILDERS = {
    "enemigos": [
        ("muerte_1", lambda: death_pop(340, 0.085, 3200, 0.5, 0.00, "normal")),
        ("muerte_2", lambda: death_pop(300, 0.075, 2800, 0.7, 0.05, "aguado")),
        ("muerte_3", lambda: death_pop(420, 0.095, 3600, 0.3, -0.05, "seco")),
        ("muerte_4", lambda: death_pop(360, 0.105, 3000, 0.55, 0.02, "crujido")),
        ("muerte_gorda", death_gorda),
        ("impacto_1", lambda: impact(0)),
        ("impacto_2", lambda: impact(1)),
        ("impacto_3", lambda: impact(2)),
    ],
    "armas": [
        ("melee_ligero_a", lambda: melee_ligero(0)),
        ("melee_ligero_b", lambda: melee_ligero(1)),
        ("melee_pesado_a", lambda: melee_pesado(0)),
        ("melee_pesado_b", lambda: melee_pesado(1)),
        ("melee_granja_a", lambda: melee_granja(0)),
        ("melee_granja_b", lambda: melee_granja(1)),
        ("melee_cortante_a", lambda: melee_cortante(0)),
        ("melee_cortante_b", lambda: melee_cortante(1)),
        ("pistola_a", lambda: pistola(0)),
        ("pistola_b", lambda: pistola(1)),
        ("rifle_semiauto_a", lambda: rifle_semiauto(0)),
        ("rifle_semiauto_b", lambda: rifle_semiauto(1)),
        ("rifle_cerrojo_a", lambda: rifle_cerrojo(0)),
        ("rifle_cerrojo_b", lambda: rifle_cerrojo(1)),
        ("subfusil_a", lambda: subfusil(0)),
        ("subfusil_b", lambda: subfusil(1)),
        ("ametralladora_a", lambda: ametralladora(0)),
        ("ametralladora_b", lambda: ametralladora(1)),
        ("escopeta_a", lambda: escopeta(0)),
        ("escopeta_b", lambda: escopeta(1)),
        ("francotirador_a", lambda: francotirador(0)),
        ("francotirador_b", lambda: francotirador(1)),
        ("explosivo_a", lambda: explosivo(0)),
        ("explosivo_b", lambda: explosivo(1)),
        ("energia_a", lambda: energia(0)),
        ("energia_b", lambda: energia(1)),
        ("improvisado_a", lambda: improvisado(0)),
        ("improvisado_b", lambda: improvisado(1)),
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
        ("ronda_completa", wave_complete),
        ("escalon", tier_up),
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
