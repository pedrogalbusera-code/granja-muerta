#!/usr/bin/env python3
"""Especímenes tipográficos de la mini-fase de identidad.

Genera dos PNG en capturas_tipografia/:
  1. display_compare.png  -> Rye vs Smokum lado a lado con TÍTULOS reales del juego
     (incluye tildes/ñ/¿¡ para probar el castellano argentino en las display).
  2. type_system.png      -> la asignación por rol completa (SC, serif, sans, display).

Usa los mismos .ttf que Godot, así la comparativa refleja lo que se ve en el juego.
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(__file__)
FONTS = os.path.join(HERE, "..", "assets", "fonts")
OUT = os.path.join(HERE, "..", "..", "capturas_tipografia")
os.makedirs(OUT, exist_ok=True)

# Paleta coherente con el juego (pergamino oscuro entintado).
BG = (26, 24, 20)
PANEL = (38, 33, 26)
INK = (232, 223, 200)
GOLD = (206, 160, 74)
GREEN = (110, 190, 120)
RED = (210, 90, 80)
SUB = (150, 140, 120)
LINE = (70, 62, 50)

def f(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)

def text_ink(d, xy, s, font, fill, anchor="la", outline=3, oc=(15, 12, 10)):
    """Texto con contorno de tinta (como el juego sobre el mundo)."""
    x, y = xy
    if outline:
        for dx in range(-outline, outline + 1):
            for dy in range(-outline, outline + 1):
                if dx * dx + dy * dy <= outline * outline:
                    d.text((x + dx, y + dy), s, font=font, fill=oc, anchor=anchor)
    d.text(xy, s, font=font, fill=fill, anchor=anchor)


def display_compare():
    W, H = 1280, 760
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    title = f("AlegreyaSans-Bold.ttf", 30)
    d.text((W // 2, 30), "TÍTULOS — Rye  vs  Smokum", font=title, fill=INK, anchor="ma")
    d.text((W // 2, 68), "las dos traen tildes, ñ y ¿¡ · elegí la de más carácter y legible",
           font=f("AlegreyaSans-Regular.ttf", 18), fill=SUB, anchor="ma")

    cols = [("Rye-Regular.ttf", "RYE", 60), ("Smokum-Regular.ttf", "SMOKUM", 320 + 60)]
    colw = W // 2
    d.line([(colw, 100), (colw, H - 30)], fill=LINE, width=2)

    samples = [
        ("GRANJA MUERTA", GOLD, 46),
        ("RONDA 7", INK, 40),
        ("¡VICTORIA!", GREEN, 44),
        ("MORISTE", RED, 44),
        ("EL CAPATAZ", INK, 36),
        ("¿ÑOQUIS? ¡SÍ!", INK, 34),
    ]
    for ci, (fname, label, _) in enumerate(cols):
        cx = ci * colw + colw // 2
        d.text((cx, 112), label, font=f("AlegreyaSans-Bold.ttf", 22), fill=GOLD, anchor="ma")
        y = 170
        for s, color, sz in samples:
            text_ink(d, (cx, y), s, f(fname, sz), color, anchor="ma", outline=3)
            y += sz + 44
    img.save(os.path.join(OUT, "display_compare.png"))
    print("display_compare.png ->", img.size)


def type_system():
    W, H = 1180, 720
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((40, 28), "SISTEMA TIPOGRÁFICO — Granja Muerta", font=f("Rye-Regular.ttf", 40), fill=GOLD)
    d.line([(40, 92), (W - 40, 92)], fill=LINE, width=2)

    rows = [
        ("TÍTULOS", "Rye-Regular.ttf", 34, "RONDA 7 · ¡VICTORIA! · EL PATRÓN", GOLD,
         "nombre del juego, RONDA X, victoria/derrota, jefes"),
        ("NOMBRES (versalitas)", "AlegreyaSC-Regular.ttf", 26, "Escopeta del abuelo · Amuleto del Gauchito", INK,
         "Alegreya SC — cartas de tienda y fichas de colección"),
        ("DESCRIPCIÓN (serif)", "Alegreya-Variable.ttf", 24, "Cura, despierta y da razones para seguir.", INK,
         "Alegreya — descripciones, códice y tooltips"),
        ("HUMOR (itálica)", "Alegreya-Italic-Variable.ttf", 24, "La bombilla no se comparte ni en el apocalipsis.", SUB,
         "Alegreya itálica — flavor socarrón"),
        ("HUD / STATS", "AlegreyaSans-Regular.ttf", 24, "HP 87/120   Oro 1540   Nivel 12   Ronda 7/20", INK,
         "Alegreya Sans — legible en chico y a la distancia"),
        ("DAÑO (sans bold + tinta)", "AlegreyaSans-Bold.ttf", 30, "128!  -14  +9", GOLD,
         "Alegreya Sans Bold con contorno oscuro"),
    ]
    y = 116
    for label, fname, sz, sample, color, note in rows:
        d.text((40, y), label, font=f("AlegreyaSans-Bold.ttf", 16), fill=GOLD)
        d.text((40, y + 22), note, font=f("AlegreyaSans-Regular.ttf", 14), fill=SUB)
        outline = 4 if "DAÑO" in label else 0
        text_ink(d, (430, y + 4), sample, f(fname, sz), color, anchor="la", outline=outline)
        y += 100
        d.line([(40, y - 16), (W - 40, y - 16)], fill=(48, 42, 34), width=1)
    img.save(os.path.join(OUT, "type_system.png"))
    print("type_system.png ->", img.size)


if __name__ == "__main__":
    display_compare()
    type_system()
