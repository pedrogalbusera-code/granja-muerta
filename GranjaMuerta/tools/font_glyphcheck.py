#!/usr/bin/env python3
"""Verifica que cada .ttf de assets/fonts/ soporte los glifos del castellano rioplatense.

El juego habla argentino: TILDES (a e i o u con acento, may. y min.), la ENIE (n con
tilde), y la apertura de interrogacion/exclamacion (?/!). Si una display no los trae,
se descarta (se avisa en el reporte).

Uso:  python tools/font_glyphcheck.py
Sale con codigo != 0 si alguna fuente NO-descartable pierde un glifo requerido.
"""
import sys, os, glob, unicodedata
from fontTools.ttLib import TTFont

FONTS_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "fonts")

# Glifos que el juego usa en castellano rioplatense.
LOWER_ACC = "áéíóúü"
UPPER_ACC = "ÁÉÍÓÚÜ"
ENIE      = "ñÑ"
PUNCT     = "¿¡"
# Displays: los titulos van en MAYUSCULAS (RONDA, VICTORIA, DERROTA, nombres de jefe).
# Por eso para las display exigimos may. acentuadas + enie may. + apertura de signos.
REQUIRED_ALL   = LOWER_ACC + UPPER_ACC + ENIE + PUNCT

def supported_codepoints(path):
    font = TTFont(path, lazy=True)
    cps = set()
    for table in font["cmap"].tables:
        if table.isUnicode() or table.platformID == 3:
            cps.update(table.cmap.keys())
    font.close()
    return cps

def check(path):
    cps = supported_codepoints(path)
    missing = [c for c in REQUIRED_ALL if ord(c) not in cps]
    return missing

def main():
    ttfs = sorted(glob.glob(os.path.join(FONTS_DIR, "*.ttf")))
    if not ttfs:
        print("No hay .ttf en", FONTS_DIR); return 1
    print("=== CHEQUEO DE GLIFOS (castellano rioplatense) ===")
    print("Requeridos:", " ".join(REQUIRED_ALL), "\n")
    any_fail = False
    for p in ttfs:
        name = os.path.basename(p)
        missing = check(p)
        if not missing:
            print(f"  OK    {name:32s} -> tildes, enie y signos ¿¡ completos")
        else:
            any_fail = True
            faltan = " ".join(missing)
            print(f"  FALTA {name:32s} -> le faltan: {faltan}")
    print()
    if any_fail:
        print("RESULTADO: hay fuentes con glifos faltantes (ver arriba).")
        return 2
    print("RESULTADO: TODAS las fuentes soportan el castellano argentino completo.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
