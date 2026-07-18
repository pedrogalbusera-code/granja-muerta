#!/usr/bin/env python3
"""
contact_sheet_mapa.py — Hoja de contactos del MAPA (Fase 15 / A2).

Toma TODAS las piezas de assets/sprites/mapa/ (menos el piso full-bleed) y las
pone en grilla sobre fondo OSCURO (#2a2a2a) a escala 2x, con el nombre de archivo
bajo cada una. Sobre ese fondo cualquier crema/halo residual canta al instante.
Es el criterio de aceptación que revisa Lau, no el arnés.

Uso:  python tools/contact_sheet_mapa.py
Salida: capturas_fase15/contact_sheet_mapa.png
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "sprites", "mapa")
OUT = os.path.join(ROOT, "..", "capturas_fase15", "contact_sheet_mapa.png")

BG = (42, 42, 42)          # #2a2a2a
CELL_MAX = 300             # lado máx. de cada pieza (2x del tamaño in-game ~0.2-0.4)
COLS = 4
PAD = 26                   # margen alrededor de cada pieza
LABEL_H = 34


def _font():
    for p in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\arial.ttf"):
        if os.path.exists(p):
            from PIL import ImageFont
            return ImageFont.truetype(p, 24)
    from PIL import ImageFont
    return ImageFont.load_default()


def build():
    # El piso es textura full-bleed (no lleva quitado de fondo) -> no va en la hoja.
    files = sorted(f for f in os.listdir(SRC)
                   if f.endswith(".png") and f != "piso.png")
    imgs = []
    for f in files:
        im = Image.open(os.path.join(SRC, f)).convert("RGBA")
        im.thumbnail((CELL_MAX, CELL_MAX), Image.LANCZOS)   # miniatura legible
        imgs.append((f, im))
    font = _font()

    cell_w = max(im.width for _, im in imgs) + PAD * 2
    cell_h = max(im.height for _, im in imgs) + PAD * 2 + LABEL_H
    rows = (len(imgs) + COLS - 1) // COLS
    W, H = cell_w * COLS, cell_h * rows
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)

    for i, (f, im) in enumerate(imgs):
        cx = (i % COLS) * cell_w
        cy = (i // COLS) * cell_h
        # centrado horizontal, anclado abajo (deja aire arriba, etiqueta abajo)
        ox = cx + (cell_w - im.width) // 2
        oy = cy + PAD + (cell_h - LABEL_H - PAD - im.height)
        sheet.paste(im, (ox, oy), im)
        name = f[:-4]
        try:
            tw = d.textlength(name, font=font)
        except Exception:
            tw = len(name) * 12
        d.text((cx + (cell_w - tw) // 2, cy + cell_h - LABEL_H + 4), name,
               fill=(255, 210, 90), font=font)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    sheet.save(OUT)
    print(f"{len(imgs)} piezas -> {OUT}  ({sheet.width}x{sheet.height})")


if __name__ == "__main__":
    build()
