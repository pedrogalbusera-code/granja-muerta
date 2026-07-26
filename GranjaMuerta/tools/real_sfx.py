#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
real_sfx.py — STAGING de SONIDOS REALES (fase 22.B). Reemplaza a make_sfx.py:
YA NO SE SINTETIZA audio. Este script arma un directorio raw espejando la
estructura de assets/audio, poblándolo con:
  - archivos REALES de packs CC0 de Kenney (copiados tal cual), y
  - un ÚNICO disparo limpio extraído de grabaciones reales de armas (CC-BY).
Después `normalize_audio.py <raw> assets/audio` empareja loudness, recorta
silencios y convierte a .ogg (el sistema de familias/pitch/mezcla NO cambia,
solo los archivos).

Fuentes (ver LICENCIA.txt): Kenney.nl (CC0) + "Gunshot Sounds" de Vincent
Sevedge en OpenGameArt (CC-BY 3.0, solo las 12 armas de fuego).

Uso:  python tools/real_sfx.py <dir_descargas> [dir_staging]
  <dir_descargas> = carpeta con kenney_*/ y guns/ (sounds/*.wav, *_*.wav)
"""
import os, sys, shutil, glob, subprocess, tempfile
import numpy as np
from scipy.io import wavfile
from scipy import signal

SR = 44100

# ---------- carga / helpers ----------

def load_mono(path):
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False); tmp.close()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), tmp.name], check=True)
    _, d = wavfile.read(tmp.name); os.unlink(tmp.name)
    d = d.astype(np.float64)
    if d.dtype.kind in "iu":
        pass
    m = np.max(np.abs(d))
    return d / m if m > 0 else d

def highpass(x, lo):
    b, a = signal.butter(2, max(20, lo) / (SR / 2), btype="high")
    return signal.filtfilt(b, a, x)

def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    m = np.max(np.abs(x))
    x = x / m * 0.97 if m > 0 else x
    wavfile.write(path, SR, np.clip(x, -1, 1).astype(np.float32))

def find_shots(x, thresh=0.30, min_sep=0.18, smooth=0.004):
    """Devuelve los onsets (índices) de los disparos, ordenados por tiempo."""
    env = np.abs(x)
    w = max(1, int(SR * smooth))
    env = np.convolve(env, np.ones(w) / w, "same")
    onsets = []
    last = -10 ** 9
    i = 0
    while i < len(env):
        if env[i] > thresh and i - last > int(SR * min_sep):
            # retrocede al verdadero arranque del transiente
            j = i
            while j > 0 and env[j] > thresh * 0.25 and i - j < int(SR * 0.02):
                j -= 1
            onsets.append(j)
            last = i
            i += int(SR * min_sep)
        else:
            i += 1
    return onsets

def truncate(x, max_ms, fade_ms=15.0):
    """Recorta a los primeros max_ms con fade-out (para sonidos reales largos:
    el pop de muerte tiene que ser cortísimo, no un 'slime' de 4 segundos)."""
    n = int(SR * max_ms / 1000.0)
    if n >= len(x):
        return x
    clip = x[:n].copy()
    fn = min(int(SR * fade_ms / 1000.0), len(clip) // 3)
    if fn > 0:
        clip[-fn:] *= np.linspace(1.0, 0.0, fn)
    return clip

def extract_shot(x, onset, dur, pre=0.010, hp=70.0, fade=0.03):
    """Recorta UN disparo: [onset-pre, onset+dur], highpass, fade-out, normaliza."""
    a = max(0, onset - int(SR * pre))
    b = min(len(x), onset + int(SR * dur))
    clip = x[a:b].copy()
    clip = highpass(clip, hp)
    fn = min(int(SR * fade), len(clip) // 3)
    if fn > 0:
        clip[-fn:] *= np.linspace(1.0, 0.0, fn)
    fa = min(int(SR * 0.002), len(clip) // 4)
    if fa > 0:
        clip[:fa] *= np.linspace(0.0, 1.0, fa)
    return clip

# ---------- fuentes ----------

def kenney(dl, pack, name):
    return os.path.join(dl, "kenney_" + pack, "Audio", name + ".ogg")

# Mapa target -> fuente. ("k", pack, name) = archivo Kenney tal cual (CC0).
# ("g", gunfile, shot_index, dur, hp) = disparo real extraído (CC-BY).
GUN = lambda f, i, dur, hp=70.0: ("g", f, i, dur, hp)
MAP = {
    # --- ENEMIGOS: muerte = splat húmedo cortísimo (slime recortado + impact soft) ---
    "enemigos/muerte_1":     ("k", "sci-fi-sounds", "slime_000", 175),   # splat húmedo (recortado)
    "enemigos/muerte_2":     ("k", "impact-sounds", "impactSoft_medium_000", 160),
    "enemigos/muerte_3":     ("k", "impact-sounds", "impactSoft_medium_002", 160),
    "enemigos/muerte_4":     ("k", "sci-fi-sounds", "slime_001", 175),   # otra variante húmeda (recortada)
    "enemigos/muerte_gorda": ("k", "impact-sounds", "impactSoft_heavy_001", 240),
    "enemigos/impacto_1":    ("k", "impact-sounds", "impactGeneric_light_000"),
    "enemigos/impacto_2":    ("k", "impact-sounds", "impactGeneric_light_002"),
    "enemigos/impacto_3":    ("k", "impact-sounds", "impactGeneric_light_004"),
    # --- JUGADOR ---
    "jugador/hurt_1":        ("k", "impact-sounds", "impactPunch_medium_000"),
    "jugador/hurt_2":        ("k", "impact-sounds", "impactPunch_heavy_001"),
    "jugador/muerte":        ("k", "sci-fi-sounds", "lowFrequency_explosion_000"),
    # --- PICKUPS: monedas reales (rpg) + pluck cálido (interface) ---
    "pickups/moneda_1":      ("k", "rpg-audio", "handleCoins", 360),
    "pickups/moneda_2":      ("k", "interface-sounds", "confirmation_003"),
    "pickups/xp_1":          ("k", "interface-sounds", "pluck_001"),
    "pickups/xp_2":          ("k", "interface-sounds", "pluck_002"),
    # --- UI / META ---
    "ui/level_up":           ("k", "digital-audio", "powerUp1"),        # power-up ascendente
    "ui/comprar":            ("k", "rpg-audio", "handleCoins2"),        # monedas = compra (ver nota caja registradora)
    "ui/ronda_inicio":       ("k", "impact-sounds", "impactBell_heavy_000", 900),  # gong = arranca la ronda
    "ui/ronda_completa":     ("k", "interface-sounds", "confirmation_002"),   # logro sutil
    "ui/escalon":            ("k", "digital-audio", "powerUp5"),        # refuerzo (distinto a level_up)
    # --- MELEE (Kenney rpg/impact) ---
    "armas/melee_ligero_a":  ("k", "rpg-audio", "knifeSlice", 280),
    "armas/melee_ligero_b":  ("k", "rpg-audio", "knifeSlice2", 280),
    "armas/melee_pesado_a":  ("k", "rpg-audio", "chop", 300),
    "armas/melee_pesado_b":  ("k", "impact-sounds", "impactWood_heavy_000"),
    "armas/melee_granja_a":  ("k", "impact-sounds", "impactWood_medium_000"),
    "armas/melee_granja_b":  ("k", "impact-sounds", "impactPlank_medium_000"),
    "armas/melee_cortante_a":("k", "rpg-audio", "knifeSlice2", 320),
    "armas/melee_cortante_b":("k", "impact-sounds", "impactMetal_light_002"),
    # --- ARMAS DE FUEGO (disparos reales extraídos; CC-BY) ---
    "armas/pistola_a":       GUN("cz", 0, 0.22, 95),
    "armas/pistola_b":       GUN("cz", 2, 0.22, 95),
    "armas/rifle_semiauto_a":GUN("sks", 0, 0.26, 80),
    "armas/rifle_semiauto_b":GUN("sks", 4, 0.26, 80),
    "armas/rifle_cerrojo_a": GUN("mosin", 0, 0.42, 60),
    "armas/rifle_cerrojo_b": GUN("mosin", 2, 0.42, 60),
    "armas/subfusil_a":      GUN("sks", 1, 0.16, 110),
    "armas/subfusil_b":      GUN("cz", 1, 0.16, 110),
    "armas/ametralladora_a": GUN("sks", 2, 0.20, 70),
    "armas/ametralladora_b": GUN("mosin", 1, 0.22, 65),
    "armas/escopeta_a":      GUN("shotty", 0, 0.34, 55),
    "armas/escopeta_b":      GUN("shotty", 1, 0.34, 55),
    "armas/francotirador_a": GUN("mosin", 3, 0.50, 55),
    "armas/francotirador_b": GUN("mosin", 4, 0.50, 55),
    # --- EXPLOSIVO / ENERGIA / IMPROVISADO (Kenney sci-fi/interface) ---
    "armas/explosivo_a":     ("k", "sci-fi-sounds", "explosionCrunch_000"),
    "armas/explosivo_b":     ("k", "sci-fi-sounds", "explosionCrunch_002"),
    "armas/energia_a":       ("k", "sci-fi-sounds", "laserSmall_000"),
    "armas/energia_b":       ("k", "sci-fi-sounds", "laserLarge_000"),
    "armas/improvisado_a":   ("k", "interface-sounds", "glass_001"),
    "armas/improvisado_b":   ("k", "impact-sounds", "impactGlass_light_000"),
}

def gun_path(dl, name):
    for cand in [os.path.join(dl, "guns", "sounds", name + ".wav"),
                 os.path.join(dl, "guns", name + ".wav")]:
        if os.path.exists(cand):
            return cand
    return None

def main():
    dl = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.environ.get("TEMP", "/tmp"), "gm_real_raw")
    if os.path.isdir(out):
        shutil.rmtree(out)
    # cache de disparos por arma (extrae todos los onsets una vez)
    guncache = {}
    def shots_for(name):
        if name not in guncache:
            p = gun_path(dl, name)
            x = load_mono(p)
            sep = 0.10 if name == "shotty" else 0.18
            guncache[name] = (x, find_shots(x, min_sep=sep))
        return guncache[name]

    n = 0
    warn = []
    for target, src in MAP.items():
        dst_dir = os.path.join(out, os.path.dirname(target))
        os.makedirs(dst_dir, exist_ok=True)
        if src[0] == "k":
            pack, name = src[1], src[2]
            max_ms = src[3] if len(src) > 3 else 0
            sp = kenney(dl, pack, name)
            if not os.path.exists(sp):
                warn.append("FALTA kenney: %s (%s)" % (sp, target)); continue
            if max_ms > 0:                       # recorta sonidos largos (pop de muerte, etc.)
                write_wav(os.path.join(out, target + ".wav"), truncate(load_mono(sp), max_ms))
            else:
                shutil.copyfile(sp, os.path.join(out, target + ".ogg"))
        else:
            _, gname, idx, dur, hp = src
            x, onsets = shots_for(gname)
            if idx >= len(onsets):
                warn.append("FALTA disparo %s[%d] (solo %d) -> %s" % (gname, idx, len(onsets), target))
                idx = len(onsets) - 1
            clip = extract_shot(x, onsets[idx], dur, hp=hp)
            write_wav(os.path.join(out, target + ".wav"), clip)
        n += 1
    for w in warn:
        print("  WARN:", w)
    print("real_sfx: %d staged -> %s" % (n, out))

if __name__ == "__main__":
    main()
