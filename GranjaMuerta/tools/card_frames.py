# -*- coding: utf-8 -*-
"""
card_frames.py — Fase 18: recorta las 10 PLANTILLAS DE CARTA de `referencias/`
y las estandariza como marcos de la tienda en `assets/ui/marco_<key>.png`.

Las plantillas vienen como una foto de la carta sobre un fondo gris/negro liso
(a veces con una marca de agua ✦ de la IA en una esquina, FUERA de la carta).

Pipeline (mismo espíritu que prepare_assets: detectar fondo liso y recortar):
  1. Fondo = mediana de las 4 esquinas. Máscara = píxeles LEJOS del fondo.
  2. Rellena huecos internos (las líneas negras del marco quedan dentro de la carta)
     y se queda con la COMPONENTE MÁS GRANDE -> la carta. Así la marca de agua ✦
     (componente chica y suelta) queda afuera.
  3. Recorta al bounding-box de la carta; el exterior (esquinas redondeadas) queda
     TRANSPARENTE (alpha = máscara), sin el triángulo gris del fondo.
  4. Escala al tamaño estándar de carta (2× de 176×260 = 352×520) — como pide la
     consigna, las plantillas con proporción distinta se llevan al estándar.

Uso:  python tools/card_frames.py         (regenera los 10 marcos)
Requiere: Pillow, numpy, scipy.
"""

import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # .../GranjaMuerta
REF = os.path.join(ROOT, "..", "referencias")
OUT = os.path.join(ROOT, "assets", "ui")

CARD_W, CARD_H = 176, 260
SCALE = 2                       # marco a 2× para downscale nítido en Godot
STD = (CARD_W * SCALE, CARD_H * SCALE)   # 352 × 520

# archivo de referencia -> key del marco (rareza de artefacto / rango de arma)
TEMPLATES = {
    # artefactos por rareza
    "CARTA COMUN.jpeg":    "common",
    "carta raro.jpeg":     "rare",
    "carta epico.jpg":     "epic",
    "carta legendario.jpg": "legendary",
    # armas por rango (bronce del arte == Cobre del juego)
    "carta tierra.jpeg":   "tierra",
    "carta bronce.jpg":    "cobre",
    "carta plata.jpg":     "plata",
    "carta oro.jpg":       "oro",
    "carta esmeralda.jpg": "esmeralda",
    "carta rubi.jpg":      "rubi",
}


def _bg_color(rgb):
    """Fondo liso = mediana de parches de las 4 esquinas (evita la ✦ del borde)."""
    h, w, _ = rgb.shape
    k = max(8, min(h, w) // 20)
    corners = np.concatenate([
        rgb[:k, :k].reshape(-1, 3), rgb[:k, -k:].reshape(-1, 3),
        rgb[-k:, :k].reshape(-1, 3), rgb[-k:, -k:].reshape(-1, 3),
    ])
    return np.median(corners, axis=0)


def extract_card(path, tol=48.0):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.int32)
    h, w, _ = rgb.shape
    bg = _bg_color(rgb)
    dist = np.sqrt(((rgb - bg) ** 2).sum(axis=2))
    mask = dist > tol
    # cierra micro-huecos del borde y rellena el interior (líneas negras del marco)
    mask = ndimage.binary_closing(mask, iterations=2)
    mask = ndimage.binary_fill_holes(mask)
    # componente más grande = la carta (descarta la marca de agua ✦ suelta)
    lab, n = ndimage.label(mask)
    if n == 0:
        raise RuntimeError("sin carta detectada en %s" % path)
    sizes = ndimage.sum(np.ones_like(lab), lab, index=range(1, n + 1))
    card_id = int(np.argmax(sizes)) + 1
    card = lab == card_id
    # erosiona 1px para no arrastrar el halo/sombra del borde de la carta
    card = ndimage.binary_erosion(card, iterations=1)
    ys, xs = np.where(card)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    crop_rgb = rgb[y0:y1, x0:x1].astype(np.uint8)
    crop_a = (card[y0:y1, x0:x1] * 255).astype(np.uint8)
    rgba = np.dstack([crop_rgb, crop_a])
    im = Image.fromarray(rgba, "RGBA").resize(STD, Image.LANCZOS)
    return im, (x1 - x0, y1 - y0)


def main():
    os.makedirs(OUT, exist_ok=True)
    print("Estándar de carta: %d×%d (2× de %d×%d)\n" % (STD[0], STD[1], CARD_W, CARD_H))
    for fname, key in TEMPLATES.items():
        path = os.path.join(REF, fname)
        if not os.path.exists(path):
            print("[SKIP] no existe %s" % fname)
            continue
        im, (cw, ch) = extract_card(path)
        out = os.path.join(OUT, "marco_%s.png" % key)
        im.save(out)
        print("[OK] marco_%-10s  <- %-22s  carta %dx%d  aspecto %.3f" % (
            key + ".png", fname, cw, ch, cw / ch))


if __name__ == "__main__":
    main()
