# Contact sheet de los 7 sprites de jefe sobre fondo oscuro (Fase JEFES).
# Verifica el recorte (cero crema, cero halo) y sirve de lamina de entregable.
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(__file__)
SPR = os.path.join(HERE, "..", "assets", "sprites")
OUT = os.path.join(HERE, "..", "..", "capturas_jefes", "contact_bosses.png")

BOSSES = [
    ("chancho", "El Chancho (r8)"),
    ("capataz", "El Capataz (r8)"),
    ("vaca_gigante", "La Vaca Gigante (r14)"),
    ("espantapajaros_vivo", "El Espantapajaros (r14)"),
    ("novia_silo", "La Novia del Silo (r14)"),
    ("cosechadora", "La Cosechadora (r20)"),
    ("patron", "El Patron (r20)"),
]

CELL = 300
COLS = 4
ROWS = (len(BOSSES) + COLS - 1) // COLS
PAD = 16
LABEL_H = 26
BG = (26, 26, 30)
CHK = (36, 36, 42)

cw = CELL + PAD
ch = CELL + LABEL_H + PAD
W = COLS * cw + PAD
H = ROWS * ch + PAD
sheet = Image.new("RGB", (W, H), BG)
draw = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arialbd.ttf", 15)
except Exception:
    font = ImageFont.load_default()

for i, (bid, label) in enumerate(BOSSES):
    r, c = divmod(i, COLS)
    x0 = PAD + c * cw
    y0 = PAD + r * ch
    # damero para delatar cualquier crema/halo
    for yy in range(0, CELL, 20):
        for xx in range(0, CELL, 20):
            if (xx // 20 + yy // 20) % 2 == 0:
                draw.rectangle([x0 + xx, y0 + yy, x0 + xx + 20, y0 + yy + 20], fill=CHK)
    p = os.path.join(SPR, "boss_%s.png" % bid)
    im = Image.open(p).convert("RGBA")
    k = min((CELL - 12) / im.width, (CELL - 12) / im.height)
    im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
    ox = x0 + (CELL - im.width) // 2
    oy = y0 + (CELL - im.height) // 2
    sheet.paste(im, (ox, oy), im)
    draw.text((x0 + 4, y0 + CELL + 4), "%s  %dx%d" % (label, Image.open(p).width, Image.open(p).height),
              fill=(220, 220, 220), font=font)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
sheet.save(OUT)
print("OK ->", os.path.abspath(OUT), sheet.size)
