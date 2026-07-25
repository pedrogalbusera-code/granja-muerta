#!/usr/bin/env python3
"""marco_grid.py (Fase 20-c) — montaje de los 10 marcos con grilla fraccional
(0.05 en Y, 0.1 en X) sobre la zona superior, para CALIBRAR los rects 'name' de
data/card_layouts.json contra la banda escribible real del ribbon de cada marco.
Uso: python tools/marco_grid.py  ->  capturas_fase20/marcos_grid.png"""
import os
from PIL import Image, ImageDraw
UI = "assets/ui"
keys = ["common","rare","epic","legendary","tierra","cobre","plata","oro","esmeralda","rubi"]
CW, CH = 176, 260
scale = 2  # ampliar para leer mejor
cols = 5
rows = 2
pad = 30
cellw, cellh = CW*scale, CH*scale
W = cols*(cellw+pad)+pad
H = rows*(cellh+pad+16)+pad
sheet = Image.new("RGB",(W,H),(30,30,34))
d = ImageDraw.Draw(sheet)
for i,k in enumerate(keys):
    p = os.path.join(UI, f"marco_{k}.png")
    if not os.path.exists(p): 
        print("falta",p); continue
    im = Image.open(p).convert("RGBA").resize((cellw,cellh), Image.LANCZOS)
    cx = pad + (i%cols)*(cellw+pad)
    cy = pad + (i//cols)*(cellh+pad+16)
    sheet.paste(im,(cx,cy),im)
    # grid cada 0.05 en Y (0..0.4, la zona del banner) y 0.05 en X
    for fy in [round(0.05*j,2) for j in range(0,9)]:
        y = cy+int(fy*cellh)
        d.line([(cx,y),(cx+cellw,y)], fill=(255,60,60,180), width=1)
        d.text((cx-26,y-6), f"{fy:.2f}", fill=(255,180,180))
    for fx in [round(0.1*j,1) for j in range(0,11)]:
        x = cx+int(fx*cellw)
        d.line([(x,cy),(x,cy+int(0.42*cellh))], fill=(80,160,255,150), width=1)
        d.text((x-8,cy-14), f"{fx:.1f}", fill=(160,200,255))
    d.text((cx, cy+cellh+2), k, fill=(255,235,160))
out = "../capturas_fase20/marcos_grid.png"
sheet.save(out)
print("OK", out, sheet.size)
