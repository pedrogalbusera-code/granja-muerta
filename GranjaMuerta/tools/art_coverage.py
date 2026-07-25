#!/usr/bin/env python3
"""art_coverage.py (Fase 20-d) — el reporte "descargado = en el juego".

Cruza TODO referencias/ y TODOS los ids de datos contra el arte integrado y responde
dos preguntas:
  1) Que hojas de referencias/ estan DESCARGADAS pero SIN INTEGRAR (ninguna config
     las referencia). Excluye material que NO es hoja de items (cartas fuente,
     bocetos, fotos de referencia).
  2) Que ids de datos (armas/artefactos/vestimenta/jefes/enemigos) NO tienen arte, y
     POR QUE (no esta mapeado en ninguna hoja / no hay hoja fuente).

Uso: python tools/art_coverage.py
"""
import json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "..", "referencias")
ICONS = os.path.join(ROOT, "assets", "iconos")
SPRITES = os.path.join(ROOT, "assets", "sprites")


def load(p):
    return json.load(open(os.path.join(ROOT, "data", p), encoding="utf-8"))


# --- ids de datos ---
weapons = [w["id"] for w in load("weapons.json")]
artifacts = [a["id"] for a in load("artifacts.json")]
clothing = [c["id"] for c in load("clothing.json")]
enemies = [e["id"] for e in load("enemies.json")]
relics = load("boss_relics.json")
bosses = set()
for wv, arr in load("bosses.json").items():
    if isinstance(arr, list):
        for b in arr:
            bosses.add(b["id"])

# --- arte presente ---
def has(path):
    return os.path.exists(path)

def art_weapon(i):   return has(os.path.join(ICONS, f"arma_{i}.png"))
def art_artifact(i): return has(os.path.join(ICONS, f"artefacto_{i}.png"))
def art_cloth(i):    return has(os.path.join(ICONS, f"vestimenta_{i}.png"))
def art_enemy(i):    return has(os.path.join(SPRITES, f"enemigo_{i}.png"))
def art_boss(i):     return has(os.path.join(SPRITES, f"boss_{i}.png"))

# --- ids mapeados en alguna config (manifest + ICON_SHEETS + BOSS_SHEETS) ---
man = load("art_manifest.json")
mapped = set()
for grp, sheets in man.items():
    if not isinstance(sheets, dict):
        continue
    for sh, cfg in sheets.items():
        if not isinstance(cfg, dict):
            continue
        for pid in cfg.get("pieces", []):
            if pid and pid != "-":
                mapped.add(pid)
        for reg in cfg.get("regions", []):
            mapped.add(reg["id"])

pa = open(os.path.join(ROOT, "tools", "prepare_assets.py"), encoding="utf-8").read()
# ids de _grid6([...]) y de tuplas ("id", ...) dentro de ICON_SHEETS/BOSS_SHEETS
for lst in re.findall(r"_grid6\(\s*\[([^\]]*)\]", pa):
    mapped.update(re.findall(r'"([a-z0-9_]+)"', lst))
mapped.update(re.findall(r'\(\s*"([a-z0-9_]+)"\s*,\s*[\d.]', pa))       # cajas a medida
mapped.update(re.findall(r'"[^"]+\.(?:jpg|jpeg|png)":\s*"([a-z0-9_]+)"', pa))  # BOSS_SHEETS

# hojas referenciadas por CUALQUIER config (para el punto 1)
ref_sheets = set()
for grp, sheets in man.items():
    if isinstance(sheets, dict):
        ref_sheets.update(k for k in sheets if not k.startswith("_"))
ref_sheets.update(re.findall(r'"([^"]+\.(?:jpg|jpeg|png|JPG))"\s*:', pa))
# fuentes especiales del mapa y el piso ya usadas por SHEETS/FLOOR
ref_sheets.update(["piso.png"])

# hojas que NO son items (material fuente / referencia) -> no cuentan como gap
NON_ITEM = re.compile(r"^(carta |CARTA |boceto|9k|casa a modificar)", re.I)

# razones conocidas de por que un id no tiene arte
REASON = {
    "cerveza": "sin hoja: la cerveza iba de Canva (cerveza.png) y nunca se subio",
    "cuernos": "sin hoja: no esta en 'armas personaje' ni en ninguna otra",
    "fusil_asalto": "sin hoja: no esta en 'armas personaje' ni en ninguna otra",
    "gorra_vieja": "sin hoja: generica de relleno, ninguna hoja de vestimenta la trae",
    "campera_comun": "sin hoja: generica de relleno, ninguna hoja de vestimenta la trae",
    "pantalon_comun": "sin hoja: generica de relleno, ninguna hoja de vestimenta la trae",
}


def report(cat, ids, artfn):
    miss = [i for i in ids if not artfn(i)]
    print(f"\n== {cat}: {len(ids)-len(miss)}/{len(ids)} con arte ==")
    for i in miss:
        why = REASON.get(i) or ("MAPEADO pero sin archivo (regenerar pipeline)"
                                if i in mapped else "no mapeado en ninguna hoja")
        print(f"   SIN ARTE  {i:22s} -> {why}")
    return miss


print("===== ART COVERAGE (Fase 20-d): descargado = en el juego =====")
m = []
m += report("Armas", weapons, art_weapon)
m += report("Artefactos", artifacts, art_artifact)
m += report("Vestimenta", clothing, art_cloth)
m += report("Enemigos", enemies, art_enemy)
m += report("Jefes", sorted(bosses), art_boss)

# reliquias: usan artefacto_<icon>.png
rmiss = []
for k, rd in relics.items():
    if not isinstance(rd, dict):
        continue
    stem = rd.get("icon", rd.get("id", ""))
    if not has(os.path.join(ICONS, f"artefacto_{stem}.png")):
        rmiss.append(rd.get("id"))
print(f"\n== Reliquias: {7-len(rmiss)}/7 con arte ==")
for i in rmiss:
    print(f"   SIN ARTE  {i}")

# --- punto 1: hojas descargadas sin integrar ---
print("\n===== HOJAS EN referencias/ SIN INTEGRAR =====")
unint = []
for f in sorted(os.listdir(REF)):
    if not f.lower().endswith((".jpg", ".jpeg", ".png")):
        continue
    if f in ref_sheets or NON_ITEM.match(f):
        continue
    unint.append(f)
if unint:
    for f in unint:
        print("   SIN INTEGRAR ", f)
else:
    print("   (ninguna: toda hoja de items esta integrada)")

print(f"\n===== RESUMEN: {len(m)+len(rmiss)} ids sin arte, {len(unint)} hojas sin integrar =====")
