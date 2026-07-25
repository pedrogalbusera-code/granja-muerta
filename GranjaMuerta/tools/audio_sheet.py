#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
audio_sheet.py — Hoja de contacto visual de los SFX (forma de onda + banda de
frecuencia). Sirve de evidencia de la fase 19.G: muestra que cada sonido cae en
su banda (el "slotting de frecuencias" de SONIDOS.md) y que los pops son cortos.

Uso:  python tools/audio_sheet.py  [assets/audio]  [salida.png]
"""
import os, sys, glob, subprocess, tempfile
import numpy as np
from scipy.io import wavfile
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

SR = 44100

ORDER = [  # (carpeta/archivo sin ext, etiqueta)
    ("enemigos/muerte_1", "muerte 1"), ("enemigos/muerte_2", "muerte 2"),
    ("enemigos/muerte_3", "muerte 3"), ("enemigos/muerte_gorda", "muerte GORDA"),
    ("enemigos/impacto_1", "impacto"),
    # --- las 14 familias de armas (una variante c/u) ---
    ("armas/pistola_a", "pistola (seca)"),
    ("armas/rifle_semiauto_a", "rifle semiauto"),
    ("armas/rifle_cerrojo_a", "rifle cerrojo"),
    ("armas/subfusil_a", "subfusil (chico)"),
    ("armas/ametralladora_a", "ametralladora"),
    ("armas/escopeta_a", "escopeta (BOOM)"),
    ("armas/francotirador_a", "francotirador (cola)"),
    ("armas/explosivo_a", "explosivo"),
    ("armas/energia_a", "energia"),
    ("armas/improvisado_a", "improvisado"),
    ("armas/melee_ligero_a", "melee ligero"),
    ("armas/melee_pesado_a", "melee pesado"),
    ("armas/melee_granja_a", "melee granja"),
    ("armas/melee_cortante_a", "melee cortante"),
    # --- jugador / pickups / UI ---
    ("jugador/hurt_1", "jugador dano"), ("jugador/muerte", "jugador muere"),
    ("pickups/moneda_1", "moneda"), ("pickups/xp_1", "gema XP"),
    ("ui/level_up", "subir nivel (power-up)"), ("ui/comprar", "comprar (caja reg.)"),
    ("ui/escalon", "escalon categoria"), ("ui/ronda_completa", "ronda completada"),
    ("ui/ronda_inicio", "inicio ronda"),
]

def load(path):
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False); tmp.close()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), tmp.name], check=True)
    sr, d = wavfile.read(tmp.name); os.unlink(tmp.name)
    return d.astype(np.float64) / 32768.0

def centroid_band(x):
    """Banda dominante aproximada (percentiles de energia espectral) en Hz."""
    X = np.abs(np.fft.rfft(x * np.hanning(len(x))))
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    e = X ** 2
    if e.sum() < 1e-12:
        return 0, 0, 0
    c = np.cumsum(e) / e.sum()
    lo = f[np.searchsorted(c, 0.15)]
    hi = f[np.searchsorted(c, 0.85)]
    cen = (f * e).sum() / e.sum()
    return lo, cen, hi

def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    out = sys.argv[2] if len(sys.argv) > 2 else "audio_sheet.png"
    items = [(p, l) for p, l in ORDER if os.path.exists(os.path.join(root, p + ".ogg"))]
    n = len(items)
    cols = 2
    rows = (n + cols - 1) // cols
    fig, axes = plt.subplots(rows, cols * 2, figsize=(15, 1.5 * rows),
                             gridspec_kw={"width_ratios": [3, 2] * cols})
    fig.suptitle("Granja Muerta — SFX (fase 19.G-fix): forma de onda + banda de frecuencia (slotting anti-barro)",
                 fontsize=13, y=0.997)
    for i, (rel, label) in enumerate(items):
        x = load(os.path.join(root, rel + ".ogg"))
        dur = len(x) / SR * 1000
        lo, cen, hi = centroid_band(x)
        r = i // cols; cc = (i % cols) * 2
        # onda
        ax = axes[r][cc] if rows > 1 else axes[cc]
        t = np.arange(len(x)) / SR * 1000
        ax.plot(t, x, lw=0.5, color="#2a6f4f")
        ax.set_ylim(-1.05, 1.05); ax.set_yticks([])
        ax.set_title("%s  (%.0f ms)" % (label, dur), fontsize=9, loc="left")
        ax.tick_params(labelsize=6)
        # espectro (banda)
        axf = axes[r][cc + 1] if rows > 1 else axes[cc + 1]
        X = np.abs(np.fft.rfft(x * np.hanning(len(x))))
        f = np.fft.rfftfreq(len(x), 1.0 / SR)
        axf.semilogx(np.clip(f, 20, None), X / max(X.max(), 1e-9), lw=0.6, color="#7a4a2a")
        axf.axvspan(lo, hi, color="#e0b060", alpha=0.35)
        axf.set_xlim(80, 20000); axf.set_yticks([])
        axf.set_title("banda ~%d–%d Hz (c=%d)" % (lo, hi, cen), fontsize=7, loc="left")
        axf.tick_params(labelsize=6)
    # apaga ejes sobrantes
    for j in range(n, rows * cols):
        r = j // cols; cc = (j % cols) * 2
        for k in (cc, cc + 1):
            (axes[r][k] if rows > 1 else axes[k]).axis("off")
    plt.tight_layout(rect=[0, 0, 1, 0.985])
    plt.savefig(out, dpi=110)
    print("audio_sheet -> %s  (%d sonidos)" % (out, n))

if __name__ == "__main__":
    main()
