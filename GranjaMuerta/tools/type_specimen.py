#!/usr/bin/env python3
"""Espécimen tipográfico de la identidad OFICIAL del juego.

Genera capturas_tipografia/type_system.png con la asignación por rol definitiva
(Vollkorn / Vollkorn SC / Cabin Condensed / Rye / Smokum). Usa los mismos .ttf que
Godot, así refleja lo que se ve en el juego. Incluye tildes/ñ/¿¡ en cada rol.
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(__file__)
FONTS = os.path.join(HERE, "..", "assets", "fonts")
OUT = os.path.join(HERE, "..", "..", "capturas_tipografia")
os.makedirs(OUT, exist_ok=True)

BG = (26, 24, 20)
INK = (232, 223, 200)
GOLD = (206, 160, 74)
SUB = (150, 140, 120)
LINE = (70, 62, 50)


def f(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)


def text_ink(d, xy, s, font, fill, anchor="la", outline=0, oc=(15, 12, 10)):
    x, y = xy
    if outline:
        for dx in range(-outline, outline + 1):
            for dy in range(-outline, outline + 1):
                if dx * dx + dy * dy <= outline * outline:
                    d.text((x + dx, y + dy), s, font=font, fill=oc, anchor=anchor)
    d.text(xy, s, font=font, fill=fill, anchor=anchor)


def type_system():
    W, H = 1220, 760
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    # Título del juego en Smokum (su único uso).
    text_ink(d, (40, 24), "LA GRANJA MUERTA", f("Smokum-Regular.ttf", 44), GOLD, outline=2)
    d.line([(40, 104), (W - 40, 104)], fill=LINE, width=2)

    rows = [
        ("TÍTULOS IN-GAME", "Rye-Regular.ttf", 34, "RONDA 7 · ¡VICTORIA! · EL PATRÓN", GOLD,
         "Rye — RONDA X, victoria/derrota, nombres de jefe, menús"),
        ("NOMBRES (versalitas)", "VollkornSC-Bold.ttf", 26, "Escopeta del abuelo · Amuleto del Gauchito", INK,
         "Vollkorn SC bold — cartas de tienda y fichas de colección"),
        ("DESCRIPCIÓN (serif)", "Vollkorn-Variable.ttf", 24, "Cura, despierta y da razones para seguir.", INK,
         "Vollkorn — descripciones, códice y tooltips"),
        ("HUMOR (itálica)", "Vollkorn-Italic-Variable.ttf", 24, "La bombilla no se comparte ni en el apocalipsis.", SUB,
         "Vollkorn itálica — flavor socarrón"),
        ("HUD / STATS", "CabinCondensed-Regular.ttf", 24, "HP 87/120   Oro 1540   Nivel 12   Ronda 7/20", INK,
         "Cabin Condensed — HUD, botones, stats, panel Tab"),
        ("DAÑO (bold + tinta)", "CabinCondensed-Bold.ttf", 30, "128!  -14  +9", GOLD,
         "Cabin Condensed Bold con contorno oscuro"),
    ]
    y = 128
    for label, fname, sz, sample, color, note in rows:
        d.text((40, y), label, font=f("CabinCondensed-Bold.ttf", 16), fill=GOLD)
        d.text((40, y + 22), note, font=f("CabinCondensed-Regular.ttf", 14), fill=SUB)
        outline = 4 if "DAÑO" in label else 0
        text_ink(d, (450, y + 4), sample, f(fname, sz), color, anchor="la", outline=outline)
        y += 102
        d.line([(40, y - 16), (W - 40, y - 16)], fill=(48, 42, 34), width=1)
    img.save(os.path.join(OUT, "type_system.png"))
    print("type_system.png ->", img.size)


if __name__ == "__main__":
    type_system()
