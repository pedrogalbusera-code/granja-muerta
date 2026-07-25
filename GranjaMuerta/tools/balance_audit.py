#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Fase 21.B — Auditoria de balance profundo (modelo analitico).

NO usa el AUTOTEST (bot god-mode que infla el DPS por AoE y farmeo). En su lugar
encode las FORMULAS REALES del juego (weapon.gd _roll_damage, wave_manager _hp_mult,
boss.gd setup, stats.gd) y modela un jugador con "build decente" y "build enfocada
al critico" para responder, POR RONDA (1..20, dif 1 y 3):

  - % de critico acumulado del jugador (build enfocada)   -> punto 2
  - HP efectivo del enemigo comun y HP total de la horda  -> punto 3
  - HP efectivo de los jefes (r8/r14/r20)                 -> punto 4
  - DPS efectivo del jugador (build decente)              -> punto 1
  - TTK del enemigo comun y TTK del jefe                  -> punto 1/4
  - DPS efectivo de cada ARQUETIPO contra la horda real   -> punto 5

Se corre con: BEFORE (constantes viejas, hardcodeadas abajo) y AFTER (lee los
run_config/categories/ranks/weapons reales del repo). Asi el mismo modelo grafica
antes/despues. Uso:  python tools/balance_audit.py [before|after]
"""
import json, os, sys, math

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")

def load(name):
    with open(os.path.join(DATA, name), encoding="utf-8") as f:
        return json.load(f)

# ---------------------------------------------------------------------------
# Constantes BEFORE (estado pre-21.B, para el antes/despues del reporte)
# ---------------------------------------------------------------------------
UNCAPPED = {"arco": 99, "orbital": 99, "explosivo": 99, "aura": 99,
            "flame": 99, "perforante": 99, "cono": 6, "estocada": 3, "tesla": 4}

BEFORE = {
    "weapon_damage_mult": 0.8,
    "enemy_hp_mult": 1.2,
    "boss_hp_mult": 5.0,
    "boss_hp_wave_geom": 1.0,
    "rank_mult": [0.7, 1.0, 1.35, 1.8, 2.4, 3.2],
    # curva HP vieja (aditiva-pinch + geometrica-late)
    "hp": {"mode": "old", "early": 0.14, "pinch": 0.30, "geom": 1.22,
           "p_start": 8, "p_end": 14},
    # crit por escalon de categoria (LEY/PRECISO), sin soft-cap
    "ley_crit":     [4, 8, 14, 21, 30],
    "preciso_crit": [4, 8, 14, 21, 30],
    "levelup_crit": 3,
    "crit_ceiling": 0.0, "crit_scale": 0.0,   # sin rendimiento decreciente
    "single_mult": 1.0,        # sin compensacion single-target
    "arch_caps": dict(UNCAPPED),   # tope INFINITO en las de area
}

def cfg_after():
    rc = load("run_config.json")
    ranks = load("ranks.json")
    cats = {c["id"]: c for c in load("categories.json")}
    lu = {u["id"]: u for u in load("level_upgrades.json")}
    def cat_crit(cid):
        return [t["stats"].get("crit_chance", 0) for t in cats[cid]["tiers"]]
    amt = rc.get("archetype_max_targets", {})   # claves por comportamiento
    caps = dict(UNCAPPED)
    caps["arco"]       = amt.get("melee_arc", 99)
    caps["orbital"]    = amt.get("melee_orbital", 99)
    caps["explosivo"]  = amt.get("explosive", 99)
    caps["aura"]       = amt.get("aura", 99)
    caps["flame"]      = amt.get("flame_dot", 99)
    caps["perforante"] = amt.get("shoot_pierce", 99)
    return {
        "weapon_damage_mult": rc.get("weapon_damage_mult", 0.8),
        "enemy_hp_mult": rc.get("enemy_hp_mult", 1.2),
        "boss_hp_mult": rc.get("boss_hp_mult", 5.0),
        "boss_hp_wave_geom": rc.get("boss_hp_wave_geom", 1.0),
        "rank_mult": ranks["multipliers"],
        "hp": {"mode": "new",
               "early": rc.get("hp_slope_early", 0.15),
               "pinch": rc.get("hp_slope_pinch", 0.30),
               "geom":  rc.get("hp_late_geom", 1.15),
               "p_start": rc.get("pinch_start", 8),
               "p_end": rc.get("pinch_end", 14)},
        "ley_crit": cat_crit("LEY"),
        "preciso_crit": cat_crit("PRECISO"),
        "levelup_crit": lu["crit"]["stats"].get("crit_chance", 3),
        "crit_ceiling": rc.get("crit_softcap_ceiling", 0.0),
        "crit_scale": rc.get("crit_softcap_scale", 0.0),
        "single_mult": rc.get("single_target_damage_mult", 1.0),
        "arch_caps": caps,
    }

# ---------------------------------------------------------------------------
# Curvas de escalado
# ---------------------------------------------------------------------------
def hp_mult(w, h):
    m = 1.0
    if h["mode"] == "old":
        for i in range(2, w + 1):
            if i < h["p_start"]:
                m += h["early"]
            elif i <= h["p_end"]:
                m += h["pinch"]
            else:
                m *= h["geom"]
    else:  # new: early aditivo hasta el knee, geometrico despues
        for i in range(2, w + 1):
            if i < h["p_start"]:
                m += h["early"]
            else:
                m *= h["geom"]
    return m

def diff_hp(diff):
    return 1.0 + (diff - 1) * 0.15

def enemy_eff_hp(w, diff, C, base_hp=22):
    """HP del caminante (enemigo comun de referencia) en la ronda w."""
    return base_hp * hp_mult(w, C["hp"]) * C["enemy_hp_mult"] * diff_hp(diff)

def boss_eff_hp(boss_hp, w, diff, C):
    m = boss_hp * diff_hp(diff) * C["boss_hp_mult"]
    m *= C.get("boss_hp_wave_geom", 1.0) ** max(0, w - 8)  # escala extra por ronda de jefe
    return m

# ---------------------------------------------------------------------------
# Critico: acumulacion por ronda (build ENFOCADA) + soft-cap
# ---------------------------------------------------------------------------
def crit_softcap(raw, C):
    """rendimiento decreciente: eff = ceiling·raw/(raw+scale). Igual que stats.gd."""
    ceiling = C.get("crit_ceiling", 0.0)
    scale = C.get("crit_scale", 0.0)
    if ceiling <= 0.0 or scale <= 0.0:
        return raw
    return ceiling * raw / (raw + scale)

def crit_tier_value(table, n_items):
    """valor de crit del escalon activo para n_items en esa categoria (tiers 2/4/6/8/10)."""
    counts = [2, 4, 6, 8, 10]
    val = 0
    for c, v in zip(counts, table):
        if n_items >= c:
            val = v
    return val

def focused_crit_raw(w, C):
    """
    Build ENFOCADA al critico (Policia, affine LEY+PRECISO x1.25). Progresion realista
    de cuantos items LEY/PRECISO tiene por ronda + level-ups de crit + artefactos.
    """
    base = 5.0  # stat_block
    # items de categoria por ronda (crece: ~1 item/ronda repartido LEY/PRECISO)
    ley_items     = min(10, max(0, (w - 1)))       # r2:1 ... r11:10
    preciso_items = min(10, max(0, (w - 2)))       # arranca un poco despues
    affine = 1.25
    cat = (crit_tier_value(C["ley_crit"], ley_items)
           + crit_tier_value(C["preciso_crit"], preciso_items)) * affine
    # level-ups de crit: ~1 pick cada 2 rondas en una build enfocada
    levelup = C["levelup_crit"] * (w // 2)
    # artefactos de crit comprados: ~1 cada 3 rondas, +5 promedio
    artifacts = 5.0 * (w // 3)
    # pasiva Policia: +1 por arma LEY/PRECISO (~min(6, w))
    passive = min(6, w)
    return base + cat + levelup + artifacts + passive

# ---------------------------------------------------------------------------
# DPS del jugador (build DECENTE, no god-bot) y por arquetipo
# ---------------------------------------------------------------------------
def decent_build(w):
    """
    'Build decente' de un jugador que juega bien pero no rompe: damage_percent y rango
    de arma que crecen con la ronda, crit moderado. Devuelve dict de stats relevantes.
    """
    dmg_pct = 12 * (w - 1)            # ~+12%/ronda (compras + level-ups + categorias)
    flat = 3.0 * (w - 1)             # daño plano melee/ranged de items/categorias
    # rango de arma promedio que ofrece la tienda (roll_rank sube con nivel): r->rank
    rank = min(6, 2 + (w - 1) * 0.22)  # r1:2(Cobre) ... r20:~6(Rubi)
    atkspd = min(80, 4 * (w - 1))    # +vel ataque
    return {"dmg_pct": dmg_pct, "flat": flat, "rank": rank, "atkspd": atkspd}

def rank_mult_interp(rank, table):
    lo = int(math.floor(rank)) - 1
    lo = max(0, min(len(table) - 1, lo))
    hi = min(len(table) - 1, lo + 1)
    frac = rank - math.floor(rank)
    return table[lo] * (1 - frac) + table[hi] * frac

def per_hit_damage(base_dmg, w, C, crit_pct, crit_dmg=50, single=False):
    b = decent_build(w)
    rm = rank_mult_interp(b["rank"], C["rank_mult"])
    dmg = (base_dmg * rm * C["weapon_damage_mult"] + b["flat"]) * (1 + b["dmg_pct"] / 100.0)
    if single:
        dmg *= C.get("single_mult", 1.0)   # compensacion single-target (21.B)
    p = crit_softcap(crit_pct, C) / 100.0
    return dmg * (1 + p * (crit_dmg / 100.0))

def attack_rate(cooldown, w):
    b = decent_build(w)
    return (1 + b["atkspd"] / 100.0) / cooldown

# arquetipos: (base_dmg, cooldown, geometria de objetivos, hits por activacion sobre 1 blanco)
# 'targets(D, caps)' = enemigos golpeados por activacion dada densidad D en la kill-zone.
ARCHES = {}
def reg(name, base, cd, geom, self_hits=1):
    ARCHES[name] = {"base": base, "cd": cd, "geom": geom, "self_hits": self_hits}

# D = enemigos disponibles en la zona de combate del jugador (crece con la ronda)
def targets_single(D, caps):  return 1
def targets_burst(D, caps):   return 1          # todos los proyectiles al mismo blanco
def targets_cone(D, caps):    return min(caps.get("cono", 6), max(1, 0.5 * D))
def targets_perf(D, caps):    return min(caps.get("perforante", 99), max(1, 0.5 * D))  # Barrett: linea entera
def targets_arc(D, caps):     return min(caps.get("arco", 99), max(1, 0.6 * D))
def targets_estocada(D,caps): return min(caps.get("estocada", 3), max(1, 0.5 * D))     # thrust: pierce+1
def targets_orbital(D, caps): return min(caps.get("orbital", 99), max(1, 0.25 * D))
def targets_explosive(D,caps):return min(caps.get("explosivo", 99), max(1, 0.7 * D))
def targets_aura(D, caps):    return min(caps.get("aura", 99), max(1, 0.55 * D))
def targets_tesla(D, caps):   return min(caps.get("tesla", 4), max(1, 0.5 * D))

# representantes por arquetipo (arma tipica del grupo)
reg("single(pistola)",  9,  0.45, targets_single)     # pistola_reglamentaria (Policia)
reg("burst(M4A1)",      7,  0.75, targets_burst, self_hits=3)
reg("perforante(Barr)",40,  1.8,  targets_perf)       # Barrett pierce 99 (linea entera)
reg("cono(escopeta)",   6,  0.95, targets_cone, self_hits=1)  # por proyectil; targets = distintos
reg("arco(guadaña)",   16,  0.9,  targets_arc)
reg("estocada(horq)",  12,  0.6,  targets_estocada)   # thrust: hasta pierce+1 en linea
reg("orbital(maza)",    8,  0.35, targets_orbital)
reg("explosivo(gran)", 18,  1.8,  targets_explosive)
reg("aura(bong)",       4,  0.7,  targets_aura)
reg("tesla",           10,  0.9,  targets_tesla)

def horde_density(w):
    """enemigos en la zona de combate del jugador (kill-zone) por ronda. Sube con spawn."""
    return min(55, 6 + 2.4 * (w - 1))

def archetype_dps(name, w, C, crit_pct=12):
    a = ARCHES[name]
    D = horde_density(w)
    tgt = a["geom"](D, C["arch_caps"])
    is_single = name.startswith("single") or name.startswith("burst")
    ph = per_hit_damage(a["base"], w, C, crit_pct, single=is_single)
    rate = attack_rate(a["cd"], w)
    # cono: cada proyectil hace daño; targets ya son distintos. burst: self_hits al mismo.
    return ph * rate * tgt * a["self_hits"]

# ---------------------------------------------------------------------------
# Reporte
# ---------------------------------------------------------------------------
def main():
    which = sys.argv[1] if len(sys.argv) > 1 else "after"
    C = BEFORE if which == "before" else cfg_after()
    print("=" * 78)
    print("AUDITORIA DE BALANCE 21.B  —  modelo:", which.upper())
    print("=" * 78)

    # ---- Critico acumulado (build enfocada) ----
    print("\n[2] CRITICO ACUMULADO — build ENFOCADA (Policia LEY+PRECISO)")
    print("  ronda | crit_raw | crit_efectivo")
    for w in [1, 5, 8, 9, 10, 12, 15, 18, 20]:
        raw = focused_crit_raw(w, C)
        eff = crit_softcap(raw, C)
        print("   %3d  |  %6.1f  |  %6.1f%%" % (w, raw, eff))

    # ---- HP enemigo + jefes ----
    print("\n[3][4] HP EFECTIVO (dif 1)")
    print("  ronda | enemy_hp | horde_HP(~D) | boss_hp")
    bosses = load("bosses.json")
    boss_by_wave = {8: bosses["8"][0], 14: bosses["14"][0], 20: bosses["20"][0]}
    for w in range(1, 21):
        eh = enemy_eff_hp(w, 1, C)
        horde = eh * horde_density(w)
        bh = ""
        if w in boss_by_wave:
            bh = "%.0f" % boss_eff_hp(boss_by_wave[w]["hp"], w, 1, C)
        print("   %3d  |  %6.0f  |   %8.0f   |  %s" % (w, eh, horde, bh))

    # ---- DPS build decente + TTK ----
    print("\n[1] DPS build DECENTE (single+arco mixto) y TTK (dif 1)")
    print("  ronda | dps_hoard | enemy_hp | TTK_enemy | boss_hp | TTK_boss")
    for w in range(1, 21):
        crit = 15  # build decente = crit moderado fijo
        # dps hoard: promedio de arco (AoE) + single, como una build mixta decente
        dps_hoard = 0.5 * archetype_dps("arco(guadaña)", w, C, crit) + 0.5 * archetype_dps("single(pistola)", w, C, crit)
        # dps vs JEFE (blanco unico): una build decente enfocando fuego. El AoE solo pega
        # 1 vez al jefe, asi que cuenta como single-target: pistola + burst + arco(1 hit).
        dps_boss = (per_hit_damage(9, w, C, crit, single=True) * attack_rate(0.45, w)
                    + per_hit_damage(7, w, C, crit, single=True) * 3 * attack_rate(0.75, w)
                    + per_hit_damage(16, w, C, crit) * attack_rate(0.9, w))
        eh = enemy_eff_hp(w, 1, C)
        # TTK enemigo comun = HP / DPS aplicado a UN enemigo (arco pega 1 vez + pistola)
        dps_on_one = per_hit_damage(16, w, C, crit) * attack_rate(0.9, w) + per_hit_damage(9, w, C, crit, single=True) * attack_rate(0.45, w)
        ttk_e = eh / max(1.0, dps_on_one)
        bh = boss_by_wave.get(w)
        if bh:
            bhp = boss_eff_hp(bh["hp"], w, 1, C)
            ttk_b = bhp / max(1.0, dps_boss)
            print("   %3d  |  %7.0f  | %7.0f  |  %5.1fs   | %6.0f  | %5.1fs" % (w, dps_hoard, eh, ttk_e, bhp, ttk_b))
        else:
            print("   %3d  |  %7.0f  | %7.0f  |  %5.1fs   |    -    |   -" % (w, dps_hoard, eh, ttk_e))

    # ---- Arquetipos vs horda ----
    print("\n[5] DPS EFECTIVO POR ARQUETIPO CONTRA LA HORDA (dif 1, crit 12%)")
    rounds = [5, 8, 12, 16, 20]
    names = list(ARCHES.keys())
    hdr = "  %-16s |" % "arquetipo" + "".join(" r%-6d|" % r for r in rounds)
    print(hdr)
    print("  " + "-" * (len(hdr) - 2))
    base_ref = {}
    for n in names:
        row = "  %-16s |" % n
        for r in rounds:
            d = archetype_dps(n, r, C, 12)
            row += " %6.0f |" % d
            if r == 20:
                base_ref[n] = d
        print(row)
    # ratio mejor/peor a r20 (mide lo DESPAREJO)
    dmax = max(base_ref.values()); dmin = min(base_ref.values())
    best = [k for k, v in base_ref.items() if v == dmax][0]
    worst = [k for k, v in base_ref.items() if v == dmin][0]
    print("\n  DESPAREJO r20: mejor=%s (%.0f)  peor=%s (%.0f)  ratio=%.1fx" % (
        best, dmax, worst, dmin, dmax / max(1, dmin)))

if __name__ == "__main__":
    main()
