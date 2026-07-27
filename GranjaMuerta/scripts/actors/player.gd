## Player: el granjero (o el personaje elegido). Integra armas, artefactos,
## vestimenta, sinergias, personaje (pasiva + categorías afín/enemiga) y meta.
extends CharacterBody2D

const WEAPON_SCENE := preload("res://scenes/weapons/Weapon.tscn")
const STARTING_RANK := 2   # Cobre
const MAX_WEAPONS := 6
const ARENA_HALF := Vector2(960, 540)   # Fase 10: vuelve al tamaño pre-Fase9
const SLOTS := ["head", "torso", "legs"]

@export var base_stats: StatBlock

var stats: Stats
var illness_heals: bool = false        # Vagabundo: la Enfermedad cura
var no_normal_heal: bool = false       # Vagabundo: curación normal anulada
var illness_harmless: bool = false     # Hippie: la Enfermedad no daña
var no_weapons: bool = false           # Vaca
var ranged_only: bool = false          # Militar
var no_firearms: bool = false          # Hippie
var melee_only: bool = false           # Carnicero
var elite_hp_mult: float = 1.0         # Bruja
var fortuna_double: bool = false       # Bruja
var crit_stun: bool = false            # set Policía
var charge_pierce: bool = false        # set Vaca (embestida atraviesa)
var affine_categories: Array = []      # bonus de categoría x1.25
var enemy_category: String = ""        # bonus de categoría x0.5

# Reliquias de jefe (Fase 8)
var elite_loot_bonus: float = 0.0      # Silbato: +recursos de élites
var mark_elites: bool = false          # Silbato: élites marcados en pantalla
var crows_dont_steal: bool = false     # Sombrero: los cuervos no te roban
var has_veil: bool = false             # Velo: sobrevivís en 1 HP la 1ra muerte por ronda
var _veil_ready: bool = false
var shop_extra_slots: int = 0          # Reloj: +1 slot en la tienda
var shop_free_reroll: bool = false     # Reloj: primer reroll gratis por ronda
var always_magnet: bool = false        # Bujía: imán permanente, todos los drops vuelan hacia vos
var _weapon_rank_bonus: Dictionary = {}  # Abuelo: +rango a una clase
var _tier_seen: Dictionary = {}          # escalones de categoría ya activados esta run (para el popup)

var max_hp: float = 100.0
var current_hp: float = 100.0
var weapons: Array = []
var cencerros: Array = []              # Vaca: armas convertidas en stats pasivas
var owned_item_categories: Array[String] = []
var clothing_slots: Dictionary = { "head": null, "torso": null, "legs": null }

var _regen_accum: float = 0.0
var _illness_accum: float = 0.0        # acumula el drenaje de Enfermedad para mostrar números enteros
var _heal_accum: float = 0.0           # acumula la curación para mostrar números verdes enteros
var _base_color := Color(0.25, 0.55, 0.95)
var _flash_time: float = 0.0
var _free_hit_ready: bool = false
var _embestida_cd: float = 0.0

# GM_ARCHTEST=<weapon_id> (Fase 21.B): build FORZADA de un solo arquetipo con stats
# DECENTES (no god-mode) para medir hasta qué ronda aguanta cada arquetipo contra la
# horda real. Corre por el flujo del autotest (auto tienda/level-up, auto-quit).
var _archtest: String = OS.get_environment("GM_ARCHTEST") if OS.has_environment("GM_ARCHTEST") else ""
var _autotest: bool = OS.has_environment("GM_AUTOTEST") or OS.has_environment("GM_ARCHTEST")
var _enemytest: bool = OS.has_environment("GM_ENEMYTEST") or OS.has_environment("GM_BOSSTEST") or OS.has_environment("GM_WEAPONTEST") or OS.has_environment("GM_DMGTEST") or OS.has_environment("GM_FPSTEST")
var _wander_t: float = 0.0

@onready var _gfx: Node2D = $Gfx        # silueta dibujada en código (Fase 13)
@onready var weapon_holder: Node2D = $WeaponHolder
@onready var _cam: Camera2D = $Camera2D

# Cámara con SNAP a texel (Fase 15-A2 punto 3): calcula el seguimiento suave en
# FLOAT, pero la posición que RENDERIZA se redondea al texel de la resolución
# interna (1/zoom en unidades de mundo) cada frame. Así la cerca y la decoración
# no vibran/borronean al moverse. La cámara es top_level (la manejamos a mano).
const CAM_SMOOTH := 8.0
var _cam_pos: Vector2 = Vector2.ZERO

# Bamboleo procedural del jugador (no existía; el cuadrado no se animaba).
const P_BOB_SPEED := 10.0
const P_BOB_ANGLE := 0.10
const P_BOB_SQUASH := 0.06
const P_LEAN := 0.14
var _bob_t := 0.0
var _face := 1.0
# Máquina de estados de pose (Fase 25): idle <-> move según velocidad; hurt como
# interrupción breve que vuelve sola al estado anterior.
const HURT_TIME := 0.2
var _hurt_time := 0.0
var _is_cow := false            # la Vaca es de perfil y su walk_b es la EMBESTIDA, no un paso

func _ready() -> void:
	GameState.player = self
	stats = Stats.new()
	if base_stats == null:
		base_stats = StatBlock.new()
	stats.set_base(base_stats.to_dict())
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.wave_started.connect(_on_wave_started)
	_apply_character()
	_apply_meta()
	if _archtest != "":
		_force_archetype_build()
	elif _autotest:   # sobrevive para probar contenido tardío (élites/artefactos/drops)
		grant_stats({ "max_hp": 400, "damage_percent": 200, "armor": 25,
			"attack_speed": 50, "move_speed": 25, "luck": 100, "crit_chance": 30 })
	max_hp = _max_hp_from_stats()
	current_hp = max_hp
	_cam_pos = global_position
	_cam.global_position = global_position    # arranca centrada (sin lag inicial)
	# Sprite del personaje (Fase 25) o silueta dibujada (fallback). El color se usa
	# para la silueta; el sprite lo ignora. La sombra se dimensiona al ancho real.
	var cdef := GameData.character_def(GameState.character_id)
	_base_color = Color(cdef.get("color", "#c88a3e")) if not cdef.is_empty() else _base_color
	_is_cow = GameState.character_id == "vaca"
	var gfx_w: float = _gfx.setup(GameState.character_id, _base_color)
	Fx.add_shadow(self, maxf(gfx_w * 0.62, 24.0), 14.0)
	EventBus.player_health_changed.emit(current_hp, max_hp)

# ---------- Personaje ----------

func _apply_character() -> void:
	var cdef := GameData.character_def(GameState.character_id)
	if cdef.is_empty():
		return
	var base := base_stats.to_dict()
	for k in cdef.get("base_stats", {}):
		base[k] = float(cdef["base_stats"][k])
	stats.set_base(base)

	no_weapons = bool(cdef.get("no_weapons", false))
	var flags: Dictionary = cdef.get("flags", {})
	illness_heals = bool(flags.get("illness_heals", false))
	no_normal_heal = bool(flags.get("no_normal_heal", false))
	illness_harmless = bool(flags.get("illness_harmless", false))
	ranged_only = bool(flags.get("ranged_only", false))
	no_firearms = bool(flags.get("no_firearms", false))
	melee_only = bool(flags.get("melee_only", false))
	elite_hp_mult = float(cdef.get("elite_hp_mult", 1.0))
	fortuna_double = bool(cdef.get("fortuna_double", false))
	_weapon_rank_bonus = cdef.get("weapon_rank_bonus", {})
	affine_categories = cdef.get("affine", [])
	enemy_category = str(cdef.get("enemy", ""))

	var passive: Dictionary = cdef.get("passive", {})
	if str(passive.get("type", "")) == "learn":
		var count: int = SaveManager.data["unlocked_characters"].size()
		stats.add_modifier("passive_learn", { "damage_percent": float(passive.get("per", 2)) * count })
	Passives.setup(cdef)

	_equip_character_set(str(cdef.get("set", "")))
	if not no_weapons and str(cdef.get("weapon", "")) != "":
		add_weapon(str(cdef["weapon"]), STARTING_RANK)
	else:
		refresh_synergies()

func _equip_character_set(set_id: String) -> void:
	if set_id == "":
		return
	for piece in GameData.clothing:
		if str(piece.get("set", "")) == set_id:
			equip_clothing(str(piece["id"]), STARTING_RANK)

## GM_ARCHTEST (Fase 21.B): descarta las armas del personaje, equipa SOLO el arma
## forzada y da stats DECENTES (no god-mode). Survivability moderada (para no morir por
## el kiting tonto del bot) pero daño NORMAL, así "hasta qué ronda llega" refleja si el
## arquetipo puede contener la horda con su DPS-vs-densidad real (no el god-mode).
func _force_archetype_build() -> void:
	for w in weapons:
		w.queue_free()
	weapons.clear()
	cencerros.clear()
	no_weapons = false
	melee_only = false
	ranged_only = false
	no_firearms = false
	var def := GameData.weapon_def(_archtest)
	if not def.is_empty():
		_make_weapon(def, STARTING_RANK)
	grant_stats({ "max_hp": 120, "armor": 8, "health_regen": 2.0, "move_speed": 12 })
	refresh_synergies()

## Aplica las mejoras de meta-progresión (sectores reconstruidos) como modificador.
func _apply_meta() -> void:
	var bonus: Dictionary = {}
	for sector in GameData.sectors:
		if not SaveManager.is_sector_built(sector["id"]):
			continue
		for upg in sector.get("upgrades", []):
			var lvl: int = SaveManager.sector_level(sector["id"], upg["id"])
			if lvl <= 0:
				continue
			if str(upg.get("target", "stat")) == "stat":
				var stat: String = upg["stat"]
				bonus[stat] = float(bonus.get(stat, 0.0)) + float(upg["per"]) * lvl
	var start_luck := GameState.apuesta_value("start_luck")   # Apuesta "La yeta"
	if start_luck != 0.0:
		bonus["luck"] = float(bonus.get("luck", 0.0)) + start_luck
	if not bonus.is_empty():
		stats.add_modifier("meta", bonus)

# ---------- Armas ----------

func can_accept_weapon(_id: String, _rank: int) -> bool:
	if no_weapons:
		return true   # se convierte en cencerro
	# Fase 8: la fusión es MANUAL. Comprar un arma siempre ocupa un slot; si no hay
	# lugar, el jugador vende o combina en el panel de la tienda.
	return weapons.size() < MAX_WEAPONS

## True si el personaje puede usar esta arma (restricciones Militar/Hippie/Carnicero).
func can_use_weapon(def: Dictionary) -> bool:
	var behavior := str(def.get("behavior", ""))
	var is_melee := behavior.begins_with("melee_")
	var is_firearm := str(def.get("class", "")) in ["antigua", "moderna", "explosivo"]
	if ranged_only and is_melee:
		return false
	if melee_only and not is_melee:
		return false
	if no_firearms and is_firearm:
		return false
	return true

func has_melee_weapon() -> bool:
	for w in weapons:
		if str(w.def.get("behavior", "")).begins_with("melee_"):
			return true
	return no_weapons   # la Vaca cuenta como melee

func add_weapon(id: String, rank: int) -> String:
	if _archtest != "" and id != _archtest:
		return "blocked"   # GM_ARCHTEST: build de UN solo arquetipo (no mezclar armas)
	var def := GameData.weapon_def(id)
	if def.is_empty():
		return "full"
	if not can_use_weapon(def):
		return "blocked"
	# Abuelo: +rango a las armas de su clase.
	if not _weapon_rank_bonus.is_empty() and str(def.get("class", "")) == str(_weapon_rank_bonus.get("class", "")):
		rank += int(_weapon_rank_bonus.get("bonus", 0))
	# Tracking para desafíos (Militar / Hippie).
	if str(def.get("behavior", "")).begins_with("melee_"):
		GameState.used_melee = true
	if str(def.get("class", "")) in ["antigua", "moderna", "explosivo"]:
		GameState.used_firearm = true
	SaveManager.discover("weapons", id)
	if no_weapons:
		_add_cencerro(def, rank)
		return "cencerro"
	# Fase 8: sin auto-fusión. Comprar agrega una copia; se fusiona a mano.
	if weapons.size() >= MAX_WEAPONS:
		return "full"
	_make_weapon(def, rank)
	refresh_synergies()
	return "added"

## Combina manualmente 2 armas iguales del mismo rango en 1 del rango siguiente.
## Devuelve true si combinó. (Fase 8: el jugador elige cuándo.)
func combine_weapon(id: String, rank: int) -> bool:
	if rank >= GameData.rank_count():
		return false   # ya es el rango máximo (Rubí)
	var found: Array = []
	for i in range(weapons.size()):
		if weapons[i].id() == id and weapons[i].rank == rank:
			found.append(i)
		if found.size() == 2:
			break
	if found.size() < 2:
		return false
	# Quita las dos copias (de mayor índice a menor) y crea una del rango siguiente.
	var w2 = weapons[found[1]]
	var w1 = weapons[found[0]]
	weapons.remove_at(found[1])
	weapons.remove_at(found[0])
	w2.queue_free()
	w1.queue_free()
	_make_weapon(GameData.weapon_def(id), rank + 1)
	refresh_synergies()
	return true

## Vende un arma (por índice). Devuelve el oro recuperado (según rango).
func sell_weapon_at(index: int) -> int:
	if index < 0 or index >= weapons.size():
		return 0
	var w = weapons[index]
	var base_price: float = float(w.def.get("price", 20)) * GameData.rank_price_mult(w.rank)
	var frac: float = float(GameData.run_config.get("weapon_sell_frac", 0.5))
	var refund: int = maxi(1, int(round(base_price * frac)))
	weapons.remove_at(index)
	w.queue_free()
	GameState.add_gold(refund)
	refresh_synergies()
	return refund

## True si hay al menos 2 armas iguales del mismo rango (combinable).
func can_combine(id: String, rank: int) -> bool:
	if rank >= GameData.rank_count():
		return false
	var c := 0
	for w in weapons:
		if w.id() == id and w.rank == rank:
			c += 1
	return c >= 2

## Vaca: el arma comprada da stats pasivas (escala con rango) y cuenta categorías.
func _add_cencerro(def: Dictionary, rank: int) -> void:
	var mult := GameData.rank_mult(rank)
	grant_stats({ "max_hp": 6.0 * mult, "damage_percent": 3.0 * mult, "armor": 1.0 * mult })
	add_item_categories(def.get("categories", []))
	cencerros.append({ "id": def["id"], "rank": rank, "name": def.get("name", "?") })

func _make_weapon(def: Dictionary, rank: int) -> void:
	var w := WEAPON_SCENE.instantiate()
	w.setup(def, rank)
	weapon_holder.add_child(w)
	weapons.append(w)

func _merge_duplicates() -> void:
	var changed := true
	while changed:
		changed = false
		for i in range(weapons.size()):
			for j in range(i + 1, weapons.size()):
				if weapons[i].id() == weapons[j].id() and weapons[i].rank == weapons[j].rank:
					weapons[i].set_rank(weapons[i].rank + 1)
					var dup = weapons[j]
					weapons.remove_at(j)
					dup.queue_free()
					changed = true
					break
			if changed:
				break

# ---------- Vestimenta ----------

func equip_clothing(id: String, rank: int) -> String:
	var def := GameData.clothing_def(id)
	if def.is_empty():
		return "none"
	SaveManager.discover("clothing", id)
	var slot: String = def.get("slot", "head")
	var current = clothing_slots.get(slot, null)
	var result := "equipped"
	if current != null and current["id"] == id and current["rank"] == rank:
		clothing_slots[slot] = { "id": id, "rank": rank + 1 }
		result = "fused"
	elif current != null and current["id"] == id and current["rank"] > rank:
		result = "kept"
	else:
		clothing_slots[slot] = { "id": id, "rank": rank }
	_refresh_clothing()
	refresh_synergies()
	EventBus.clothing_changed.emit()
	return result

func _refresh_clothing() -> void:
	for slot in SLOTS:
		var mod_id: String = "cloth_" + slot
		stats.remove_modifier(mod_id)
		var piece = clothing_slots.get(slot, null)
		if piece != null:
			var def := GameData.clothing_def(piece["id"])
			var mult := GameData.rank_mult(piece["rank"])
			var scaled: Dictionary = {}
			for k in def.get("stats", {}):
				scaled[k] = float(def["stats"][k]) * mult
			stats.add_modifier(mod_id, scaled)

	stats.remove_modifier("cloth_set")
	crit_stun = false
	charge_pierce = false
	var set_id := _equipped_set()
	var set_stats: Dictionary = {}
	if set_id != "":
		var sdef: Dictionary = GameData.clothing_sets.get(set_id, {})
		if sdef.has("stats"):
			set_stats = sdef["stats"]
		match str(sdef.get("special", "")):
			"crit_stun": crit_stun = true
			"charge_pierce": charge_pierce = true
	stats.add_modifier("cloth_set", set_stats)

func _equipped_set() -> String:
	var s := ""
	for slot in SLOTS:
		var piece = clothing_slots.get(slot, null)
		if piece == null:
			return ""
		var piece_set: String = GameData.clothing_def(piece["id"]).get("set", "")
		if s == "":
			s = piece_set
		elif s != piece_set:
			return ""
	return s

func equipped_set() -> String:
	return _equipped_set()

func has_clothing_at(slot: String, id: String, rank: int) -> bool:
	var p = clothing_slots.get(slot, null)
	return p != null and p["id"] == id and p["rank"] == rank

# ---------- Categorías / sinergias ----------

func _count_categories() -> Dictionary:
	var counts: Dictionary = {}
	for w in weapons:
		for c in w.categories():
			counts[c] = int(counts.get(c, 0)) + 1
	for c in owned_item_categories:
		counts[c] = int(counts.get(c, 0)) + 1
	for slot in SLOTS:
		var piece = clothing_slots.get(slot, null)
		if piece != null:
			for c in GameData.clothing_def(piece["id"]).get("categories", []):
				counts[c] = int(counts.get(c, 0)) + 1
	if fortuna_double and counts.has("FORTUNA"):
		counts["FORTUNA"] = int(counts["FORTUNA"]) * 2   # Bruja: FORTUNA vale doble
	return counts

func get_category_counts() -> Dictionary:
	return _count_categories()

func has_weapon_at(id: String, rank: int) -> bool:
	for w in weapons:
		if w.id() == id and w.rank == rank:
			return true
	return false

func add_item_categories(cats: Array) -> void:
	for c in cats:
		owned_item_categories.append(str(c))
	refresh_synergies()

func refresh_synergies() -> void:
	var counts := _count_categories()
	var bonus: Dictionary = {}
	var active: Array = []
	for cat in GameData.categories:
		var cid: String = cat["id"]
		var n: int = int(counts.get(cid, 0))
		var applied = null
		for tier in cat["tiers"]:
			if n >= int(tier["count"]):
				applied = tier
		if applied != null:
			var mult := 1.0
			if cid in affine_categories:
				mult = 1.25
			elif cid == enemy_category:
				mult = 0.5
			for k in applied["stats"]:
				bonus[k] = float(bonus.get(k, 0.0)) + float(applied["stats"][k]) * mult
			# Popup didáctico: 1ra vez que se activa este escalón en la run.
			var seen_key: String = "%s:%d" % [cid, int(applied["count"])]
			if not _tier_seen.has(seen_key):
				_tier_seen[seen_key] = true
				var bonus_txt := GameData.describe_stats(applied["stats"]).replace("\n", ", ")
				EventBus.tier_activated.emit("¡%s nivel %d!  %s" % [str(cat["name"]).to_upper(), int(applied["count"]), bonus_txt])
		if n > 0:
			active.append({ "id": cid, "name": cat["name"], "color": cat["color"], "count": n })
	stats.remove_modifier("synergy")
	stats.add_modifier("synergy", bonus)
	_sync_max_hp()
	EventBus.synergies_changed.emit(active)

# ---------- Stats ----------

func grant_stats(values: Dictionary) -> void:
	stats.grant(values)
	_sync_max_hp()

func on_stats_changed() -> void:
	_sync_max_hp()

## HP maximo = stat max_hp * player_hp_mult (knob global del panel de ajuste 22.A).
func _max_hp_from_stats() -> float:
	return maxf(1.0, stats.get_stat("max_hp") * float(GameData.run_config.get("player_hp_mult", 1.0)))

func _sync_max_hp() -> void:
	var prev := max_hp
	max_hp = _max_hp_from_stats()
	var delta := max_hp - prev
	if delta > 0.0:
		current_hp += delta
	current_hp = clampf(current_hp, 1.0, max_hp)
	EventBus.player_health_changed.emit(current_hp, max_hp)

# ---------- Movimiento / vida ----------

## Aplica las banderas de una Reliquia de jefe.
func apply_relic_flags(flags: Dictionary) -> void:
	elite_loot_bonus += float(flags.get("elite_loot_bonus", 0.0))
	mark_elites = mark_elites or bool(flags.get("mark_elites", false))
	crows_dont_steal = crows_dont_steal or bool(flags.get("crows_dont_steal", false))
	has_veil = has_veil or bool(flags.get("has_veil", false))
	shop_extra_slots += int(flags.get("shop_extra_slots", 0))
	shop_free_reroll = shop_free_reroll or bool(flags.get("shop_free_reroll", false))
	always_magnet = always_magnet or bool(flags.get("always_magnet", false))

func _on_wave_started(_n: int, _t: int) -> void:
	# GM_ARCHTEST: la build forzada crece como una "build decente" (rango del arma hacia
	# Rubí + un poco de daño/HP/vel por ronda), igual para todos los arquetipos.
	if _archtest != "":
		var target_rank: int = clampi(2 + int((_n - 1) / 3), 2, GameData.rank_count())
		for w in weapons:
			if w.rank < target_rank:
				w.set_rank(target_rank)
		grant_stats({ "damage_percent": 7, "max_hp": 6, "attack_speed": 3 })
	_free_hit_ready = _equipped_set() == "turro"
	if has_veil:
		_veil_ready = true   # Velo: se rearma cada ronda

## Cámara: seguimiento suave en FLOAT + SNAP a texel de la resolución interna.
func _process(delta: float) -> void:
	# Suavizado frame-rate independiente (calcula en float, sin redondear).
	_cam_pos = _cam_pos.lerp(global_position, clampf(CAM_SMOOTH * delta, 0.0, 1.0))
	# La posición RENDERIZADA se redondea al texel interno: 1 texel = 1/zoom mundo.
	# Con la cámara alineada a la grilla de texels, la cerca (en posición entera) cae
	# siempre en los mismos píxeles -> nítida en movimiento, sin shimmer.
	var z: float = _cam.zoom.x
	if z > 0.0:
		_cam.global_position = Vector2(roundf(_cam_pos.x * z) / z, roundf(_cam_pos.y * z) / z)
	else:
		_cam.global_position = _cam_pos

func _physics_process(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	if _autotest:
		if no_weapons:
			# Vaca: persigue al enemigo más cercano para que la embestida conecte.
			var t := _nearest_enemy_for_test()
			dir = (t.global_position - global_position).normalized() if t != null else Vector2(cos(_wander_t), sin(_wander_t))
		elif _archtest != "":
			# GM_ARCHTEST: el bot KITEA (huye de la horda) en vez de deambular al azar,
			# así la supervivencia depende del DPS-vs-horda del arma: un arma que adelgaza
			# la horda mantiene despejado; una débil deja que lo rodeen y lo acorralen.
			dir = _kite_dir()
		else:
			_wander_t += delta
			dir = Vector2(cos(_wander_t * 1.3), sin(_wander_t * 0.9))
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity = dir * stats.move_speed_px() * Events.player_speed_mult()
	move_and_slide()
	global_position.x = clampf(global_position.x, -ARENA_HALF.x, ARENA_HALF.x)
	global_position.y = clampf(global_position.y, -ARENA_HALF.y, ARENA_HALF.y)

	if no_weapons:
		_embestida(delta)

	var regen := stats.get_stat("health_regen")
	if regen > 0.0 and current_hp < max_hp:
		_regen_accum += regen * delta
		if _regen_accum >= 1.0:
			var whole := floorf(_regen_accum)
			_regen_accum -= whole
			heal(whole)

	var illness := stats.get_stat("illness")
	if illness > 0.0:
		# Escala nueva (Fase 8): cada punto drena poco, con tope global.
		var per_point: float = float(GameData.run_config.get("illness_drain_per_point", 0.25))
		var cap: float = float(GameData.run_config.get("illness_drain_cap", 4.0))
		var rate: float = minf(illness * per_point, cap)   # HP/seg
		if illness_heals:
			_heal_direct(rate * delta)        # Vagabundo: la Enfermedad cura con la misma escala
		elif not illness_harmless:            # Hippie: la Enfermedad no daña
			_illness_tick(illness, rate * delta)

	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0:
			_gfx.set_flash(false)

	_animate(delta)

## Animación del personaje: elige la POSE (máquina de estados idle/move/hurt) y
## APILA encima el movimiento procedural (bamboleo, inclinación, squash, flash).
## El sprite/silueta viven dentro de $Gfx; acá solo se transforma el nodo.
func _animate(delta: float) -> void:
	if _hurt_time > 0.0:
		_hurt_time -= delta
	var moving := velocity.length() > 6.0
	if moving:
		_bob_t += delta * P_BOB_SPEED
		if absf(velocity.x) > 1.0:
			_face = signf(velocity.x)

	# --- Pose (solo si el personaje tiene sprite; la silueta ignora esto) ---
	if _gfx.has_art():
		var step_b := sin(_bob_t) < 0.0        # segundo paso del ciclo (medio bamboleo)
		if _hurt_time > 0.0:
			_gfx.set_pose("hurt")
		elif _is_cow and _embestida_cd > 0.0:
			_gfx.set_pose("walk_b")            # Vaca: la pose de embestida al cargar/rematar
		elif moving:
			if _is_cow:
				_gfx.set_pose("walk_a")        # Vaca: trote de un solo paso (walk_b es la embestida)
			elif _gfx.has_walk_b():
				_gfx.set_pose("walk_b" if step_b else "walk_a")   # dos pasos reales
			else:
				_gfx.set_pose("walk_a", step_b)  # paso espejado (fallback sin walk_b)
		else:
			_gfx.set_pose("idle")

	# --- Procedural encima del frame ---
	var bob := sin(_bob_t) if moving else 0.0
	var squash := cos(_bob_t * 2.0) * P_BOB_SQUASH if moving else 0.0
	var lean := clampf(velocity.x / 160.0, -1.0, 1.0) * P_LEAN
	_gfx.rotation = bob * P_BOB_ANGLE + lean * _face
	_gfx.scale = Vector2(_face * (1.0 - squash * 0.5), 1.0 + squash)

## GM_CHARSHOT (Fase 25): congela al jugador en una pose concreta para capturarla
## in-game (quieto / caminando / recibiendo daño). Apila el procedural representativo.
func debug_show_pose(kind: String) -> void:
	set_physics_process(false)
	velocity = Vector2.ZERO
	_face = 1.0
	match kind:
		"walk":
			_bob_t = PI * 0.5                     # medio ciclo -> paso A, con bamboleo marcado
			if _gfx.has_art():
				_gfx.set_pose("walk_a")
			var squash := cos(_bob_t * 2.0) * P_BOB_SQUASH
			_gfx.rotation = sin(_bob_t) * P_BOB_ANGLE + 0.6 * P_LEAN
			_gfx.scale = Vector2(1.0 - squash * 0.5, 1.0 + squash)
		"hurt":
			_hurt_time = HURT_TIME
			if _gfx.has_art():
				_gfx.set_pose("hurt")             # la pose de daño (el flash de 0.07s taparía el arte en la foto)
			_gfx.rotation = -0.12                 # retroceso
			_gfx.scale = Vector2.ONE
		_:
			if _gfx.has_art():
				_gfx.set_pose("idle")
			_gfx.rotation = 0.0
			_gfx.scale = Vector2.ONE

## Movimiento de KITEO para GM_ARCHTEST: huye de la horda cercana (peso por 1/dist²)
## y, si está despejado, deriva al centro para no acorralarse. Bias suave hacia el
## centro para evitar las esquinas. Hace que la supervivencia dependa del DPS del arma.
func _kite_dir() -> Vector2:
	var threat := Vector2.ZERO
	var n := 0
	for e in EnemyPool.active_enemies():
		if not (is_instance_valid(e) and e.visible):
			continue
		var to: Vector2 = global_position - e.global_position
		var d := to.length()
		if d < 300.0 and d > 1.0:
			threat += (to / d) / d      # dirección de huida, peso por cercanía
			n += 1
	var dir: Vector2
	if n > 0:
		dir = threat.normalized()
	else:
		dir = (-global_position).normalized() if global_position.length() > 40.0 else Vector2.ZERO
	dir += (-global_position) * 0.0009      # sesgo suave al centro (evita esquinas)
	return dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT

func _nearest_enemy_for_test() -> Node:
	var best := 1.0e20
	var nearest: Node = null
	for e in EnemyPool.active_enemies():
		if is_instance_valid(e) and e.visible:
			var d: float = global_position.distance_squared_to(e.global_position)
			if d < best:
				best = d
				nearest = e
	return nearest

## Vaca: daña a los enemigos que toca; escala con HP máx y velocidad.
func _embestida(delta: float) -> void:
	_embestida_cd -= delta
	if _embestida_cd > 0.0:
		return
	var dmg := max_hp * 0.14 + stats.move_speed_px() * 0.06
	var kb := 120.0
	var hit := false
	for e in EnemyPool.active_enemies():
		if not (is_instance_valid(e) and e.visible):
			continue
		if global_position.distance_to(e.global_position) < 40.0:
			var d: Vector2 = (e.global_position - global_position).normalized()
			e.take_damage(dmg, d, kb, false)
			hit = true
			if not charge_pierce:
				break
	if hit:
		_embestida_cd = 0.25

func take_damage(amount: float) -> void:
	if GameState.run_over:
		return
	if _enemytest:
		return   # jugador invulnerable durante el arné de test de enemigos
	if _free_hit_ready:
		_free_hit_ready = false
		return
	if Artifacts.try_block():
		return
	if randf() < stats.dodge_chance():
		return
	var dmg := amount * (1.0 - stats.armor_reduction())
	dmg = maxf(dmg, amount * 0.1)
	current_hp -= dmg
	_gfx.set_flash(true)
	_flash_time = 0.07
	_hurt_time = HURT_TIME        # Fase 25: pose de daño (interrupción breve)
	EventBus.player_health_changed.emit(current_hp, max_hp)
	EventBus.player_hit.emit(dmg)
	EventBus.player_damaged.emit(dmg, false)   # número rojo flotante sobre el jugador
	if current_hp <= 0.0:
		die()

func heal(amount: float) -> void:
	if no_normal_heal:
		return   # Vagabundo: la curación normal (regen/robo/orbe) no le hace efecto
	_heal_direct(amount)

## Curación que ignora la anulación (usada por la Enfermedad-cura del Vagabundo).
func _heal_direct(amount: float) -> void:
	if amount <= 0.0:
		return
	var before := current_hp
	current_hp = minf(current_hp + amount, max_hp)
	EventBus.player_health_changed.emit(current_hp, max_hp)
	# Número verde: acumula y emite de a enteros (regen es de a poco).
	_heal_accum += current_hp - before
	if _heal_accum >= 1.0:
		var whole := floorf(_heal_accum)
		_heal_accum -= whole
		EventBus.player_healed.emit(whole)

func _drain(amount: float) -> void:
	if GameState.run_over:
		return
	current_hp -= amount
	EventBus.player_health_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		die()

## Drenaje por Enfermedad (Fase 8): con pocos puntos no puede bajar del piso de
## HP; acumula el daño para emitir números rojos enteros por tick.
func _illness_tick(points: float, amount: float) -> void:
	if GameState.run_over or amount <= 0.0:
		return
	var floor_hp := 0.0
	if points <= float(GameData.run_config.get("illness_soft_points", 3)):
		floor_hp = max_hp * float(GameData.run_config.get("illness_floor_frac", 0.10))
	var applied: float = maxf(0.0, minf(amount, current_hp - floor_hp))
	if applied <= 0.0:
		return
	current_hp -= applied
	EventBus.player_health_changed.emit(current_hp, max_hp)
	_illness_accum += applied
	if _illness_accum >= 1.0:
		var whole := floorf(_illness_accum)
		_illness_accum -= whole
		EventBus.player_damaged.emit(whole, true)   # número rojo (DoT)
	if current_hp <= 0.0:
		die()

func _on_damage_dealt(_pos: Vector2, _amount: float, _is_crit: bool) -> void:
	var ls := stats.get_stat("life_steal")
	if ls > 0.0 and current_hp < max_hp and randf() < ls / 100.0:
		heal(1.0)

func die() -> void:
	if GameState.run_over:
		return
	# Velo de la Novia: la primera muerte de la ronda te deja en 1 HP.
	if _veil_ready:
		_veil_ready = false
		current_hp = 1.0
		EventBus.player_health_changed.emit(current_hp, max_hp)
		return
	var pct := Artifacts.try_revive()
	if pct > 0.0:
		current_hp = max_hp * pct
		EventBus.player_health_changed.emit(current_hp, max_hp)
		return
	GameState.run_over = true
	set_physics_process(false)
	EventBus.player_died.emit()
