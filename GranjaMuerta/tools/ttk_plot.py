#!/usr/bin/env python3
"""ttk_plot.py (Balance pase 3) — grafica las curvas de TTK/DPS del GM_TTK.

Parsea las lineas 'TTK wave=...' del log de una run automatica (GM_AUTOTEST+GM_TTK)
y dibuja (PIL, sin matplotlib):
  - enemy_hp vs player_dps (cada una normalizada a su maximo): muestra la DIVERGENCIA
    de forma (la HP se aplana, el DPS sigue subiendo).
  - killpower (enemigos/seg que el jugador PODRIA matar) vs spawn_rate (enemigos/seg
    que ENTRAN): donde killpower >> spawn_rate, la ronda es trivial.
Marca la ronda de cruce. Puede superponer BEFORE vs AFTER (2 logs).

Uso: python tools/ttk_plot.py <log_before> [log_after] -> capturas_fase20/ttk_curvas.png
"""
import sys, os, re
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "..", "capturas_fase20", "ttk_curvas.png")

PAT = re.compile(r"TTK wave=(\d+) boss=(\d+) hp_mult=([\d.]+) enemy_hp=([\d.]+) "
                 r"dps=([\d.]+) ttk=([\d.]+) killpower=([\d.]+) spawn_rate=([\d.]+) kills=(\d+) lvl=(\d+)")


def parse(path):
    rows = []
    for ln in open(path, encoding="utf-8", errors="ignore"):
        m = PAT.search(ln)
        if m:
            rows.append({"w": int(m[1]), "boss": int(m[2]), "hp_mult": float(m[3]),
                         "hp": float(m[4]), "dps": float(m[5]), "ttk": float(m[6]),
                         "kp": float(m[7]), "sr": float(m[8]), "kills": int(m[9]), "lvl": int(m[10])})
    # dedup por ronda (quedarse con la ultima) y ordenar
    by_w = {}
    for r in rows:
        by_w[r["w"]] = r
    return [by_w[k] for k in sorted(by_w)]


W, H = 1000, 760
ML, MR, MT, MB = 70, 30, 60, 50
PW, PH = W - ML - MR, (H - MT - MB - 40) // 2


def _panel(d, y0, ph, title, series, ymax=None, wmax=20):
    d.text((ML, y0 - 22), title, fill=(235, 235, 245))
    d.rectangle([ML, y0, ML + PW, y0 + ph], outline=(90, 90, 110))
    ymax = ymax or max((max(v for _, v in s["pts"]) for s in series), default=1.0)
    ymax *= 1.1
    for gy in range(5):
        yy = y0 + ph - int(ph * gy / 4)
        d.line([ML, yy, ML + PW, yy], fill=(45, 45, 58))
        d.text((6, yy - 6), f"{ymax*gy/4:.1f}", fill=(150, 150, 165))
    def X(w): return ML + int(PW * (w - 1) / (wmax - 1))
    def Y(v): return y0 + ph - int(ph * min(v, ymax) / ymax)
    for w in range(1, wmax + 1, 1):
        d.line([X(w), y0 + ph, X(w), y0 + ph + 3], fill=(90, 90, 110))
        if w % 2 == 1 or w == wmax:
            d.text((X(w) - 4, y0 + ph + 5), str(w), fill=(150, 150, 165))
    for s in series:
        pts = [(X(w), Y(v)) for w, v in s["pts"]]
        if len(pts) > 1:
            d.line(pts, fill=s["c"], width=s.get("wd", 3))
        for x, y in pts:
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=s["c"])
        d.text((ML + PW - 150, y0 + 6 + series.index(s) * 14), s["name"], fill=s["c"])


def main():
    logs = [a for a in sys.argv[1:] if not a.startswith("-")]
    if not logs:
        print("uso: ttk_plot.py <log_before> [log_after]"); return
    labels = ["antes", "despues"]
    data = [(labels[i], parse(p)) for i, p in enumerate(logs)]
    img = Image.new("RGB", (W, H), (22, 22, 30))
    d = ImageDraw.Draw(img)
    d.text((ML, 12), "BALANCE pase 3 — TTK/DPS por ronda", fill=(255, 235, 160))

    # Panel 1: enemy_hp y dps NORMALIZADOS (forma). Un color por serie/run.
    s1 = []
    cols = {"antes": {"hp": (230, 90, 90), "dps": (90, 160, 240)},
            "despues": {"hp": (250, 150, 80), "dps": (120, 220, 160)}}
    for lab, rows in data:
        norm = [r for r in rows if r["boss"] == 0]
        hpmax = max((r["hp"] for r in norm), default=1)
        dpmax = max((r["dps"] for r in norm), default=1)
        s1.append({"name": f"HP enemigo ({lab})", "c": cols[lab]["hp"],
                   "pts": [(r["w"], r["hp"] / hpmax) for r in norm]})
        s1.append({"name": f"DPS jugador ({lab})", "c": cols[lab]["dps"], "wd": 2,
                   "pts": [(r["w"], r["dps"] / dpmax) for r in norm]})
    _panel(d, MT, PH, "HP enemigo vs DPS jugador (cada uno /su maximo) — divergencia de forma", s1, ymax=1.0)

    # Panel 2: killpower AISLADO. El DPS medido esta confundido (el bot god-mode +
    # el AoE escalan con el tamaño de la horda), asi que para comparar HONESTO usamos
    # el DPS del BASELINE (misma build) contra CADA curva de HP -> aisla el efecto del
    # cambio de HP. Trivial si killpower >> spawn_rate.
    y2 = MT + PH + 60
    ref = {r["w"]: r["dps"] for r in data[0][1] if r["boss"] == 0}   # DPS de la build (baseline)
    s2 = []
    kpc = {"antes": (120, 220, 160), "despues": (250, 200, 90)}
    src = {"antes": (230, 90, 90), "despues": (240, 140, 60)}
    for lab, rows in data:
        norm = [r for r in rows if r["boss"] == 0 and r["w"] in ref]
        s2.append({"name": f"killpower·DPSbase ({lab})", "c": kpc[lab],
                   "pts": [(r["w"], ref[r["w"]] / max(1.0, r["hp"])) for r in norm]})
        s2.append({"name": f"spawn_rate ({lab})", "c": src[lab], "wd": 2, "pts": [(r["w"], r["sr"]) for r in norm]})
    _panel(d, y2, PH, "killpower AISLADO (DPS del baseline / HP de cada curva) vs spawn_rate — el efecto puro del cambio de HP", s2)

    img.save(OUT)
    print("OK ->", OUT)
    # tabla + cruce
    for lab, rows in data:
        print(f"\n== {lab} ==")
        print(" w  boss hp_mult enemy_hp   dps   ttk   killpower spawn_rate  margin(sr/kp)")
        for r in rows:
            margin = r["sr"] / max(0.01, r["kp"])
            print(f" {r['w']:2d}  {r['boss']}   {r['hp_mult']:5.2f}  {r['hp']:7.1f} {r['dps']:6.0f} {r['ttk']:5.2f}   {r['kp']:6.2f}    {r['sr']:6.2f}     {margin:5.2f}")


if __name__ == "__main__":
    main()
