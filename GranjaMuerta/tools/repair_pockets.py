#!/usr/bin/env python3
"""
repair_pockets.py (Fase 16-9) — Reparación de BOLSILLOS de crema encerrados que
quedaron en sprites ya recortados (el interior de la reja del carrito, el anillo
del karambit, la horquilla de la gomera, el hueco del asa de la regadera).

Como el fondo EXTERIOR ya está transparente, cualquier píxel OPACO que siga siendo
crema plano es, por construcción, un bolsillo interior de fondo -> se transparenta.
Protección (para no comerse metal/madera/brillos legítimos): solo se quita el píxel
si es del COLOR del crema (distancia estrecha), CLARO, POCO saturado y PLANO (sin
textura). Un brillo pintado o el metal claro tienen sat/textura y se conservan.

Uso:  python tools/repair_pockets.py arma_gomera artefacto_carrito ...
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CREAM = np.array([233.0, 228.0, 213.0])
COLOR_TOL = 34.0     # distancia RGB al crema
LUMA_MIN = 188.0
SAT_MAX = 0.15
VAR_MAX = float(os.environ.get("RP_VAR_MAX", "34.0"))   # varianza local (textura)


def _paths(name):
    for sub in ("iconos", "sprites"):
        p = os.path.join(ROOT, "assets", sub, name + ".png")
        if os.path.exists(p):
            return p
    return None


def _sat(rgb):
    mx = rgb.max(axis=2); mn = rgb.min(axis=2)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1.0), 0.0)


def repair(name):
    p = _paths(name)
    if p is None:
        print(f"[SKIP] no existe {name}"); return
    im = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32).copy()
    rgb = im[:, :, :3]; a = im[:, :, 3]
    luma = rgb.mean(axis=2)
    dist = np.sqrt(((rgb - CREAM) ** 2).sum(axis=2))
    loc_mean = ndimage.uniform_filter(luma, size=5)
    loc_var = ndimage.uniform_filter(luma * luma, size=5) - loc_mean ** 2
    flat = loc_var < VAR_MAX
    creamish = (a > 128) & (dist < COLOR_TOL) & (luma > LUMA_MIN) & (_sat(rgb) < SAT_MAX) & flat
    # Cierre morfológico: incorpora el fino anti-alias entre las rejas al bolsillo.
    kill = ndimage.binary_closing(creamish, iterations=1)
    kill = kill & (a > 40)
    n = int(kill.sum())
    if n == 0:
        print(f"[ok] {name}: sin bolsillos"); return
    # Feather de 1px: suaviza el borde nuevo para que no quede escalonado.
    a2 = a.copy()
    a2[kill] = 0.0
    soft = ndimage.uniform_filter(a2, size=3)
    edge = (~kill) & (ndimage.binary_dilation(kill) )
    a2 = np.where(edge, np.minimum(a2, soft), a2)
    im[:, :, 3] = a2
    Image.fromarray(np.clip(im, 0, 255).astype(np.uint8), "RGBA").save(p)
    print(f"[REPARADO] {name}: -{n}px de bolsillos crema")


if __name__ == "__main__":
    for nm in sys.argv[1:]:
        repair(nm)
