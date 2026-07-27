"""Limpia la marca de agua del generador (la estrellita/sparkle blanca de 4 puntas
que cuelga en el cobertizo, esquina inferior derecha) de `referencias/mapa granja.jpg`
y exporta a `assets/ui/farm_map.png`.

La pared frontal del cobertizo es angosta (~43px entre los overalls azules y la
esquina), asi que NO se puede clonar horizontal. La textura son tablas verticales,
por eso clonamos por columna desde abajo (misma columna = misma veta) tomando la
pared limpia que hay debajo de la estrella. Las columnas de la izquierda, cuyo
"abajo" son los overalls, se sirven de una columna limpia vecina.
"""
from PIL import Image, ImageFilter
import numpy as np

SRC = "referencias/mapa granja.jpg"
DST = "GranjaMuerta/assets/ui/farm_map.png"

im = Image.open(SRC).convert("RGB")
arr = np.array(im).astype(np.int16)
out = arr.copy()

# --- Region de trabajo (bounding box holgado alrededor de la estrella) ---
Y0, Y1, X0, X1 = 455, 510, 908, 958

R = arr[:, :, 0]; G = arr[:, :, 1]; B = arr[:, :, 2]
bright = R + G + B

# Mascara de la estrella: pixeles claros y NEUTROS (no azules como los overalls).
star = np.zeros(arr.shape[:2], dtype=bool)
reg = (slice(Y0, Y1), slice(X0, X1))
star[reg] = (bright[reg] > 285) & (B[reg] < R[reg] + 30)

# Mascara de los overalls (azul): a proteger.
overall = (B > R + 16) & (bright < 340)

# Dilato la estrella para tragarse su contorno oscuro (~2px), y le saco los overalls.
star_img = Image.fromarray((star * 255).astype(np.uint8))
star_img = star_img.filter(ImageFilter.MaxFilter(5))  # dilata ~2px
star = np.array(star_img) > 0
star &= ~overall

ys, xs = np.where(star)
print("pixeles a tapar:", len(xs), "x", xs.min(), xs.max(), "y", ys.min(), ys.max())

DY = 48                 # las tablas siguen limpias 48px mas abajo
CLEAN_COL = 936         # columna de pared frontal limpia para las columnas izquierdas
for y, x in zip(ys, xs):
    sx = x if x >= 926 else CLEAN_COL
    sy = min(y + DY, 545)
    # si el origen cae en overall/estrella, subo la columna limpia
    if overall[sy, sx] or (Y0 <= sy < Y1 and star[sy, sx]):
        sx = CLEAN_COL
    out[y, x] = arr[sy, sx]

res = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
# suavizado local minimo solo sobre la zona parcheada para matar el ruido del clon
patch = res.crop((X0 - 2, Y0 - 2, X1 + 2, Y1 + 2)).filter(ImageFilter.GaussianBlur(0.6))
res.paste(patch, (X0 - 2, Y0 - 2))
res.save(DST)
print("guardado", DST, res.size)
