#!/usr/bin/env python3
"""
audit_cream.py (Fase 16-9) — Auditoría de fondo crema RESIDUAL en los sprites ya
recortados. Reporta, por PNG, cuántos píxeles OPACOS siguen siendo del color crema
del fondo (o un halo claro/beige). Lista solo los que fallan para repararlos.

Criterio: píxel opaco (alpha>200) cuyo color está cerca del crema de referencia
(distancia RGB < TOL) y es CLARO (luma alta) y POCO saturado. Un highlight blanco
puro o un objeto de color propio no cae en la ventana estrecha del crema/beige.

No juzga el mapa (vallas/piso/animales) salvo que se pida: esos ya están OK.

Uso:  python tools/audit_cream.py            # enemigos + iconos
      python tools/audit_cream.py --all      # + mapa (solo para mirar)
"""
import os, sys, glob
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Crema del fondo de las hojas de referencia (medido en sus bordes ~ (233,228,213)).
CREAM = np.array([233.0, 228.0, 213.0])
TOL = 26.0          # distancia RGB al crema para contar como "residuo"
LUMA_MIN = 190.0    # el crema es claro; descarta medios/oscuros
SAT_MAX = 0.16      # el crema es casi gris-cálido; descarta colores saturados
FLAG_PX = 60        # a partir de acá se reporta como sospechoso


def sat(rgb):
    mx = rgb.max(axis=2); mn = rgb.min(axis=2)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1.0), 0.0)


def cream_pixels(path):
    im = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32)
    if im.shape[2] < 4:
        return 0, 0
    rgb = im[:, :, :3]; a = im[:, :, 3]
    luma = rgb.mean(axis=2)
    dist = np.sqrt(((rgb - CREAM) ** 2).sum(axis=2))
    opaque = a > 200
    creamish = opaque & (dist < TOL) & (luma > LUMA_MIN) & (sat(rgb) < SAT_MAX)
    return int(creamish.sum()), int(opaque.sum())


def audit(paths, label):
    print(f"\n===== {label} =====")
    flagged = []
    for p in sorted(paths):
        n, tot = cream_pixels(p)
        frac = (n / tot * 100.0) if tot else 0.0
        if n >= FLAG_PX:
            flagged.append((n, frac, os.path.basename(p)))
    flagged.sort(reverse=True)
    if not flagged:
        print("  (sin residuo de crema detectable)")
    for n, frac, name in flagged:
        print(f"  {name:32s} crema~{n:5d}px ({frac:.1f}% del sprite)")
    return [f[2] for f in flagged]


def main():
    groups = {
        "ENEMIGOS": glob.glob(os.path.join(ROOT, "assets", "sprites", "enemigo_*.png")),
        "ICONOS ARMAS": glob.glob(os.path.join(ROOT, "assets", "iconos", "arma_*.png")),
        "ICONOS ARTEFACTOS": glob.glob(os.path.join(ROOT, "assets", "iconos", "artefacto_*.png")),
    }
    if "--all" in sys.argv:
        groups["MAPA (solo mirar, NO tocar)"] = glob.glob(os.path.join(ROOT, "assets", "sprites", "mapa", "*.png"))
    total = []
    for label, paths in groups.items():
        total += audit(paths, label)
    print(f"\n== {len(total)} sprites con residuo de crema ==")


if __name__ == "__main__":
    main()
