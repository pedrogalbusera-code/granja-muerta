## Weapon: arma de auto-ataque data-driven. Un mismo script ejecuta cualquiera
## de los 13 comportamientos según def["behavior"]. Combina def (arma) + rank
## (potencia) + stats del jugador + categorías.
extends Node2D

const PROJECTILE_SCENE := preload("res://scenes/weapons/Projectile.tscn")
const ORBIT_TURN_SPEED := 3.2
const HEAL_ORBIT_SPEED := 1.6
const ORBIT_HIT_RADIUS := 34.0   # radio de golpe de la maza/escoba (barre en continuo, Fase 24.A)

var def: Dictionary = {}
var rank: int = 2

var _cooldown: float = 0.0
var _orbit_angle: float = 0.0
var _orbit_hit_cd: Dictionary = {}   # id_enemigo -> cooldown de re-golpe (Fase 24.A)
var _orbit_sfx_cd: float = 0.0        # throttle del SFX del orbital

# Estado de ráfaga (shoot_burst)
var _burst_left: int = 0
var _burst_timer: float = 0.0
var _burst_dir: Vector2 = Vector2.RIGHT

# Visuales persistentes (aura / orbital / orbe de cura)
var _persistent_vfx: Node2D = null
var _shot_count: int = 0
var _rank_stat: String = ""

func setup(weapon_def: Dictionary, weapon_rank: int) -> void:
	def = weapon_def
	rank = weapon_rank

func _ready() -> void:
	if def.is_empty():
		return
	EventBus.wave_started.connect(_on_wave_started)
	_apply_equip_traits()

func id() -> String:
	return str(def.get("id", ""))

func categories() -> Array:
	return def.get("categories", [])

## Tope de enemigos golpeados por activación según arquetipo (Fase 21.B). Las armas
## de ÁREA (arco/aura/explosivo/orbital/flame/perforante) tenían tope INFINITO: con
## el spawn 2.8× escalaban con la densidad de la horda y se volvían dioses (arco 19×
## el DPS de una pistola). El tope acota ese escalado SIN aplanar la identidad (siguen
## pegando a varios, pero con techo). Data-driven: archetype_max_targets en run_config.
func _max_targets(behavior: String) -> int:
	var caps: Dictionary = GameData.run_config.get("archetype_max_targets", {})
	return int(caps.get(behavior, 9999))

func set_rank(r: int) -> void:
	rank = r
	if is_inside_tree():
		_apply_per_rank()

# ---------- Rasgos de equipamiento / por ronda ----------

func _on_wave_started(_n: int, _t: int) -> void:
	var t := _traits()
	if t.has("per_round_stats"):
		GameState.player.grant_stats(t["per_round_stats"])   # p.ej. Petaca: +daño y +Enfermedad por ronda

func _apply_equip_traits() -> void:
	var t := _traits()
	if t.has("equip_stats"):                                 # Daga dorada: +Cosecha mientras equipada
		GameState.player.stats.add_modifier("wpn_%d" % get_instance_id(), t["equip_stats"])
		GameState.player.on_stats_changed()
	_apply_per_rank()

func _apply_per_rank() -> void:
	var per: float = float(_traits().get("per_rank_random_stat", 0.0))
	if per <= 0.0 or GameState.player == null:
		return
	if _rank_stat == "":                                     # M4A1: una stat aleatoria fija, escala con rango
		var opts := ["damage_percent", "attack_speed", "crit_chance", "ranged_damage", "move_speed"]
		_rank_stat = opts[randi() % opts.size()]
	GameState.player.stats.add_modifier("wpnrank_%d" % get_instance_id(), { _rank_stat: per * rank })
	GameState.player.on_stats_changed()

# ---------- Loop ----------

func _process(delta: float) -> void:
	if GameState.run_over or def.is_empty() or GameState.player == null:
		return
	var behavior := str(def.get("behavior", "shoot_single"))

	if behavior == "none":
		return   # armas de pura economía (Petaca): no atacan
	if behavior == "melee_orbital":
		_process_orbital(delta)
		return
	if behavior == "aura" or behavior == "heal_orb":
		_ensure_persistent_vfx(behavior)
		if behavior == "heal_orb" and _persistent_vfx:
			_orbit_angle += delta * HEAL_ORBIT_SPEED
			_persistent_vfx.global_position = GameState.player.global_position + Vector2(cos(_orbit_angle), sin(_orbit_angle)) * _num("orbit_radius", 72.0)

	# Ráfaga en progreso
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_fire_projectile(_spread(_burst_dir, 4.0), _num("projectile_speed", 600.0), _num("pierce", 0.0), false, _num("range", 500.0))
			_burst_left -= 1
			_burst_timer = _num("burst_delay", 0.07)

	_cooldown -= delta
	if _cooldown > 0.0:
		return
	if _perform(behavior):
		_cooldown = _effective_cooldown()
		Audio.play_weapon(def, global_position)   # SFX por familia (cooldown/lider/ducking en Audio)

func _effective_cooldown() -> float:
	var atk_stat := _stats().get_stat("attack_speed")
	if bool(_traits().get("no_debuff", false)):
		atk_stat = maxf(atk_stat, 0.0)
	return _num("cooldown", 0.8) / maxf(1.0 + atk_stat / 100.0, 0.15)

func _perform(behavior: String) -> bool:
	match behavior:
		"shoot_single": return _do_shoot_single()
		"shoot_burst": return _do_shoot_burst()
		"shoot_cone": return _do_shoot_cone()
		"shoot_pierce": return _do_shoot_pierce()
		"melee_arc": return _do_melee_arc()
		"melee_thrust": return _do_melee_thrust()
		"explosive": return _do_explosive()
		"flame_dot": return _do_flame()
		"aura": return _do_aura()
		"heal_orb": return _do_heal()
		"boomerang": return _do_boomerang()
		"tesla_chain": return _do_tesla()
		_: return _do_shoot_single()

# ---------- Comportamientos ----------

func _do_shoot_single() -> bool:
	var t := _find_target(_num("range", 500.0))
	if t == null:
		return false
	_fire_projectile(_dir_to(t), _num("projectile_speed", 600.0), _num("pierce", 0.0), false, _num("range", 500.0))
	return true

func _do_shoot_burst() -> bool:
	var t := _find_target(_num("range", 500.0))
	if t == null:
		return false
	_burst_dir = _dir_to(t)
	_burst_left = int(_num("projectile_count", 3.0))
	_burst_timer = 0.0
	return true

func _do_shoot_cone() -> bool:
	var t := _find_target(_num("range", 320.0))
	if t == null:
		return false
	var dir := _dir_to(t)
	var n := int(_num("projectile_count", 6.0))
	var spread := _num("spread", 40.0)
	for i in n:
		var frac := 0.0 if n <= 1 else (float(i) / float(n - 1) - 0.5)
		var a := deg_to_rad(spread * frac)
		_fire_projectile(dir.rotated(a), _num("projectile_speed", 600.0), 0.0, false, _num("range", 320.0))
	return true

func _do_shoot_pierce() -> bool:
	var t := _find_target(_num("range", 560.0))
	if t == null:
		return false
	# Fase 21.B: la perforación tiene techo (archetype_max_targets). Un rifle que
	# atraviesa una fila entera (Barrett pierce 99) escalaba con la densidad; ahora
	# perfora una fila LARGA pero acotada. Los de pierce bajo (Kar98k) no se tocan.
	var pierce := minf(_num("pierce", 99.0), float(_max_targets("shoot_pierce") - 1))
	_fire_projectile(_dir_to(t), _num("projectile_speed", 900.0), pierce, false, _num("range", 560.0))
	return true

func _do_boomerang() -> bool:
	var t := _find_target(_num("range", 340.0))
	if t == null:
		return false
	_fire_projectile(_dir_to(t), _num("projectile_speed", 520.0), _num("pierce", 99.0), true, _num("range", 340.0))
	return true

func _do_melee_arc() -> bool:
	var reach := _reach(_num("range", 130.0))
	var arc := _num("arc_degrees", 180.0)
	var facing := _facing(reach)
	if facing == Vector2.ZERO:
		return false
	var hit := false
	var hits := 0
	var cap := _max_targets("melee_arc")
	for e in _active():
		if not _valid(e):
			continue
		var to: Vector2 = e.global_position - global_position
		if to.length() > reach:
			continue
		if arc < 360.0 and rad_to_deg(absf(facing.angle_to(to.normalized()))) > arc * 0.5:
			continue
		_hit(e, facing)
		hit = true
		hits += 1
		if hits >= cap:
			break
	if hit:
		_vfx_swing(facing, arc, reach)
	return hit

func _do_melee_thrust() -> bool:
	var reach := _reach(_num("range", 125.0))
	var facing := _facing(reach)
	if facing == Vector2.ZERO:
		return false
	var perp := Vector2(-facing.y, facing.x)
	var cands: Array = []
	for e in _active():
		if not _valid(e):
			continue
		var to: Vector2 = e.global_position - global_position
		var proj := to.dot(facing)
		if proj < 0.0 or proj > reach:
			continue
		if absf(to.dot(perp)) > 42.0:
			continue
		cands.append([proj, e])
	if cands.is_empty():
		return false
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var max_hits := int(_num("pierce", 2.0)) + 1
	for i in mini(max_hits, cands.size()):
		_hit(cands[i][1], facing)
	_vfx_thrust(facing, reach)
	return true

## Orbital (Fase 24.A). BUG viejo: solo chequeaba golpes en el INSTANTE en que el
## cooldown global expiraba (1 vez cada ~0.35s) y en un único punto de 30px, mientras
## la bola TELEPORTABA ~64° entre chequeos y orbitaba a r=92 — POR FUERA de donde la
## horda se apila (r~20-60). Resultado: casi nunca conectaba -> "no hace daño". Fix:
## detección CONTINUA por frame con cooldown de re-golpe POR ENEMIGO (barre el anillo
## y pega a todo lo que cruza, sin multi-hit por frame). El radio de órbita se bajó en
## datos para que la bola pase por el centro de la horda.
func _process_orbital(delta: float) -> void:
	_orbit_angle += delta * ORBIT_TURN_SPEED
	var center := GameState.player.global_position + Vector2(cos(_orbit_angle), sin(_orbit_angle)) * _num("orbit_radius", 90.0)
	_ensure_orbit_visual()
	if _persistent_vfx:
		_persistent_vfx.global_position = center
	# Cooldowns de re-golpe por enemigo (así cada uno recibe golpe cada `cooldown`, no cada frame).
	for k in _orbit_hit_cd.keys():
		_orbit_hit_cd[k] -= delta
		if _orbit_hit_cd[k] <= 0.0:
			_orbit_hit_cd.erase(k)
	_orbit_sfx_cd -= delta
	var rehit := _effective_cooldown()
	var cap := _max_targets("melee_orbital")
	var hits := 0
	for e in _active():
		if not _valid(e):
			continue
		if _orbit_hit_cd.has(e.get_instance_id()):
			continue
		if e.global_position.distance_to(center) <= ORBIT_HIT_RADIUS:
			_hit_from(e, center)
			_orbit_hit_cd[e.get_instance_id()] = rehit
			hits += 1
			if hits >= cap:
				break
	if hits > 0 and _orbit_sfx_cd <= 0.0:
		Audio.play_weapon(def, global_position)   # el orbital antes era MUDO (no pasaba por el SFX del _process)
		_orbit_sfx_cd = rehit

func _do_explosive() -> bool:
	var radius := _num("aoe_radius", 100.0)
	var center = _densest_point(_num("range", 460.0), radius)
	if center == null:
		return false
	var c: Vector2 = center
	var hits := 0
	var cap := _max_targets("explosive")
	for e in _active():
		if _valid(e) and e.global_position.distance_to(c) <= radius:
			_hit_from(e, c)   # sin auto-daño: nunca tocamos al jugador
			hits += 1
			if hits >= cap:
				break
	_vfx_explosion(c, radius)
	return true

func _do_flame() -> bool:
	var reach := _reach(_num("range", 200.0))
	var arc := _num("arc_degrees", 60.0)
	var facing := _facing(reach)
	if facing == Vector2.ZERO:
		return false
	var hit := false
	var hits := 0
	var cap := _max_targets("flame_dot")
	for e in _active():
		if not _valid(e):
			continue
		var to: Vector2 = e.global_position - global_position
		if to.length() > reach:
			continue
		if rad_to_deg(absf(facing.angle_to(to.normalized()))) > arc * 0.5:
			continue
		_hit(e, facing)
		e.apply_burn(_num("dot_dps", 6.0) * _rank_mult(), _num("dot_duration", 3.0))
		hit = true
		hits += 1
		if hits >= cap:
			break
	if hit:
		_vfx_cone(facing, arc, reach, Color(1.0, 0.55, 0.2))
	return true

func _do_aura() -> bool:
	var radius := _num("aoe_radius", 150.0)
	var slow := _num("slow", 0.0)
	var hits := 0
	var cap := _max_targets("aura")
	for e in _active():
		if _valid(e) and GameState.player.global_position.distance_to(e.global_position) <= radius:
			_hit_from(e, GameState.player.global_position)
			if slow > 0.0:
				e.apply_slow(slow, _num("slow_duration", 1.0))
			hits += 1
			if hits >= cap:
				break
	return true

func _do_heal() -> bool:
	var s := _stats()
	var amount := _num("heal", 6.0) * _rank_mult() + 0.15 * s.get_stat("elemental_damage") + 0.5 * s.get_stat("health_regen")
	GameState.player.heal(amount)
	_vfx_ring(GameState.player.global_position, 40.0, Color(0.4, 1.0, 0.6))
	return true

func _do_tesla() -> bool:
	var first := _find_target(_num("range", 420.0))
	if first == null:
		return false
	var chain := int(_num("chain", 4.0))
	var chain_range := _num("chain_range", 200.0)
	var hit: Array = []
	var points: Array = [global_position]
	var current: Node = first
	while current != null and hit.size() < chain:
		_hit_from(current, points[points.size() - 1])
		hit.append(current)
		points.append(current.global_position)
		current = _nearest_to(current.global_position, chain_range, hit)
	_vfx_tesla(points)
	return true

# ---------- Daño ----------

func _hit(e: Node, dir: Vector2) -> void:
	var t := _traits()
	var roll := _roll_damage()
	var dmg: float = roll.x
	var is_crit: bool = roll.y > 0.5
	# Machete: +daño contra enemigos con poca vida (remate).
	if float(t.get("dmg_vs_low_hp", 0.0)) > 0.0 and e.has_method("hp_fraction"):
		if e.hp_fraction() < float(t.get("low_hp_threshold", 0.3)):
			dmg *= 1.0 + float(t["dmg_vs_low_hp"])
	var pos: Vector2 = e.global_position
	var killed: bool = e.take_damage(dmg, dir, _knockback(), is_crit, false)
	if float(t.get("damage_lifesteal", 0.0)) > 0.0:   # Aspiradora de vida
		GameState.player.heal(dmg * float(t["damage_lifesteal"]))
	_apply_hit_traits(t, e, is_crit, killed, pos)

## Rasgos que se disparan al golpear/matar (data-driven, extensible).
func _apply_hit_traits(t: Dictionary, e: Node, is_crit: bool, killed: bool, pos: Vector2) -> void:
	var stun_chance: float = float(t.get("stun_chance", 0.0))
	if stun_chance > 0.0 and randf() < stun_chance and e.has_method("apply_stun"):
		e.apply_stun(float(t.get("stun_duration", 0.5)))
	if float(t.get("shrink", 0.0)) > 0.0 and e.has_method("apply_shrink"):
		e.apply_shrink(float(t["shrink"]))
	if is_crit and float(t.get("crit_lifesteal", 0.0)) > 0.0:        # Hoz
		GameState.player.heal(float(t["crit_lifesteal"]))
	if killed:
		if float(t.get("kill_gold", 0.0)) > 0.0:                     # Daga dorada
			GameState.add_gold(int(t["kill_gold"]))
		if is_crit and str(t.get("on_crit_kill", "")) == "explode":  # Guadaña
			_trait_explode(pos, float(t.get("explode_radius", 85.0)), float(t.get("explode_damage", 14.0)) * _rank_mult())

func _trait_explode(pos: Vector2, radius: float, dmg: float) -> void:
	for e in _active():
		if _valid(e) and e.global_position.distance_to(pos) <= radius:
			e.take_damage(dmg, (e.global_position - pos).normalized(), 0.0, false, false)
	_vfx_explosion(pos, radius)

func _hit_from(e: Node, source: Vector2) -> void:
	var dir: Vector2 = (e.global_position - source).normalized()
	_hit(e, dir)

func _roll_damage() -> Vector2:
	var s := _stats()
	var t := _traits()
	var dmg_pct := s.get_stat("damage_percent")
	if bool(t.get("no_debuff", false)):           # AK-12: sus stats no bajan
		dmg_pct = maxf(dmg_pct, 0.0)
	var global_mult: float = float(GameData.run_config.get("weapon_damage_mult", 1.0))   # Balance Fase 8: -20% global
	var base := (_num("damage", 10.0) * _rank_mult() * global_mult + _flat_bonus()) * (1.0 + dmg_pct / 100.0)
	# Fase 21.B: compensación a las armas de OBJETIVO ÚNICO (pistola/ráfaga). Las de
	# área escalan con la densidad de la horda (más zombies = más golpes); las single
	# no, así que su daño POR GOLPE es mayor para que sean viables (empezar con la
	# pistola del Policía) sin volverse AoE. Junto con archetype_max_targets (tope de
	# las de área) equilibra el DPS-vs-horda entre arquetipos.
	var beh := str(def.get("behavior", ""))
	if beh == "shoot_single" or beh == "shoot_burst":
		base *= float(GameData.run_config.get("single_target_damage_mult", 1.0))
	# Hacha vikinga: +daño por vida faltante del jugador ("furia").
	var missing: float = float(t.get("dmg_missing", 0.0))
	if missing > 0.0:
		var p := GameState.player
		var frac_missing := 1.0 - clampf(p.current_hp / maxf(p.max_hp, 1.0), 0.0, 1.0)
		base *= 1.0 + missing * frac_missing
	# Bayoneta M9: +daño si tenés otra arma de cierta categoría equipada.
	var bic: Dictionary = t.get("bonus_if_category", {})
	if not bic.is_empty():
		var cat := str(bic.get("category", ""))
		for w in GameState.player.weapons:
			if w != self and cat in w.categories():
				base *= 1.0 + float(bic.get("mult", 0.2))
				break
	# Crítico con rendimiento decreciente (Fase 21.B): el bono de arma (Karambit /
	# high_crit) entra como `extra` a la chance CRUDA y todo pasa por el soft-cap.
	var crit_extra := float(t.get("self_crit_bonus", 0.0))   # Karambit
	if str(def.get("special", "")) == "high_crit":
		crit_extra += 15.0
	var is_crit := randf() < s.crit_chance_effective(crit_extra)
	if is_crit:
		# crit_damage_mult (knob 22.A): escala el BONO de crítico (no el daño base).
		var cdm: float = float(GameData.run_config.get("crit_damage_mult", 1.0))
		base *= 1.0 + (s.crit_multiplier() - 1.0) * cdm
	return Vector2(base, 1.0 if is_crit else 0.0)

func _flat_bonus() -> float:
	match _damage_type():
		"melee": return _stats().get_stat("melee_damage")
		"elemental": return _stats().get_stat("elemental_damage")
		_: return _stats().get_stat("ranged_damage")

func _damage_type() -> String:
	var b := str(def.get("behavior", ""))
	if b in ["melee_arc", "melee_thrust", "melee_orbital"]:
		return "melee"
	if b in ["tesla_chain", "aura", "flame_dot", "heal_orb"]:
		return "elemental"
	return "ranged"

func _knockback() -> float:
	return _num("knockback", 0.0) * (1.0 + _stats().get_stat("knockback") / 100.0)

func _fire_projectile(dir: Vector2, speed: float, pierce: float, boomerang: bool, rng: float) -> void:
	var t := _traits()
	var armor_pierce := bool(t.get("pierce_armor", false))
	_spawn_projectile(dir, speed, pierce, boomerang, rng, armor_pierce)
	# PPSh-41: cada N disparos, ráfaga doble extra.
	var cycle := int(t.get("shot_cycle", 0))
	if cycle > 0:
		_shot_count += 1
		if _shot_count % cycle == 0:
			for i in 3:
				_spawn_projectile(_spread(dir, 8.0), speed, pierce, boomerang, rng, armor_pierce)

func _spawn_projectile(dir: Vector2, speed: float, pierce: float, boomerang: bool, rng: float, armor_pierce: bool) -> void:
	var roll := _roll_damage()
	var p := PROJECTILE_SCENE.instantiate()
	GameState.world.add_child(p)
	p.global_position = global_position
	p.setup({
		"dir": dir, "speed": speed, "damage": roll.x, "knockback": _knockback(),
		"crit": roll.y > 0.5, "color": _color(), "pierce": int(pierce),
		"boomerang": boomerang, "range": rng, "owner": GameState.player,
		"pierce_armor": armor_pierce,
	})

# ---------- Objetivos ----------

func _active() -> Array:
	return EnemyPool.active_enemies()

func _valid(e) -> bool:
	return is_instance_valid(e) and e.visible

func _nearest(reach: float) -> Node:
	var r := _reach(reach)
	var best := r * r
	var nearest: Node = null
	for e in _active():
		if not _valid(e):
			continue
		var d: float = global_position.distance_squared_to(e.global_position)
		if d < best:
			best = d
			nearest = e
	return nearest

func _traits() -> Dictionary:
	return def.get("traits", {})

## Apuntado: rasgo "target":"max_hp" (Mosin) va al enemigo con más vida.
func _find_target(reach: float) -> Node:
	if str(_traits().get("target", "")) == "max_hp":
		return _highest_hp(reach)
	return _nearest(reach)

func _highest_hp(reach: float) -> Node:
	var r := _reach(reach)
	var best_hp := -1.0
	var target: Node = null
	for e in _active():
		if not _valid(e):
			continue
		if global_position.distance_to(e.global_position) > r:
			continue
		var h: float = e.hp
		if h > best_hp:
			best_hp = h
			target = e
	return target

func _nearest_to(pos: Vector2, radius: float, exclude: Array) -> Node:
	var best := radius * radius
	var nearest: Node = null
	for e in _active():
		if not _valid(e) or e in exclude:
			continue
		var d: float = pos.distance_squared_to(e.global_position)
		if d < best:
			best = d
			nearest = e
	return nearest

## Centro del grupo más denso dentro del rango (para explosivos).
func _densest_point(reach: float, radius: float):
	var r := _reach(reach)
	var in_range: Array = []
	for e in _active():
		if _valid(e) and global_position.distance_to(e.global_position) <= r:
			in_range.append(e)
	if in_range.is_empty():
		return null
	var best_count := -1
	var best_pos := Vector2.ZERO
	for e in in_range:
		var count := 0
		for o in in_range:
			if e.global_position.distance_to(o.global_position) <= radius:
				count += 1
		if count > best_count:
			best_count = count
			best_pos = e.global_position
	return best_pos

## Dirección hacia el enemigo más cercano en rango; ZERO si no hay.
func _facing(reach: float) -> Vector2:
	var t := _nearest(reach)
	if t == null:
		return Vector2.ZERO
	return _dir_to(t)

func _dir_to(t: Node) -> Vector2:
	return (t.global_position - global_position).normalized()

# ---------- Helpers ----------

func _stats() -> Stats:
	return GameState.player.stats

func _num(key: String, default: float) -> float:
	return float(def.get(key, default))

func _rank_mult() -> float:
	return GameData.rank_mult(rank)

func _reach(base: float) -> float:
	return base * (1.0 + _stats().get_stat("attack_range") / 100.0)

func _color() -> Color:
	return Color(def.get("color", "#ffd84a"))

func _spread(dir: Vector2, degrees: float) -> Vector2:
	return dir.rotated(deg_to_rad(randf_range(-degrees, degrees)))

# ---------- Visuales ----------

func _ensure_persistent_vfx(behavior: String) -> void:
	if _persistent_vfx != null:
		return
	if behavior == "aura":
		var ring := Polygon2D.new()
		ring.polygon = _circle_points(_num("aoe_radius", 150.0), 28)
		ring.color = Color(_color(), 0.10)
		ring.z_index = 5
		add_child(ring)   # sigue al jugador (weapon está bajo el player)
		_persistent_vfx = ring
	elif behavior == "heal_orb":
		var orb := Polygon2D.new()
		orb.polygon = _circle_points(8.0, 12)
		orb.color = Color(0.4, 1.0, 0.6)
		orb.z_index = 40
		GameState.world.add_child(orb)
		_persistent_vfx = orb

## Visual de la bola orbital. Fase 24.A: antes SIEMPRE dibujaba un cuadrado gris
## placeholder (la maza "no tenía imagen in-game" aunque su arte SÍ existe). Ahora usa
## el ícono del arma (arma_<id>.png) como Sprite2D; si falta, cae al cuadrado tintado.
func _ensure_orbit_visual() -> void:
	if _persistent_vfx != null:
		return
	var tex := GameData.weapon_icon(id())
	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		var target_px := 34.0                                 # tamaño de la bola en el mundo
		var w: float = maxf(1.0, float(tex.get_width()))
		spr.scale = Vector2.ONE * (target_px / w)
		spr.z_index = 40
		GameState.world.add_child(spr)
		_persistent_vfx = spr
		return
	var p := Polygon2D.new()
	var s := 9.0
	p.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
	p.color = _color()
	p.z_index = 40
	GameState.world.add_child(p)
	_persistent_vfx = p

func _vfx_swing(dir: Vector2, arc: float, reach: float) -> void:
	_vfx_cone(dir, arc, reach, Color(_color(), 0.5))

func _vfx_thrust(dir: Vector2, reach: float) -> void:
	_vfx_cone(dir, 16.0, reach, Color(_color(), 0.5))

func _vfx_cone(dir: Vector2, arc: float, reach: float, color: Color) -> void:
	if GameState.world == null:
		return
	var poly := Polygon2D.new()
	var pts: Array[Vector2] = [Vector2.ZERO]
	var steps := 10
	var half := deg_to_rad(minf(arc, 360.0) * 0.5)
	var base := dir.angle()
	for i in steps + 1:
		var a := base - half + (2.0 * half) * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * reach)
	poly.polygon = PackedVector2Array(pts)
	poly.color = color
	poly.global_position = global_position
	poly.z_index = 45
	GameState.world.add_child(poly)
	_fade_free(poly, 0.18)

func _vfx_explosion(center: Vector2, radius: float) -> void:
	if GameState.world == null:
		return
	var poly := Polygon2D.new()
	poly.polygon = _circle_points(radius, 24)
	poly.color = Color(1.0, 0.6, 0.2, 0.45)
	poly.global_position = center
	poly.z_index = 45
	poly.scale = Vector2(0.5, 0.5)
	GameState.world.add_child(poly)
	var tw := poly.create_tween()
	tw.tween_property(poly, "scale", Vector2(1.1, 1.1), 0.25)
	tw.parallel().tween_property(poly, "modulate:a", 0.0, 0.25)
	tw.tween_callback(poly.queue_free)

func _vfx_ring(center: Vector2, radius: float, color: Color) -> void:
	if GameState.world == null:
		return
	var poly := Polygon2D.new()
	poly.polygon = _circle_points(radius, 20)
	poly.color = Color(color, 0.4)
	poly.global_position = center
	poly.z_index = 45
	GameState.world.add_child(poly)
	_fade_free(poly, 0.3)

func _vfx_tesla(points: Array) -> void:
	if GameState.world == null or points.size() < 2:
		return
	var line := Line2D.new()
	line.width = 3.0
	line.default_color = Color(0.5, 0.85, 1.0, 0.9)
	line.z_index = 46
	for p in points:
		line.add_point(p)
	GameState.world.add_child(line)
	_fade_free(line, 0.15)

func _fade_free(node: CanvasItem, time: float) -> void:
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 0.0, time)
	tw.tween_callback(node.queue_free)

func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return PackedVector2Array(pts)

func _exit_tree() -> void:
	if is_instance_valid(_persistent_vfx):
		_persistent_vfx.queue_free()
	# Limpia los modificadores que dejó en el jugador (evita leaks al fusionar).
	if GameState.player != null and is_instance_valid(GameState.player):
		GameState.player.stats.remove_modifier("wpn_%d" % get_instance_id())
		GameState.player.stats.remove_modifier("wpnrank_%d" % get_instance_id())
