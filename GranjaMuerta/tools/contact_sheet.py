#!/usr/bin/env python3
"""
contact_sheet.py — Arma una lámina con TODOS los recortes sobre un damero, para
verificar a ojo el fondo transparente, los halos y los huecos (Fase 11).

Uso:  python tools/contact_sheet.py artefacto|arma|enemigo
"""
import os
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "..", "capturas_fase11", "debug_segmentacion")
DIRS = {"artefacto": "iconos", "arma": "iconos", "enemigo": "sprites"}


def build(prefix, cell=150, cols=10):
    src = os.path.join(ROOT, "assets", DIRS[prefix])
    files = sorted(f for f in os.listdir(src) if f.startswith(prefix + "_") and f.endswith(".png"))
    rows = (len(files) + cols - 1) // cols
    W, H = cols * cell, rows * (cell + 16)
    sheet = Image.new("RGB", (W, H), (40, 40, 46))
    # Damero: cualquier resto de crema/halo salta a la vista
    d = ImageDraw.Draw(sheet)
    for y in range(0, H, 10):
        for x in range(0, W, 10):
            if (x // 10 + y // 10) % 2 == 0:
                d.rectangle([x, y, x + 9, y + 9], fill=(58, 58, 66))
    for i, f in enumerate(files):
        im = Image.open(os.path.join(src, f)).convert("RGBA")
        im.thumbnail((cell - 10, cell - 10), Image.LANCZOS)
        cx = (i % cols) * cell + (cell - im.width) // 2
        cy = (i // cols) * (cell + 16) + (cell - im.height) // 2
        sheet.paste(im, (cx, cy), im)
        d.text(((i % cols) * cell + 4, (i // cols) * (cell + 16) + cell), f[len(prefix) + 1:-4][:22],
               fill=(255, 235, 160))
    os.makedirs(OUT, exist_ok=True)
    dst = os.path.join(OUT, f"contact_{prefix}.png")
    sheet.save(dst)
    print(f"{len(files)} {prefix} -> {dst}  ({sheet.width}x{sheet.height})")


if __name__ == "__main__":
    for p in (sys.argv[1:] or ["artefacto", "arma", "enemigo"]):
        build(p)
