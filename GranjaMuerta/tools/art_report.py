#!/usr/bin/env python3
"""
art_report.py — Qué tiene arte y qué NO (Fase 11).

Cruza los ids de data/*.json contra los PNG de assets/iconos y assets/sprites.
Sirve para el reporte de fase y para saber qué hojas faltan pedirle a Lau.

Uso:  python tools/art_report.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(name):
    """Aplana el JSON a una lista de defs con 'id'. Los archivos no tienen todos
    la misma forma: weapons/artifacts son listas; bosses.json es un dict por
    ronda (con un '_comment' suelto) cuyos valores son listas de jefes."""
    with open(os.path.join(ROOT, "data", name), encoding="utf-8") as f:
        d = json.load(f)
    out = []

    def walk(x):
        if isinstance(x, dict):
            if "id" in x:
                out.append(x)
            else:
                for v in x.values():
                    walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
        # str suelto (_comment) -> se ignora

    walk(d)
    return out


def report(title, items, folder, prefix):
    have, miss = [], []
    for it in items:
        i = it.get("id")
        p = os.path.join(ROOT, "assets", folder, f"{prefix}_{i}.png")
        (have if os.path.exists(p) else miss).append((i, it.get("name", i)))
    print(f"\n=== {title}: {len(have)}/{len(have)+len(miss)} con arte ===")
    if miss:
        print(f"SIN ARTE ({len(miss)}):")
        for i, n in miss:
            print(f"   - {i:24s} {n}")
    else:
        print("   (todos con arte)")
    return have, miss


if __name__ == "__main__":
    report("ARMAS", load("weapons.json"), "iconos", "arma")
    report("ARTEFACTOS", load("artifacts.json"), "iconos", "artefacto")
    report("ENEMIGOS", load("enemies.json"), "sprites", "enemigo")
    report("VESTIMENTA", load("clothing.json"), "iconos", "vestimenta")
    report("JEFES", load("bosses.json"), "sprites", "jefe")
    report("PERSONAJES", load("characters.json"), "sprites", "personaje")
