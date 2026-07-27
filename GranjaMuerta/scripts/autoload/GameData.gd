## GameData: carga los pools de datos balanceables (JSON) y utilidades de stats.
## Nada de balance vive en código: todo sale de data/*.json.
extends Node

# Metadatos de cada stat para generar descripciones legibles.
# pct=true -> se muestra con "%".
const STAT_INFO := {
	"max_hp": {"name": "HP máx", "pct": false},
	"health_regen": {"name": "Regeneración", "pct": false},
	"life_steal": {"name": "Robo de vida", "pct": true},
	"damage_percent": {"name": "Daño", "pct": true},
	"melee_damage": {"name": "Daño melee", "pct": false},
	"ranged_damage": {"name": "Daño a distancia", "pct": false},
	"elemental_damage": {"name": "Daño elemental", "pct": false},
	"crit_chance": {"name": "Crítico", "pct": true},
	"crit_damage": {"name": "Daño crítico", "pct": true},
	"attack_speed": {"name": "Vel. de ataque", "pct": true},
	"attack_range": {"name": "Rango", "pct": true},
	"knockback": {"name": "Empuje", "pct": true},
	"armor": {"name": "Armadura", "pct": false},
	"dodge": {"name": "Esquiva", "pct": true},
	"move_speed": {"name": "Velocidad", "pct": true},
	"luck": {"name": "Suerte", "pct": true},
	"harvest": {"name": "Cosecha", "pct": false},
	"xp_bonus": {"name": "XP", "pct": true},
	"pickup_range": {"name": "Imán", "pct": true},
	"shop_discount": {"name": "Descuento tienda", "pct": true},
	"illness": {"name": "Enfermedad", "pct": false},
}

# Descripción de una línea de cada stat (para tooltips del panel de build/tienda).
const STAT_DESC := {
	"max_hp": "Vida máxima: cuánto aguantás antes de caer.",
	"health_regen": "Regeneración: HP que recuperás por segundo.",
	"life_steal": "Robo de vida: chance de curarte al pegar.",
	"damage_percent": "Daño: multiplica todo el daño que hacés.",
	"melee_damage": "Daño melee: se suma al daño de tus armas cuerpo a cuerpo.",
	"ranged_damage": "Daño a distancia: se suma al daño de tus armas de proyectil.",
	"elemental_damage": "Daño elemental: se suma al daño de fuego, tesla y aura.",
	"crit_chance": "Crítico: probabilidad de pegar un golpe crítico.",
	"crit_damage": "Daño crítico: cuánto más pega un golpe crítico.",
	"attack_speed": "Vel. de ataque: qué tan seguido atacan tus armas.",
	"attack_range": "Rango: alcance de tus armas.",
	"knockback": "Empuje: cuánto mandás a volar a los enemigos al golpear.",
	"armor": "Armadura: reduce el daño recibido (rinde menos al acumular).",
	"dodge": "Esquiva: chance de esquivar un golpe (tope 60%).",
	"move_speed": "Velocidad: qué tan rápido te movés.",
	"luck": "Suerte: mejores rangos en la tienda y más drops.",
	"harvest": "Cosecha: oro pasivo al final de cada ronda.",
	"xp_bonus": "XP: experiencia extra por cada gema recogida.",
	"pickup_range": "Imán: distancia a la que atraés gemas y oro.",
	"shop_discount": "Descuento tienda: baja los precios de todo.",
	"illness": "Enfermedad: te drena vida de a poco (con tope y piso; el Vagabundo la invierte).",
}

func stat_desc(stat: String) -> String:
	return str(STAT_DESC.get(stat, GameData.STAT_INFO.get(stat, {}).get("name", stat)))

var run_config: Dictionary = {}
var level_upgrades: Array = []
var shop_items: Array = []

var ranks: Dictionary = {}
var categories: Array = []            # lista ordenada (para el HUD)
var categories_by_id: Dictionary = {} # id -> def
var weapons: Array = []               # lista de defs de arma
var weapons_by_id: Dictionary = {}    # id -> def
var artifacts: Array = []
var artifacts_by_id: Dictionary = {}
var clothing: Array = []
var clothing_by_id: Dictionary = {}
var clothing_sets: Dictionary = {}
var characters: Array = []
var characters_by_id: Dictionary = {}
var sectors: Array = []
var sectors_by_id: Dictionary = {}
var enemies: Array = []
var enemies_by_id: Dictionary = {}
var elite_modifiers: Array = []
var elite_modifiers_by_id: Dictionary = {}
var bosses: Dictionary = {}
var boss_relics: Dictionary = {}        # boss_id -> def de reliquia
var _icon_alias: Dictionary = {}        # id de item -> id del archivo de ícono a reusar
var events: Array = []
var descriptions: Dictionary = {}       # { weapons/artifacts/clothing/enemies/bosses: { id: desc } }

## Elige un boss al azar del slot de esa ronda (pool rotativo). {} si no hay.
func boss_for_wave(wave: int) -> Dictionary:
	var slot: Array = bosses.get(str(wave), [])
	if slot.is_empty():
		return {}
	return slot[randi() % slot.size()]

func _ready() -> void:
	run_config = _load_json("res://data/run_config.json", {})
	level_upgrades = _load_json("res://data/level_upgrades.json", [])
	shop_items = _load_json("res://data/shop_items.json", [])
	ranks = _load_json("res://data/ranks.json", {})
	categories = _load_json("res://data/categories.json", [])
	weapons = _load_json("res://data/weapons.json", [])
	artifacts = _load_json("res://data/artifacts.json", [])
	clothing = _load_json("res://data/clothing.json", [])
	clothing_sets = _load_json("res://data/clothing_sets.json", {})
	for c in categories:
		categories_by_id[c["id"]] = c
	for w in weapons:
		weapons_by_id[w["id"]] = w
	characters = _load_json("res://data/characters.json", [])
	sectors = _load_json("res://data/sectors.json", [])
	enemies = _load_json("res://data/enemies.json", [])
	elite_modifiers = _load_json("res://data/elite_modifiers.json", [])
	bosses = _load_json("res://data/bosses.json", {})
	boss_relics = _load_json("res://data/boss_relics.json", {})
	descriptions = _load_json("res://data/descriptions.json", {})
	events = _load_json("res://data/events.json", [])
	for a in artifacts:
		artifacts_by_id[a["id"]] = a
	for p in clothing:
		clothing_by_id[p["id"]] = p
	for c in characters:
		characters_by_id[c["id"]] = c
	for s in sectors:
		sectors_by_id[s["id"]] = s
	for e in enemies:
		enemies_by_id[e["id"]] = e
	for m in elite_modifiers:
		elite_modifiers_by_id[m["id"]] = m
	# Alias de ícono declarados en datos (hoy: reliquias de jefe con arte prestada).
	for rk in boss_relics:
		var rd = boss_relics[rk]
		if typeof(rd) != TYPE_DICTIONARY:
			continue                    # saltea la clave "_comment" (String) del JSON
		if rd.has("icon"):
			_icon_alias[str(rd.get("id", ""))] = str(rd["icon"])

	# Chequeo de integridad en modo dev (GM_INTEGRITY=1): loguea items de datos que
	# no son alcanzables en ningún pool, o sin descripción/ícono. Ver integrity_check().
	if OS.has_environment("GM_INTEGRITY"):
		call_deferred("_run_integrity_check")

## Verifica que todo item/arma/artefacto de datos sea ALCANZABLE (aparece en algún
## pool), tenga descripción propia y (si corresponde) ícono. Devuelve la lista de
## problemas. Se corre en dev para cazar "items que no aparecen".
func integrity_check() -> Dictionary:
	var RAR_ITEM := ["common", "rare", "epic"]
	var RAR_ART := ["common", "rare", "epic", "legendary"]
	var unreachable: Array = []      # no aparece en ningún pool -> el jugador NUNCA lo ve
	var no_desc: Array = []          # cae al texto genérico
	var no_icon: Array = []          # muestra placeholder
	var bad_rarity: Array = []       # rareza inválida -> el roller lo filtra
	var bad_category: Array = []     # categoría inexistente

	# Armas de personaje (arranque de cada personaje) -> alcanzables aunque no estén en tienda.
	var char_weapons := {}
	for c in characters:
		char_weapons[str(c.get("weapon", ""))] = true

	for w in weapons:
		var id := str(w.get("id", ""))
		var is_char_flag := bool(w.get("character_weapon", false))
		var is_char_start: bool = char_weapons.has(id)
		# Alcanzable si: aparece en tienda (no flag de personaje) O es el arma inicial de alguien.
		if is_char_flag and not is_char_start:
			unreachable.append("arma %s: character_weapon=true pero no es arma inicial de ningún personaje" % id)
		if is_char_start and not is_char_flag:
			# No es error fatal, pero significa que sale EN TIENDA además de ser arma de personaje.
			unreachable.append("arma %s: es arma inicial de un personaje pero NO tiene character_weapon=true (sale en tienda)" % id)
		if not descriptions.get("weapons", {}).has(id):
			no_desc.append("arma " + id)
		if weapon_icon(id) == null:
			no_icon.append("arma " + id)
		for cat in w.get("categories", []):
			if not categories_by_id.has(cat):
				bad_category.append("arma %s -> categoría '%s'" % [id, cat])

	for a in artifacts:
		var id := str(a.get("id", ""))
		var rar := str(a.get("rarity", "common"))
		if rar not in RAR_ART:
			bad_rarity.append("artefacto %s: rareza '%s'" % [id, rar])
		if not descriptions.get("artifacts", {}).has(id):
			no_desc.append("artefacto " + id)
		if artifact_icon(id) == null:
			no_icon.append("artefacto " + id)
		for cat in a.get("categories", []):
			if not categories_by_id.has(cat):
				bad_category.append("artefacto %s -> categoría '%s'" % [id, cat])

	for it in shop_items:
		var id := str(it.get("id", ""))
		var rar := str(it.get("rarity", "common"))
		if rar not in RAR_ITEM:
			# El roller de items nunca devuelve 'legendary' -> un item legendario NO aparece.
			bad_rarity.append("item %s: rareza '%s' (el pool de tienda no la ofrece)" % [id, rar])

	for e in enemies:
		var id := str(e.get("id", ""))
		if not descriptions.get("enemies", {}).has(id):
			no_desc.append("enemigo " + id)
		if enemy_sprite(id) == null:
			no_icon.append("enemigo " + id)

	# Vestimenta (Fase 20): cada pieza debe tener ícono. Sin arte -> emblema tintado.
	for p in clothing:
		var id := str(p.get("id", ""))
		if clothing_icon(id) == null:
			no_icon.append("vestimenta " + id)

	# Jefes (Fase 20-d): cada jefe debe tener sprite. Sin arte -> placeholder polígono.
	var seen_boss := {}
	for wv in bosses:
		if typeof(bosses[wv]) != TYPE_ARRAY:
			continue                     # saltea "_comment"
		for bd in bosses[wv]:
			var id := str(bd.get("id", ""))
			if id == "" or seen_boss.has(id):
				continue
			seen_boss[id] = true
			if boss_sprite(id) == null:
				no_icon.append("jefe " + id)

	return {
		"unreachable": unreachable, "no_desc": no_desc,
		"no_icon": no_icon, "bad_rarity": bad_rarity, "bad_category": bad_category,
	}

func _run_integrity_check() -> void:
	var r := integrity_check()
	print("\n===== INTEGRITY CHECK (Fase 12) =====")
	for key in ["unreachable", "bad_rarity", "bad_category", "no_desc", "no_icon"]:
		var arr: Array = r[key]
		print("--- %s: %d ---" % [key, arr.size()])
		for line in arr:
			print("   ", line)
	print("===== FIN INTEGRITY =====\n")
	if OS.has_environment("GM_INTEGRITY_QUIT"):
		get_tree().quit()

func _load_json(path: String, fallback):
	if not FileAccess.file_exists(path):
		push_warning("GameData: no existe " + path)
		return fallback
	var f := FileAccess.open(path, FileAccess.READ)
	var txt := f.get_as_text()
	var parsed = JSON.parse_string(txt)
	if parsed == null:
		push_error("GameData: JSON inválido en " + path)
		return fallback
	return parsed

## ---------- Rangos ----------

func weapon_def(id: String) -> Dictionary:
	return weapons_by_id.get(id, {})

func artifact_def(id: String) -> Dictionary:
	return artifacts_by_id.get(id, {})

func clothing_def(id: String) -> Dictionary:
	return clothing_by_id.get(id, {})

func character_def(id: String) -> Dictionary:
	return characters_by_id.get(id, {})

func enemy_def(id: String) -> Dictionary:
	return enemies_by_id.get(id, {})

## Enemigos disponibles hasta cierta dificultad (columna "desde dif.").
func enemies_for_difficulty(diff: int) -> Array:
	return enemies.filter(func(e): return int(e.get("from_diff", 1)) <= diff)

func sector_def(id: String) -> Dictionary:
	return sectors_by_id.get(id, {})

## Costo de subir un upgrade del nivel actual al siguiente.
## Costo de subir un upgrade al siguiente nivel (Fase 18: curva GEOMÉTRICA).
## cost = round(base * g^nivel_actual), g = meta_upgrade_cost_growth (datos).
## Suave al inicio (nivel 0 = base) y cada nivel bastante más caro que el anterior,
## para que la meta-progresión dure ~40-60 runs sin trivializarse en 6.
func upgrade_cost(upg: Dictionary, current_level: int) -> Dictionary:
	var cost: Dictionary = {}
	var base: Dictionary = upg.get("cost", {})
	var g: float = float(run_config.get("meta_upgrade_cost_growth", 1.6))
	for k in base:
		cost[k] = maxi(1, int(round(float(base[k]) * pow(g, current_level))))
	return cost

## Texto legible del efecto de un artefacto (para tienda / panel de build).
func describe_artifact(def: Dictionary) -> String:
	var e: Dictionary = def.get("effect", {})
	var t: String = e.get("type", "")
	var out := ""
	match t:
		"stat": out = describe_stats(e.get("stats", {}))
		"round_stack": out = "Por ronda: %s (máx %d)" % [describe_stats(e.get("stats", {})), int(e.get("max", 1))]
		"streak": out = "Por ronda sin recibir daño: %s (máx %d)" % [describe_stats(e.get("stats", {})), int(e.get("max", 1))]
		"on_kill": out = "Por élite matado: %s (se resetea)" % describe_stats(e.get("stats", {}))
		"round_heal":
			var amt = e.get("amount", 0)
			var every := int(e.get("every", 1))
			var is_full: bool = typeof(amt) == TYPE_STRING and str(amt) == "full"
			out = "Cura %s al inicio de ronda%s" % ["total" if is_full else str(amt) + " HP", "" if every <= 1 else " (cada %d)" % every]
		"round_gold": out = "+%d oro cada %d rondas" % [int(e.get("amount", 0)), int(e.get("every", 1))]
		"block_hit": out = "Bloquea 1 golpe cada %d s" % int(e.get("cooldown", 20))
		"revive": out = "Revive con %d%% HP (1 vez)" % int(float(e.get("hp_pct", 0.3)) * 100)
		"item_mod": out = "Potencia a: %s" % str(e.get("target", "?")).capitalize()
		"structure": out = "Estructura [%s] (HP propio, reaparece por ronda)" % str(e.get("kind", ""))
		_: out = t
	var extra: Dictionary = def.get("extra_stats", {})
	if not extra.is_empty():
		out += "\n" + describe_stats(extra)
	return out

## Descripción de colección (humor rural) de un item. kind: weapons/artifacts/
## clothing/enemies/bosses. Cae a la desc de la Reliquia o a un texto genérico.
func item_desc(kind: String, id: String) -> String:
	var group: Dictionary = descriptions.get(kind, {})
	if group.has(id):
		return str(group[id])
	for rk in boss_relics:
		var rd = boss_relics[rk]
		if typeof(rd) != TYPE_DICTIONARY:
			continue                    # saltea la clave "_comment" (String) del JSON
		if str(rd.get("id", "")) == id:
			return str(rd.get("desc", ""))
	return "Cosa de la granja. Nadie recuerda bien de dónde salió, pero acá está."

## ---------- Popup de pickup (drop de reliquia / vestimenta / futuro) ----------

## Frases humanas para los efectos ESPECIALES de reliquias (player_flags): lo que
## el popup viejo no mostraba y por eso "no se entendía".
const FLAG_TEXT := {
	"elite_loot_bonus": "los élites sueltan más botín",
	"mark_elites": "los élites quedan marcados en pantalla",
	"crows_dont_steal": "los cuervos ya no te roban oro",
	"has_veil": "revivís a 1 HP la 1ra muerte de cada ronda",
	"shop_extra_slots": "+1 casillero en la tienda",
	"shop_free_reroll": "1er reroll gratis por ronda",
	"always_magnet": "imán permanente: los drops vuelan hacia vos",
}

## Frase amigable de UNA stat para el popup (más natural que describe_stats crudo:
## "cura 2/seg" en vez de "+2 Regeneración", "+20 HP" en vez de "+20 HP máx").
func friendly_stat(stat: String, amount: float) -> String:
	var a := str(int(abs(amount))) if abs(amount) == roundf(abs(amount)) else str(snappedf(abs(amount), 0.1))
	match stat:
		"max_hp": return ("+" if amount >= 0.0 else "-") + a + " HP"
		"health_regen":
			return "cura " + a + "/seg" if amount >= 0.0 else "-" + a + "/seg de regeneración"
		"illness": return "+" + a + " Enfermedad"
	var info: Dictionary = STAT_INFO.get(stat, {"name": stat, "pct": false})
	var pct := "%" if info["pct"] else ""
	return ("+" if amount >= 0.0 else "-") + a + pct + " " + str(info["name"])

## Separa un def de pickup en DOS líneas legibles: qué hace (positivos + efectos
## especiales) y su costo (negativos + Enfermedad). Sirve para reliquias
## (effect.stats + extra_stats + player_flags + grant_structure), vestimenta
## (stats sueltas) y cualquier pickup futuro (structure/round/revive/etc).
func pickup_lines(def: Dictionary) -> Dictionary:
	var eff: Array[String] = []
	var cost: Array[String] = []
	# 1) Bloques de stats: effect.stats (type=stat) o stats de nivel superior (vestimenta), + extra_stats.
	var e: Dictionary = def.get("effect", {})
	var etype := str(e.get("type", ""))
	var stat_dicts: Array = []
	if etype == "stat":
		stat_dicts.append(e.get("stats", {}))
	elif not def.has("effect") and def.has("stats"):
		stat_dicts.append(def.get("stats", {}))
	stat_dicts.append(def.get("extra_stats", {}))
	for sd in stat_dicts:
		for k in sd:
			var v := float(sd[k])
			if v == 0.0:
				continue
			if k == "illness" or v < 0.0:
				cost.append(friendly_stat(k, v))
			else:
				eff.append(friendly_stat(k, v))
	# 2) Efectos especiales NO-stat (para pickups futuros: torreta, oro/ronda, revive...).
	match etype:
		"round_heal":
			var amt = e.get("amount", 0)
			var every := int(e.get("every", 1))
			var full: bool = typeof(amt) == TYPE_STRING and str(amt) == "full"
			eff.append("cura %s por ronda%s" % ["total" if full else str(amt) + " HP", "" if every <= 1 else " (cada %d)" % every])
		"round_gold":
			eff.append("+%d oro por ronda" % int(e.get("amount", 0)))
		"revive":
			eff.append("revivís 1 vez por run")
		"block_hit":
			eff.append("bloquea 1 golpe cada %ds" % int(e.get("cooldown", 20)))
		"structure":
			eff.append("suma una estructura [%s]" % str(e.get("kind", "")))
		"streak", "round_stack", "on_kill":
			eff.append(describe_stats(e.get("stats", {})).replace("\n", ", ") + " por ronda")
	# 3) player_flags (reliquias): el corazón de la reliquia, antes invisible.
	for f in def.get("player_flags", {}):
		if FLAG_TEXT.has(f):
			eff.append(str(FLAG_TEXT[f]))
	# 4) Estructura de regalo (Sombrero).
	if def.has("grant_structure"):
		eff.append("+1 estructura [%s]" % str(def["grant_structure"].get("kind", "")))
	var effect_line := ", ".join(eff) if not eff.is_empty() else "—"
	return { "effect": effect_line.substr(0, 1).to_upper() + effect_line.substr(1), "cost": ", ".join(cost) }

## ---------- Categorías (escalones) ----------

## Tier activo (el de mayor 'count' alcanzado) y el próximo, para una categoría.
func category_tiers(cat_id: String, count: int) -> Dictionary:
	var cat: Dictionary = categories_by_id.get(cat_id, {})
	var active = null
	var next = null
	for t in cat.get("tiers", []):
		if count >= int(t["count"]):
			active = t
		elif next == null:
			next = t
	return { "active": active, "next": next }

## Umbral del próximo escalón (0 si ya está al máximo).
func category_next_count(cat_id: String, count: int) -> int:
	var n = category_tiers(cat_id, count)["next"]
	return int(n["count"]) if n != null else 0

## True si sumar 1 item a esta categoría activaría un escalón nuevo.
func category_activates_at(cat_id: String, count: int) -> bool:
	var nc := category_next_count(cat_id, count)
	return nc > 0 and count + 1 == nc

## Tooltip completo de una categoría: qué da ahora y qué da el próximo escalón.
func category_tooltip(cat_id: String, count: int) -> String:
	var cat: Dictionary = categories_by_id.get(cat_id, {})
	var name: String = cat.get("name", cat_id)
	var t := category_tiers(cat_id, count)
	var s := "%s — %d items equipados." % [name.to_upper(), count]
	if t["active"] != null:
		s += "\nAhora: " + describe_stats(t["active"]["stats"]).replace("\n", ", ")
	else:
		s += "\nAhora: sin bonus todavía."
	if t["next"] != null:
		s += "\nCon %d activás: %s" % [int(t["next"]["count"]), describe_stats(t["next"]["stats"]).replace("\n", ", ")]
	else:
		s += "\nEscalón máximo alcanzado."
	return s

## Tipo de arma legible (Fase 10): reemplaza al "· Cobre" en la carta.
func weapon_type_text(def: Dictionary) -> String:
	var b := str(def.get("behavior", ""))
	if b.begins_with("melee_"):
		return "Melee"
	if b in ["tesla_chain", "aura", "flame_dot", "heal_orb"]:
		return "Elemental"
	if b == "none":
		return "Economía"
	return "A distancia"

# Rasgo notable de un arma -> una línea (para la carta/tooltip de tienda).
const TRAIT_TEXT := {
	"target": "Apunta al enemigo con más vida",
	"no_debuff": "Sus stats nunca bajan",
	"dmg_missing": "Más daño cuanto menos vida te queda",
	"on_crit_kill": "Explota al matar con crítico",
	"stun_chance": "Chance de aturdir al golpear",
	"crit_lifesteal": "Te curás en cada crítico",
	"dmg_vs_low_hp": "Remate: +daño a enemigos con poca vida",
	"kill_gold": "Da oro por cada enemigo que mata",
	"equip_stats": "Da stats mientras la tenés equipada",
	"per_round_stats": "Sube stats al empezar cada ronda",
	"per_rank_random_stat": "Sube una stat al azar según su rango",
	"shot_cycle": "Cada varios tiros, ráfaga extra",
	"pierce_armor": "Ignora la armadura de los blindados",
	"self_crit_bonus": "Más probabilidad de crítico propia",
	"bonus_if_category": "+Daño si tenés otra arma de su categoría",
	"damage_lifesteal": "Te curás con el daño que hacés",
	"shrink": "Encoge a los enemigos que toca",
}

const BEHAVIOR_TRAIT := {
	"flame_dot": "Prende fuego: daño en el tiempo",
	"aura": "Aura que daña todo alrededor",
	"tesla_chain": "Rayo que salta entre enemigos",
	"heal_orb": "Orbe que te va curando",
	"explosive": "Daño en área (explosión)",
	"boomerang": "Vuelve como boomerang",
	"shoot_pierce": "Atraviesa a varios enemigos",
	"shoot_cone": "Dispara en abanico (escopeta)",
}

## Descripción del rasgo del arma (rasgo especial > comportamiento > tiro simple).
func weapon_trait_text(def: Dictionary) -> String:
	if str(def.get("special", "")) == "high_crit":
		return "Crítico altísimo"
	var traits: Dictionary = def.get("traits", {})
	for k in TRAIT_TEXT:
		if traits.has(k):
			return str(TRAIT_TEXT[k])
	var b := str(def.get("behavior", ""))
	if BEHAVIOR_TRAIT.has(b):
		return str(BEHAVIOR_TRAIT[b])
	return "Ataque directo"

## Cuánta Enfermedad da un item (arma/artefacto/item de stats). 0 si ninguna.
func weapon_illness(def: Dictionary) -> float:
	var t: Dictionary = def.get("traits", {})
	var v := 0.0
	v += float((t.get("per_round_stats", {}) as Dictionary).get("illness", 0.0))
	v += float((t.get("equip_stats", {}) as Dictionary).get("illness", 0.0))
	return v

func artifact_illness(def: Dictionary) -> float:
	var v := float((def.get("effect", {}).get("stats", {}) as Dictionary).get("illness", 0.0))
	v += float((def.get("extra_stats", {}) as Dictionary).get("illness", 0.0))
	return v

## Íconos y sprites de arte (Fase 10 armas / Fase 11 artefactos y enemigos).
## Devuelven null si el item todavía no tiene arte -> quien llama pone placeholder.
## Cachea (incluso los fallos) para no golpear ResourceLoader en cada carta/frame.
var _art_cache: Dictionary = {}

func _art(path: String) -> Texture2D:
	if _art_cache.has(path):
		return _art_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_art_cache[path] = tex
	return tex

func weapon_icon(id: String) -> Texture2D:
	return _art("res://assets/iconos/arma_%s.png" % id)

func artifact_icon(id: String) -> Texture2D:
	# Las reliquias de jefe no se llaman como su arte (silbato_capataz vs
	# artefacto_silbato.png): el alias las resuelve acá, así el ícono real sale
	# en TODOS lados (tarjeta de pickup, panel Tab, colección) sin tocar llamadas.
	var file_id: String = _icon_alias.get(id, id)
	return _art("res://assets/iconos/artefacto_%s.png" % file_id)

func enemy_sprite(id: String) -> Texture2D:
	return _art("res://assets/sprites/enemigo_%s.png" % id)

## Sprite de una pose del personaje jugable (Fase 25): idle/walk_a/walk_b/hurt.
## null -> el personaje no tiene esa hoja/pose y cae a la silueta o al procedural.
func character_sprite(id: String, pose: String) -> Texture2D:
	return _art("res://assets/sprites/personaje_%s_%s.png" % [id, pose])

## Sprite del jefe (Fase 20-d). 7/7 con arte; null -> placeholder de polígono.
func boss_sprite(id: String) -> Texture2D:
	return _art("res://assets/sprites/boss_%s.png" % id)

## Ícono de vestimenta (Fase 20). 54/57 piezas con arte; las 3 genéricas sobrantes
## (gorra_vieja, campera_comun, pantalon_comun) devuelven null -> emblema tintado.
func clothing_icon(id: String) -> Texture2D:
	return _art("res://assets/iconos/vestimenta_%s.png" % id)

## Ícono de un drop del piso (Fase 20): moneda/gema/corazon/bolsita/semilla/medallon.
func drop_icon(name: String) -> Texture2D:
	return _art("res://assets/iconos/drop_%s.png" % name)

## Ícono de cualquier item del build para el panel Tab / colección.
func item_icon(id: String, kind: String) -> Texture2D:
	match kind:
		"weapon": return weapon_icon(id)
		"artifact": return artifact_icon(id)
		"clothing": return clothing_icon(id)
		_: return null

## Ícono para las fichas de la colección (las secciones de la casa).
func collection_icon(cat: String, id: String) -> Texture2D:
	match cat:
		"weapons": return weapon_icon(id)
		"artifacts": return artifact_icon(id)
		"enemies": return enemy_sprite(id)
		"clothing": return clothing_icon(id)   # Fase 20
		"bosses": return boss_sprite(id)        # Fase JEFES
		_: return null

## Lista PLANA de los 7 jefes (los datos están agrupados por ronda). Para el códice.
func bosses_list() -> Array:
	var out: Array = []
	var seen := {}
	for wv in bosses:
		if typeof(bosses[wv]) != TYPE_ARRAY:
			continue                     # saltea "_comment"
		for bd in bosses[wv]:
			var id := str(bd.get("id", ""))
			if id == "" or seen.has(id):
				continue
			seen[id] = true
			out.append(bd)
	return out

func rank_count() -> int:
	return (ranks.get("names", []) as Array).size()

func rank_mult(rank: int) -> float:
	var m: Array = ranks.get("multipliers", [])
	var i: int = clampi(rank - 1, 0, m.size() - 1)
	return float(m[i]) if not m.is_empty() else 1.0

func rank_price_mult(rank: int) -> float:
	var m: Array = ranks.get("price_mult", [])
	var i: int = clampi(rank - 1, 0, m.size() - 1)
	return float(m[i]) if not m.is_empty() else 1.0

func rank_name(rank: int) -> String:
	var n: Array = ranks.get("names", [])
	var i: int = clampi(rank - 1, 0, n.size() - 1)
	return str(n[i]) if not n.is_empty() else "?"

func rank_color(rank: int) -> Color:
	var c: Array = ranks.get("colors", [])
	var i: int = clampi(rank - 1, 0, c.size() - 1)
	return Color(c[i]) if not c.is_empty() else Color.WHITE

## Rueda de rangos: campana cuyo centro sube con nivel y suerte. Devuelve rango 1..6.
func roll_rank(level: int, luck: float) -> int:
	var wheel: Dictionary = ranks.get("wheel", {})
	var n: int = rank_count()
	if n == 0:
		return 1
	var center_per_level: float = float(wheel.get("center_per_level", 0.18))
	var luck_to_level: float = float(wheel.get("luck_to_level", 0.15))
	var sigma: float = float(wheel.get("sigma", 1.15))
	var unlock: Array = wheel.get("unlock_level", [])
	var center: float = clampf((level - 1 + luck * luck_to_level) * center_per_level, 0.0, float(n - 1))
	var weights: Array[float] = []
	var total := 0.0
	for i in n:
		var min_lvl: int = int(unlock[i]) if i < unlock.size() else 1
		if level < min_lvl:
			weights.append(0.0)
			continue
		var d := float(i) - center
		var w: float = exp(-(d * d) / (2.0 * sigma * sigma))
		weights.append(w)
		total += w
	if total <= 0.0:
		return 1
	var r := randf() * total
	for i in n:
		r -= weights[i]
		if r <= 0.0:
			return i + 1
	return 1

## ---------- Descripciones ----------

## Convierte { "max_hp": 8, "move_speed": -3 } en "+8 HP máx, -3% Velocidad".
func describe_stats(values: Dictionary) -> String:
	var parts: Array[String] = []
	for stat in values:
		var amount: float = float(values[stat])
		var info: Dictionary = STAT_INFO.get(stat, {"name": stat, "pct": false})
		var sign_str := "+" if amount >= 0.0 else ""
		var num := str(amount) if amount != roundf(amount) else str(int(amount))
		var pct := "%" if info["pct"] else ""
		parts.append("%s%s%s %s" % [sign_str, num, pct, info["name"]])
	return "\n".join(parts)
