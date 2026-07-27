"""Recorta las 8 ilustraciones de RUINAS (Fase 27.B) sobre fondo crema y las deja
con transparencia limpia para superponer sobre farm_map.png.

Regla de recorte (cabecera de la COLA REORGANIZADA):
- fondo crema con ruido de compresion -> quita por DISTANCIA de color (no igualdad),
  con una rampa suave que ademas descontamina el halo alrededor del contorno negro.
- huecos internos entre las tablas -> el crema se quita globalmente (no solo por
  flood desde el borde), asi los huecos quedan transparentes y no rellenos.
- descarta componentes conectados sueltos y chicos (la estrellita del generador).
- recorta al bounding box de lo opaco (sprite tight) y guarda a assets/ui/ruinas/.
"""
from PIL import Image, ImageFilter
import numpy as np
from scipy import ndimage
import os

SRC_DIR = "referencias"
OUT_DIR = "GranjaMuerta/assets/ui/ruinas"
CREAM = np.array([245.0, 238.0, 222.0])

# archivo de referencia -> id de sector
JOBS = {
    "ruina cerco.jpg": "defensas",
    "ruina taller.jpg": "taller",
    "ruina cocina.jpg": "cocina",
    "ruina huerta.jpg": "huerta",
    "ruinas ropero.jpg": "ropero",
    "ruina altarcito.jpg": "altarcito",
    "ruina sotano.jpeg": "sotano",
    "ruina granero.jpg": "biblioteca",
}

# rampa de alpha por distancia al crema: <D0 fondo (a=0), >D1 opaco (a=1), lineal en medio
D0, D1 = 40.0, 74.0
MIN_AREA = 220        # componentes mas chicos que esto se descartan (watermark/ruido)


def process(path: str, out_id: str) -> tuple:
    im = Image.open(path).convert("RGB")
    arr = np.asarray(im).astype(np.float32)
    dist = np.sqrt(((arr - CREAM) ** 2).sum(2))

    # alpha suave por distancia (mata el halo de compresion crema del contorno).
    alpha = np.clip((dist - D0) / (D1 - D0), 0.0, 1.0)

    # mascara opaca base para trabajar componentes.
    solid = alpha > 0.35

    # cierre morfologico chico: reconecta tablas separadas por 1-2px de crema, para
    # que el descarte de componentes no coma pedazos legitimos de la estructura.
    solid_closed = ndimage.binary_closing(solid, iterations=2)

    # etiqueta componentes y descarta los chicos (sueltos = watermark/ruido).
    lbl, n = ndimage.label(solid_closed)
    if n > 0:
        sizes = ndimage.sum(np.ones_like(lbl), lbl, range(1, n + 1))
        keep = np.zeros(n + 1, dtype=bool)
        keep[1:] = sizes >= MIN_AREA
        keep_mask = keep[lbl]
    else:
        keep_mask = solid_closed
    # aplica: fuera de los componentes grandes, alpha=0.
    alpha = np.where(keep_mask, alpha, 0.0)

    # NOTA: no rellenamos huecos internos a proposito -> los huecos entre tablas
    # (crema encerrado) quedan transparentes, como pide la fase.

    a8 = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    rgba = np.dstack([arr.astype(np.uint8), a8])
    out = Image.fromarray(rgba, "RGBA")

    # suaviza 1px el canal alpha para bordes menos dentados (no toca RGB).
    ca = out.getchannel("A").filter(ImageFilter.GaussianBlur(0.6))
    out.putalpha(ca)

    # recorte tight al bounding box de lo opaco.
    bbox = out.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    tight = out.crop(bbox)
    os.makedirs(OUT_DIR, exist_ok=True)
    dst = os.path.join(OUT_DIR, out_id + ".png")
    tight.save(dst)
    return bbox, tight.size


for f, sid in JOBS.items():
    p = os.path.join(SRC_DIR, f)
    if not os.path.exists(p):
        print("FALTA", p)
        continue
    bbox, size = process(p, sid)
    print("%-10s <- %-20s bbox=%s  size=%s" % (sid, f, bbox, size))
print("OK ->", OUT_DIR)
