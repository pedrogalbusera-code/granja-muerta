#!/usr/bin/env python3
"""
segment.py — Detector automatico de piezas en una hoja de arte (Fase 11).

Las hojas de `referencias/` son items sueltos sobre fondo crema. En vez de
hand-boxear 25 hojas (frágil y ciego), detectamos las piezas como componentes
conexas del no-crema, las unimos si están pegadas (dilatación), filtramos ruido
por área y las ordenamos en orden de lectura (filas arriba->abajo, dentro de
cada fila izquierda->derecha).

Modo debug: dibuja las cajas NUMERADAS sobre la hoja para verificar a ojo el
mapeo contra la lista del prompt en PROMPTS_CANVA.md antes de recortar nada.

Uso:  python tools/segment.py "items granja A.jpeg" [--dilate 12] [--minarea 0.004]
"""

import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "..", "referencias")
DEBUG_OUT = os.path.join(ROOT, "..", "capturas_fase11", "debug_segmentacion")


def bg_color(rgb):
    border = np.concatenate([rgb[0:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3),
                             rgb[:, 0:6].reshape(-1, 3), rgb[:, -6:].reshape(-1, 3)])
    return np.median(border, axis=0)


def content_mask(rgb, tolerance=30):
    """True = pixel de item (no crema)."""
    bg = bg_color(rgb)
    dist = np.sqrt(((rgb.astype(np.int32) - bg) ** 2).sum(axis=2))
    m = dist >= tolerance
    # JPG: ruido de compresión -> limpiar motas sueltas
    m = ndimage.binary_opening(m, iterations=2)
    return m


def find_pieces(rgb, tolerance=30, dilate=12, min_area_frac=0.004, row_tol=0.12):
    """Devuelve [(x0,y0,x1,y1)] en orden de lectura."""
    H, W, _ = rgb.shape
    m = content_mask(rgb, tolerance)
    # Dilatar para unir partes de un mismo item (mango+hoja, cables, etc.)
    # OJO: scipy dilata HASTA CONVERGER si iterations<1 (todo se une). dilate=0 = sin dilatar.
    grown = ndimage.binary_dilation(m, iterations=dilate) if dilate >= 1 else m
    lab, n = ndimage.label(grown)
    boxes = []
    min_area = min_area_frac * H * W
    for i, sl in enumerate(ndimage.find_objects(lab), start=1):
        # La caja sale del mask REAL dentro de la componente (no del dilatado),
        # si no cada pieza queda inflada por `dilate` px y se pisan entre sí.
        real = m[sl] & (lab[sl] == i)
        if real.sum() < min_area:
            continue
        ys_r, xs_r = np.where(real)
        boxes.append([sl[1].start + int(xs_r.min()), sl[0].start + int(ys_r.min()),
                      sl[1].start + int(xs_r.max()) + 1, sl[0].start + int(ys_r.max()) + 1])
    # Orden de lectura: agrupar en filas por solape vertical del centro
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows, cur = [], []
    for b in boxes:
        cy = (b[1] + b[3]) / 2
        if cur and abs(cy - np.mean([(c[1] + c[3]) / 2 for c in cur])) > row_tol * H:
            rows.append(cur); cur = []
        cur.append(b)
    if cur:
        rows.append(cur)
    out = []
    for r in rows:
        r.sort(key=lambda b: (b[0] + b[2]) / 2)
        out.extend(r)
    return out


def debug_sheet(sheet, dilate=12, min_area=0.004, tolerance=30):
    path = os.path.join(REF, sheet)
    img = Image.open(path).convert("RGB")
    rgb = np.asarray(img)
    boxes = find_pieces(rgb, tolerance, dilate, min_area)
    vis = img.copy()
    d = ImageDraw.Draw(vis)
    for i, (x0, y0, x1, y1) in enumerate(boxes, start=1):
        d.rectangle([x0, y0, x1, y1], outline=(220, 20, 20), width=4)
        d.rectangle([x0, y0, x0 + 46, y0 + 46], fill=(220, 20, 20))
        d.text((x0 + 16, y0 + 12), str(i), fill=(255, 255, 255))
    os.makedirs(DEBUG_OUT, exist_ok=True)
    name = os.path.splitext(sheet)[0].replace(" ", "_") + "_seg.png"
    dst = os.path.join(DEBUG_OUT, name)
    vis.save(dst)
    print(f"{sheet}: {len(boxes)} piezas -> {dst}")
    for i, b in enumerate(boxes, start=1):
        print(f"   {i}: x{b[0]}-{b[2]} y{b[1]}-{b[3]}")
    return boxes


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = {}
    for a in sys.argv[1:]:
        if a.startswith("--dilate="): kw["dilate"] = int(a.split("=")[1])
        if a.startswith("--minarea="): kw["min_area"] = float(a.split("=")[1])
        if a.startswith("--tol="): kw["tolerance"] = int(a.split("=")[1])
    for sheet in args:
        debug_sheet(sheet, **kw)
