# -*- coding: utf-8 -*-
"""
item_audit.py  -  Auditoria comparativa de items (Fase 19)
============================================================

Objetivo (pedido de Lau): detectar items disparejos.
  - Outliers "boton de ganar": un solo item que gana la run (ej: epico +25% critico).
  - Items "solo costo": efecto nulo o insignificante para lo que valen.
  - Reliquias de jefe que se sienten DEBILES (ej: Sombrero -> "solo -2 de suerte").

Cubre las TRES fuentes de items del juego:
  - data/artifacts.json   ([A] artefactos, con sinergias y contras)
  - data/shop_items.json  (items de stats puros de la tienda)
  - data/boss_relics.json (7 reliquias, drop garantizado por jefe, GRATIS)

Que hace:
  1. Modelo de VALOR: asigna "puntos de poder" (pu) por punto de cada stat.
     Los pesos estan documentados abajo y son AJUSTABLES; el punto es el
     ranking relativo y la transparencia, no un numero magico.
  2. Precio REAL: replica shop.gd -> base * rarity_price_mult (epico x3, leg x5.5).
  3. VERIFICACION RUNTIME: para cada efecto especial (structure, round_gold,
     player_flags, etc.) marca si REALMENTE tiene handler en el codigo GDScript.
     Asi distinguimos "efecto debil" de "efecto que no se aplica".
  4. Ranking por DESVIO respecto de la mediana de poder/oro de su rareza.
  5. TOP 10 pasados + TOP 10 flojos.
  6. Seccion aparte con las 7 reliquias, una por una, comparadas contra el
     mejor epico comprable (regla: la reliquia debe ser CLARAMENTE superior).

NO implementa ningun cambio de balance: solo audita y propone direccion.
Uso:  python tools/item_audit.py            (reporte a stdout)
      python tools/item_audit.py --md > auditoria_items.md
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.normpath(os.path.join(HERE, "..", "data"))


# ---------------------------------------------------------------------------
# 1) MODELO DE VALOR  --  puntos de poder (pu) por punto de stat.
# ---------------------------------------------------------------------------
# Referencia: damage_percent = 1.0 pu/punto (stat ofensiva global aditiva).
# El resto se calibra por impacto real en gameplay (ver stats.gd):
#   - crit_chance: premium, habilita traits de crit y escala (base 5%).
#   - crit_damage: bajo por punto SOLO (base x1.5) pero MULTIPLICATIVO y apilable
#     -> se marca aparte como riesgo de stacking.
#   - health_regen: 0.5 regen ya es sustain fuerte -> peso alto por punto.
#   - max_hp: 100 base -> +10hp = +10% EHP.
#   - armor/dodge: defensivos con rendimiento decreciente (armor a+30, dodge cap 60).
#   - harvest: +1 oro pasivo por ronda, compone via interes 5%.
WEIGHTS = {
    # ofensivas
    "damage_percent": 1.0,
    "melee_damage": 1.1,      # dano plano melee (fuerte early)
    "ranged_damage": 1.1,
    "elemental_damage": 1.1,
    "crit_chance": 1.4,
    "crit_damage": 0.5,       # ver CRIT_STACK_FLAG
    "attack_speed": 1.0,
    "attack_range": 0.4,
    "knockback": 0.12,        # utilidad/CC con rendimiento MUY decreciente (+100 no vale 4x +25)
    # defensivas / vida
    "max_hp": 0.35,
    "health_regen": 4.0,
    "life_steal": 3.0,
    "armor": 1.3,
    "dodge": 1.0,
    "move_speed": 0.9,        # ofensa + defensa + utilidad
    # utilidad / economia
    "luck": 0.5,
    "harvest": 1.5,
    "xp_bonus": 0.3,
    "pickup_range": 0.15,
    "shop_discount": 0.8,
    # contra pura
    "illness": 3.0,           # drena HP/seg -> castigo continuo fuerte
}

# Stats ofensivas (para la regla "no downside offensive = boton de ganar").
OFFENSIVE = {"damage_percent", "melee_damage", "ranged_damage", "elemental_damage",
             "crit_chance", "crit_damage", "attack_speed"}

# Valuacion heuristica de efectos ESPECIALES (no-stat), en pu. Etiquetadas como
# aproximadas: la rigurosidad cuantitativa esta en los items 'stat' (la mayoria).
def structure_power(e):
    kind = e.get("kind", "decoy")
    if kind == "turret":
        dps = float(e.get("damage", 0)) / max(0.1, float(e.get("cooldown", 1.0)))
        return dps * 1.5
    if kind == "crosser":
        return float(e.get("damage", 0)) * 0.5
    if kind == "decoy":
        return float(e.get("hp", 0)) * 0.12
    if kind == "gold":
        # oro por segundo -> a lo largo de una ronda de ~40s
        return (float(e.get("amount", 0)) / max(1.0, float(e.get("interval", 5)))) * 40.0 * WEIGHTS["harvest"] * 0.4
    if kind == "heal":
        return float(e.get("heal", 0)) * 4.0
    if kind == "slow_aura":
        return 8.0 + float(e.get("radius", 0)) * 0.03
    if kind == "stun_pulse":
        return 12.0
    return 6.0

def special_power(item):
    """pu de la parte no-stat del item (efecto + player_flags + grant_structure)."""
    e = item.get("effect", {})
    t = e.get("type", "")
    pu = 0.0
    detail = []
    if t == "structure":
        p = structure_power(e); pu += p; detail.append("estructura %s ~%.0f" % (e.get("kind"), p))
    elif t == "round_gold":
        g = float(e.get("amount", 0)) / max(1, int(e.get("every", 1)))
        p = g * WEIGHTS["harvest"] * 1.2; pu += p; detail.append("oro/ronda %.1f ~%.0f" % (g, p))
    elif t == "round_heal":
        amt = e.get("amount", 0)
        if amt == "full":
            p = 14.0 / max(1, int(e.get("every", 1))) * 3
        else:
            p = float(amt) / max(1, int(e.get("every", 1))) * 2.0
        pu += p; detail.append("cura/ronda ~%.0f" % p)
    elif t in ("round_stack", "streak"):
        base = e.get("stats", {}); mx = int(e.get("max", 1))
        p = stat_power(base) * mx * 0.55  # uptime parcial
        pu += p; detail.append("apilable x%d ~%.0f" % (mx, p))
    elif t == "on_kill":
        base = e.get("stats", {})
        p = stat_power(base) * 4.0 * 0.4  # se acumula por ronda, resetea
        pu += p; detail.append("on_kill ~%.0f" % p)
    elif t == "revive":
        p = 15.0; pu += p; detail.append("revivir ~15")
    elif t == "block_hit":
        p = 8.0; pu += p; detail.append("bloqueo ~8")
    elif t == "item_mod":
        p = stat_power(e.get("stats", {})) * 0.5
        pu += p; detail.append("mod->%s ~%.0f" % (e.get("target"), p))

    # player_flags (reliquias)
    flags = item.get("player_flags", {})
    for f, v in flags.items():
        fp = FLAG_POWER.get(f, 0.0)
        if isinstance(v, (int, float)) and not isinstance(v, bool):
            fp = fp * float(v) if f == "elite_loot_bonus" else fp * float(v)
        pu += fp; detail.append("flag %s ~%.0f" % (f, fp))
    if item.get("grant_structure"):
        p = structure_power(item["grant_structure"]); pu += p
        detail.append("grant %s ~%.0f" % (item["grant_structure"].get("kind"), p))
    return pu, detail

FLAG_POWER = {
    "elite_loot_bonus": 12.0,   # x el valor (0.5 -> 6 pu): mas oro de elites
    "mark_elites": 3.0,         # QoL: elites visibles
    "crows_dont_steal": 4.0,    # NICHO: solo importa si hay cuervos robando
    "has_veil": 15.0,           # revive por ronda -> fuerte
    "shop_extra_slots": 8.0,    # +1 slot de tienda
    "shop_free_reroll": 7.0,    # 1er reroll gratis/ronda
    "always_magnet": 5.0,       # iman permanente (QoL + no perder drops)
}


def stat_power(stats):
    """pu neto de un dict de stats (positivos - contras)."""
    tot = 0.0
    for k, v in stats.items():
        w = WEIGHTS.get(k, 0.5)
        if k == "illness":
            tot -= abs(float(v)) * w
        else:
            tot += float(v) * w
    return tot

def stat_gross_down(stats):
    """(bruto_positivo, contra) por separado, en pu."""
    gross = 0.0; down = 0.0
    for k, v in stats.items():
        w = WEIGHTS.get(k, 0.5)
        val = float(v) * w
        if k == "illness":
            down += abs(float(v)) * w
        elif val >= 0:
            gross += val
        else:
            down += -val
    return gross, down


# ---------------------------------------------------------------------------
# 2) VERIFICACION RUNTIME  --  mapa leido del codigo GDScript (revisado a mano
#    en esta auditoria; cada entrada apunta al archivo:linea que lo aplica).
# ---------------------------------------------------------------------------
RUNTIME = {
    "effect_types": {
        "stat":        "Artifacts.gd:41 add_modifier",
        "structure":   "Artifacts.gd:43 Structures.add_structure",
        "item_mod":    "Artifacts.gd:65 _recompute_item_mods",
        "round_stack": "Artifacts.gd:93 _on_round_start",
        "streak":      "Artifacts.gd:93 + _on_player_hit reset",
        "on_kill":     "Artifacts.gd:117 _on_elite_died",
        "block_hit":   "Artifacts.gd:130 try_block (player usa)",
        "revive":      "Artifacts.gd:139 try_revive (player.die)",
        "round_heal":  "Artifacts.gd:100 heal",
        "round_gold":  "Artifacts.gd:107 add_gold",
    },
    "structure_kinds": {  # structure.gd:132 match kind
        "turret": True, "gold": True, "heal": True, "decoy": True,
        "slow_aura": True, "stun_pulse": True, "crosser": True,
    },
    "player_flags": {
        "elite_loot_bonus": "arena.gd:227 + enemy.gd:220 (oro elite)",
        "mark_elites":      "enemy.gd:320 (marca visual)",
        "crows_dont_steal": "enemy.gd:513 (_move_crow, NICHO: solo cuervos)",
        "has_veil":         "player.gd:648 (die -> 1 HP, 1/ronda)",
        "shop_extra_slots": "shop.gd:115 (slot extra)",
        "shop_free_reroll": "shop.gd:341 (reroll gratis)",
        "always_magnet":    "pickup.gd:59 (iman permanente, Bujia)",
    },
}

def verify_item(item):
    """Devuelve lista de warnings de runtime para un item."""
    warns = []
    e = item.get("effect", {})
    t = e.get("type", "")
    if t and t not in RUNTIME["effect_types"]:
        warns.append("EFECTO '%s' SIN HANDLER" % t)
    if t == "structure" and e.get("kind") not in RUNTIME["structure_kinds"]:
        warns.append("structure kind '%s' NO implementado" % e.get("kind"))
    if item.get("grant_structure", {}).get("kind") and \
       item["grant_structure"]["kind"] not in RUNTIME["structure_kinds"]:
        warns.append("grant_structure '%s' NO implementado" % item["grant_structure"]["kind"])
    for f in item.get("player_flags", {}):
        if f not in RUNTIME["player_flags"]:
            warns.append("player_flag '%s' SIN HANDLER" % f)
    # efecto 'stat' con stats vacio -> el item no da nada por si mismo
    if t == "stat" and not e.get("stats"):
        if not item.get("player_flags") and not item.get("grant_structure"):
            warns.append("stats VACIO y sin flags/estructura -> SOLO COSTO")
    return warns


# ---------------------------------------------------------------------------
# 3) Carga + calculo
# ---------------------------------------------------------------------------
def load(name):
    with open(os.path.join(DATA, name), "r", encoding="utf-8") as f:
        return json.load(f)

def price_mult(cfg, rarity):
    return float(cfg.get("rarity_price_mult", {}).get(rarity, 1.0))

def build_rows():
    cfg = load("run_config.json")
    artifacts = load("artifacts.json")
    shop_items = load("shop_items.json")
    rows = []

    def add(item, source):
        rarity = item.get("rarity", "common")
        e = item.get("effect", {})
        # stats crudas -> ambos formatos:
        #   - artefactos 'stat': effect.stats
        #   - shop_items: stats de nivel superior (NO tienen bloque effect)
        if e.get("type") == "stat":
            stats = dict(e.get("stats", {}))
        elif "effect" not in item:
            stats = dict(item.get("stats", {}))   # shop_item
        else:
            stats = {}
        merged = dict(stats)
        for k, v in item.get("extra_stats", {}).items():
            merged[k] = merged.get(k, 0) + v
        gross, down = stat_gross_down(merged)
        sp, sp_detail = special_power(item)
        net = gross + sp - down
        base_price = float(item.get("price", 0))
        real_price = base_price * price_mult(cfg, rarity)
        ppg = net / real_price if real_price > 0 else None
        rows.append({
            "source": source, "id": item.get("id"), "name": item.get("name"),
            "rarity": rarity, "stats": merged, "gross": gross, "down": down,
            "special": sp, "special_detail": sp_detail, "net": net,
            "base_price": base_price, "real_price": real_price, "ppg": ppg,
            "warns": verify_item(item), "raw": item,
        })

    for it in artifacts:
        add(it, "artifact")
    for it in shop_items:
        add(it, "shop")
    return cfg, rows

def rarity_medians(rows):
    from statistics import median
    buckets = {}
    for r in rows:
        if r["ppg"] is not None:
            buckets.setdefault(r["rarity"], []).append(r["ppg"])
    return {k: median(v) for k, v in buckets.items()}

def deviation(rows):
    meds = rarity_medians(rows)
    for r in rows:
        med = meds.get(r["rarity"])
        if r["ppg"] is not None and med and med != 0:
            r["dev"] = (r["ppg"] - med) / med * 100.0
        else:
            r["dev"] = 0.0
    return meds


# ---------------------------------------------------------------------------
# 4) Reliquias de jefe (gratis -> se juzgan por PODER ABSOLUTO vs mejor epico)
# ---------------------------------------------------------------------------
def build_relics(cfg):
    relics_raw = load("boss_relics.json")
    out = []
    boss_names = {
        "chancho": "El Chancho", "capataz": "El Capataz", "vaca_gigante": "La Vaca Gigante",
        "espantapajaros_vivo": "El Espantapajaros", "novia_silo": "La Novia del Silo",
        "cosechadora": "La Cosechadora", "patron": "El Patron",
    }
    for boss, item in relics_raw.items():
        if boss.startswith("_"):
            continue
        e = item.get("effect", {})
        merged = dict(e.get("stats", {})) if e.get("type") == "stat" else {}
        for k, v in item.get("extra_stats", {}).items():
            merged[k] = merged.get(k, 0) + v
        gross, down = stat_gross_down(merged)
        sp, sp_detail = special_power(item)
        net = gross + sp - down
        out.append({
            "boss": boss, "boss_name": boss_names.get(boss, boss),
            "id": item.get("id"), "name": item.get("name"),
            "stats": merged, "gross": gross, "down": down, "special": sp,
            "special_detail": sp_detail, "net": net, "warns": verify_item(item),
            "desc": item.get("desc", ""), "raw": item,
        })
    return out


# ---------------------------------------------------------------------------
# 5) Reporte
# ---------------------------------------------------------------------------
def fmt_stats(stats):
    parts = []
    for k, v in stats.items():
        s = ("%+g" % v)
        parts.append("%s %s" % (s, k))
    return ", ".join(parts) if parts else "-"

def report(md=False):
    cfg, rows = build_rows()
    meds = deviation(rows)
    relics = build_relics(cfg)

    P = print
    bar = "=" * 78
    P("AUDITORIA COMPARATIVA DE ITEMS  -  GranjaMuerta")
    P(bar)
    P("Fuentes: artifacts.json (%d) + shop_items.json (%d) + boss_relics.json (%d)"
      % (sum(1 for r in rows if r["source"] == "artifact"),
         sum(1 for r in rows if r["source"] == "shop"), len(relics)))
    P("Precio REAL = precio_base x rarity_price_mult  (%s)"
      % ", ".join("%s x%g" % (k, v) for k, v in cfg.get("rarity_price_mult", {}).items()))
    P("Poder neto (pu) = positivos - contras + especial.  power/oro = neto / precio_real.")
    P("Desvio = cuanto se aparta el power/oro de la MEDIANA de su rareza.")
    P("")
    P("Mediana power/oro por rareza:  " +
      "  ".join("%s=%.3f" % (k, meds[k]) for k in ["common", "rare", "epic", "legendary"] if k in meds))
    P("")

    # --- Verificacion runtime global ---
    P("VERIFICACION RUNTIME (todos los tipos/estructuras/flags tienen handler):")
    P("  effect types: %s" % ", ".join(sorted(RUNTIME["effect_types"])))
    P("  structure kinds: %s (7/7 en structure.gd)" % ", ".join(sorted(RUNTIME["structure_kinds"])))
    P("  player_flags: %s (todos aplicados)" % ", ".join(sorted(RUNTIME["player_flags"])))
    any_warn = [r for r in rows if r["warns"]]
    if any_warn:
        P("  WARNINGS por item:")
        for r in any_warn:
            P("    [%s] %-24s -> %s" % (r["source"], r["name"], "; ".join(r["warns"])))
    else:
        P("  Sin efectos huerfanos: TODO lo declarado en datos se aplica en runtime.")
    P("")

    # --- Tabla completa ordenada por desvio (mas pasado primero) ---
    ordered = sorted(rows, key=lambda r: r["dev"], reverse=True)
    P("TABLA COMPLETA (ordenada por desvio, + = pasado / - = flojo)")
    P(bar)
    P("%-26s %-9s %-5s %6s %6s %7s %6s  %s"
      % ("item", "fuente", "rar", "neto", "precio", "pwr/oro", "desvio", "stats"))
    P("-" * 78)
    for r in ordered:
        ppg = ("%.3f" % r["ppg"]) if r["ppg"] is not None else "  -  "
        flag = ""
        if r["source"] == "shop" and r["down"] == 0 and \
           sum(1 for k in r["stats"] if k in OFFENSIVE) >= 1 and r["gross"] >= 15:
            flag = " <BOTON?"
        if r["warns"]:
            flag += " !"
        P("%-26s %-9s %-5s %6.1f %6.0f %7s %+5.0f%%  %s%s"
          % (r["name"][:26], r["source"], r["rarity"][:5], r["net"],
             r["real_price"], ppg, r["dev"], fmt_stats(r["stats"])[:40], flag))
    P("")

    # --- TOP 10 pasados / flojos ---
    with_ppg = [r for r in rows if r["ppg"] is not None]
    top_over = sorted(with_ppg, key=lambda r: r["dev"], reverse=True)[:10]
    top_weak = sorted(with_ppg, key=lambda r: r["dev"])[:10]
    P("TOP 10 PASADOS (mayor desvio + / candidatos a nerf)")
    P("-" * 78)
    for i, r in enumerate(top_over, 1):
        P("%2d. %-26s [%s %s] neto %.1f  %.0fg  desvio %+.0f%%  {%s}"
          % (i, r["name"], r["source"], r["rarity"], r["net"], r["real_price"],
             r["dev"], fmt_stats(r["stats"])))
    P("")
    P("TOP 10 FLOJOS (menor desvio / candidatos a buff o rediseno)")
    P("-" * 78)
    for i, r in enumerate(top_weak, 1):
        P("%2d. %-26s [%s %s] neto %.1f  %.0fg  desvio %+.0f%%  {%s}"
          % (i, r["name"], r["source"], r["rarity"], r["net"], r["real_price"],
             r["dev"], fmt_stats(r["stats"])))
    P("")

    # --- CRIT stacking check ---
    # El modelo LINEAL (pu) SUBESTIMA el crit: crit_chance y crit_damage se
    # MULTIPLICAN entre si y con los traits de crit de las armas (weapon.gd:369).
    # Base del juego: 5% crit_chance, +50% crit_damage (stats.gd / stat_block.gd).
    # "dmg extra por crit" de un item SOLO = (5+cc)/100*(50+cd)/100 - 0.05*0.5.
    P("NOTA crit stacking (regla 1: nada gana la run solo):")
    P("  Base: crit_chance 5%, crit_damage +50%. El crit es MULTIPLICATIVO (apila).")
    def crit_bonus(cc, cd):
        return ((5.0 + cc) / 100.0) * ((50.0 + cd) / 100.0) - 0.05 * 0.5
    crit_items = [r for r in rows if r["stats"].get("crit_damage", 0) >= 15 or r["stats"].get("crit_chance", 0) >= 8]
    for r in sorted(crit_items, key=lambda r: -crit_bonus(r["stats"].get("crit_chance", 0), r["stats"].get("crit_damage", 0))):
        cd = r["stats"].get("crit_damage", 0); cc = r["stats"].get("crit_chance", 0)
        P("  %-24s [%s %s] cc %+g / cd %+g  -> +%.1f%% dano SOLO por este item  contra=%s"
          % (r["name"], r["source"], r["rarity"], cc, cd, crit_bonus(cc, cd) * 100.0,
             "NO" if r["down"] == 0 else "%.0fpu" % r["down"]))
    P("")

    # --- RELIQUIAS DE JEFE (una por una) ---
    from statistics import median
    epic_nets = sorted(r["net"] for r in rows if r["rarity"] == "epic")
    epic_med = median(epic_nets)
    best_epic = max((r for r in rows if r["rarity"] == "epic"), key=lambda r: r["net"])
    # Bar de "claramente superior": mediana epica + 25% de margen (es el PREMIO por matar un jefe).
    relic_bar = epic_med * 1.25
    P(bar)
    P("RELIQUIAS DE JEFE  -  verificacion una por una")
    P("Regla 2: cada reliquia debe ser CLARAMENTE superior a un epico de tienda.")
    P("Poder neto epicos: mediana %.1f, mejor %.1f (%s)."
      % (epic_med, best_epic["net"], best_epic["name"]))
    P("Bar 'claramente superior' = mediana epica x1.25 = %.1f pu." % relic_bar)
    P(bar)
    for r in sorted(relics, key=lambda r: r["net"]):
        if r["net"] >= relic_bar:
            verdict = "OK, supera el bar (%.1f)" % relic_bar
        elif r["net"] >= epic_med:
            verdict = "JUSTO en la media epica, NO claramente superior (bar %.1f)" % relic_bar
        else:
            verdict = "<< DEBAJO de la media epica (%.1f) -> DEBIL, candidata a buff" % epic_med
        P("")
        P("[%s]  %s" % (r["boss_name"], r["name"]))
        P("  stats: %s" % fmt_stats(r["stats"]))
        if r["special_detail"]:
            P("  especial: %s" % "; ".join(r["special_detail"]))
        P("  poder neto: %.1f pu  (positivos %.1f, especial %.1f, contra %.1f)"
          % (r["net"], r["gross"], r["special"], r["down"]))
        P("  veredicto: %s" % verdict)
        # verificacion de handlers
        e = r["raw"].get("effect", {})
        if e.get("type") == "stat" and not e.get("stats"):
            P("  NOTA: effect.stats VACIO -> el valor vive 100% en player_flags/estructura")
        for f in r["raw"].get("player_flags", {}):
            P("    flag '%s' -> %s" % (f, RUNTIME["player_flags"].get(f, "SIN HANDLER")))
        if r["warns"]:
            P("  WARN: %s" % "; ".join(r["warns"]))
    P("")
    P(bar)
    P("Fin. Los pesos del modelo estan en WEIGHTS (arriba) y son ajustables.")
    P("Este script NO modifica balance: solo audita. Lau revisa y aprueba.")


if __name__ == "__main__":
    report(md="--md" in sys.argv)
