## Enemy: zombie pooled con física simplificada. Data-driven por def["behavior"].
## Emerge del suelo (aviso de tierra ~0.5s) y luego ejecuta su comportamiento.
extends Area2D

const OFF_SCREEN := Vector2(-99999, -99999)
const CONTACT_DIST := 26.0
const CONTACT_INTERVAL := 0.5
const ENEMY_PROJECTILE := preload("res://scenes/enemies/EnemyProjectile.tscn")
const TOXIC_PUDDLE := preload("res://scenes/enemies/ToxicPuddle.tscn")
const DIRT_COLOR := Color(0.32, 0.22, 0.14)
# --- Arte real (Fase 11) ---
const ART_OVERSIZE := 2.1      # el sprite mide ~2.1x la caja de colisión (se lee sin cambiar el hitbox)
const ART_OUTLINE := 1.5       # contorno oscuro (Fase 13: +grueso, unifica y legibilidad nocturna)
const ELITE_TINT := 0.45       # cuánto tiñe el color de élite al sprite (1.0 lo taparía)
# Bamboleo procedural: NO existía para los enemigos (la Fase 6 lo pedía y quedó
# sin hacer, igual que el shader que descubrió la Fase 9). Con sprites reales un
# zombie que se desliza sin moverse canta mucho, así que va acá.
const BOB_SPEED := 9.0         # rad/s del bamboleo al caminar
const BOB_ANGLE := 0.09        # rad de rotación del bamboleo
const BOB_SQUASH := 0.05       # squash & stretch vertical
const LEAN_ANGLE := 0.16       # inclinación hacia donde camina

enum State { EMERGING, ACTIVE }

var def: Dictionary = {}
var behavior: String = "walker"
var hp: float = 0.0
var speed: float = 0.0
var contact_damage: float = 0.0
var is_elite: bool = false
var _resist: float = 0.0                 # reducción de daño de proyectiles (Chancho blindado)

var _xp_value: int = 1
var _gold_value: int = 1
var _base_color: Color
var _flash_time: float = 0.0
# --- Arte real (Fase 11) ---
# Si el enemigo tiene sprite, se dibuja el sprite y se apaga el Polygon2D
# placeholder. TODO lo que antes se hacía con `body.color` (tierra al emerger,
# color de élite, flash al golpe) pasa por _set_tint/_set_flash, que saben
# escribirle al que esté activo. Sin sprite, el juego sigue igual que antes.
var _use_art: bool = false
var _art_mat: ShaderMaterial = null
var _art_base_tint: Color = Color.WHITE
var _anim_t: float = 0.0                 # fase del bamboleo (aleatoria por enemigo)
var _art_base_scale: Vector2 = Vector2.ONE
var _shrink_scale: float = 1.0           # Rayo reductor (se acumula sobre la escala base)
var _face: float = 1.0                   # -1 = mirando a la izquierda (se espeja el sprite)
var _prev_pos: Vector2 = Vector2.ZERO     # para medir la velocidad real del frame (bamboleo)
var _shadow: Sprite2D = null              # sombra de contacto (Fase 13, pooled)
var _contact_cd: float = 0.0
var _active: bool = false
var _death_pos: Vector2 = Vector2.ZERO
var _last_crit: bool = false
var _elite_marker: Polygon2D = null      # Silbato: chevron sobre el élite

var _state: int = State.ACTIVE
var _emerge_time: float = 0.0
var _emerge_total: float = 0.5

# Estados
var _burn_dps: float = 0.0
var _burn_time: float = 0.0
var _burn_accum: float = 0.0
var _slow_factor: float = 1.0
var _slow_time: float = 0.0
var _stun_time: float = 0.0
var _haste_factor: float = 1.0
var _haste_time: float = 0.0
var _shrunk: bool = false

# Estado de comportamiento
var _spit_cd: float = 0.0
var _zig_t: float = 0.0
var _charge_state: int = 0               # 0 idle, 1 cargando
var _charge_dir: Vector2 = Vector2.ZERO
var _charge_timer: float = 0.0
var _charge_cd: float = 0.0
var _scream_cd: float = 0.0
var _cross_dir: Vector2 = Vector2.ZERO

# Modificadores de élite
var _max_hp: float = 0.0
var _is_toxico: bool = false
var _is_magnetico: bool = false
var _sanguijuela: float = 0.0
var _fertil_count: int = 0
var _fertil_id: String = "caminante"
var _maldito_frac: float = 0.0
var _magnet_radius: float = 130.0
var _magnet_stored: int = 0
var _trail_cd: float = 0.0
var _trail_dps: float = 8.0
var _trail_radius: float = 55.0
var _trail_duration: float = 2.0
var _trail_interval: float = 0.4

@onready var body: Polygon2D = $Body
@onready var art: Sprite2D = $Art
@onready var shape: CollisionShape2D = $CollisionShape2D

## Pinta al enemigo (placeholder o sprite) con un color base.
func _set_tint(c: Color) -> void:
	if _use_art:
		_art_mat.set_shader_parameter("tint", c)
	else:
		body.color = c

## Flash blanco del golpe. Sobre el Polygon2D alcanzaba con pintarlo blanco;
## sobre una textura hay que mezclarla a blanco en el shader.
func _set_flash(on: bool) -> void:
	if _use_art:
		_art_mat.set_shader_parameter("flash", 1.0 if on else 0.0)
	else:
		body.color = Color.WHITE if on else _base_color

## Color "normal" al que se vuelve tras el flash / al terminar de emerger.
func _norm_color() -> Color:
	return _art_base_tint if _use_art else _base_color

## Escala del gráfico como FACTOR (emerger, squash). El sprite ya trae su propia
## escala base para calzar con la colisión, así que se multiplica, no se pisa.
func _set_gfx_scale(f: Vector2) -> void:
	if _use_art:
		art.scale = _art_base_scale * f
	else:
		body.scale = f

## Rotación del gráfico (bamboleo / inclinación).
func _set_gfx_rot(r: float) -> void:
	if _use_art:
		art.rotation = r
	else:
		body.rotation = r

## Bamboleo procedural al caminar: rotación leve + squash & stretch + inclinación
## hacia la dirección de marcha, y espejado según hacia dónde va. Se mide del
## desplazamiento REAL del frame, así sirve para cualquier comportamiento
## (perseguir, zigzag, embestir) sin tocar cada uno.
func _animate(delta: float, stunned: bool) -> void:
	var vel := (global_position - _prev_pos) / maxf(delta, 0.0001)
	_prev_pos = global_position
	var moving := vel.length() > 4.0 and not stunned
	if moving:
		_anim_t += delta * BOB_SPEED
		if absf(vel.x) > 1.0:
			_face = signf(vel.x)
	var bob := sin(_anim_t) if moving else 0.0
	var squash := cos(_anim_t * 2.0) * BOB_SQUASH if moving else 0.0
	# El Colectivo fantasma es un bondi: no bambolea, solo se espeja.
	if behavior == "ghost_bus":
		bob = 0.0
		squash = 0.0
	var lean := clampf(vel.x / 90.0, -1.0, 1.0) * LEAN_ANGLE
	_set_gfx_rot(bob * BOB_ANGLE + lean * _face_rot_sign())
	_set_gfx_scale(Vector2(_face * (1.0 - squash * 0.5), 1.0 + squash) * _shrink_scale)

## Con el sprite espejado, la inclinación también se espeja (si no, se recuesta
## para el lado contrario al que camina).
func _face_rot_sign() -> float:
	return _face if _use_art else 1.0

## Prepara el sprite del enemigo escalado a su tamaño de colisión.
func _setup_art(id: String, s: float) -> void:
	var tex: Texture2D = GameData.enemy_sprite(id)
	_use_art = tex != null
	art.visible = _use_art
	body.visible = not _use_art
	if not _use_art:
		return
	art.texture = tex
	_art_mat = art.material as ShaderMaterial
	# El arte ocupa un poco más que la caja de colisión (ART_OVERSIZE) para que
	# el zombie se lea; el hitbox sigue siendo el de siempre (no toca el balance).
	var box := 2.0 * s * ART_OVERSIZE
	var k: float = box / maxf(float(tex.get_width()), float(tex.get_height()))
	_art_base_scale = Vector2.ONE * k
	art.scale = _art_base_scale
	# Apoyado en el piso: los pies quedan abajo del centro del hitbox.
	art.offset = Vector2(0, -float(tex.get_height()) * 0.5 + s * 0.35 / k)
	# Élite: el sprite no se repinta entero (taparía el arte); se tiñe apenas.
	_art_base_tint = Color.WHITE
	if is_elite:
		_art_base_tint = Color.WHITE.lerp(_base_color, ELITE_TINT)
	_set_flash(false)
	_art_mat.set_shader_parameter("outline_width", ART_OUTLINE)

## Sombra de contacto. El enemigo es POOLED: la sombra se crea una vez y se
## re-escala por tamaño en cada activación (crearla siempre la duplicaría).
func _setup_shadow(s: float) -> void:
	var width := 2.0 * s * 1.25
	if _shadow == null:
		_shadow = Fx.add_shadow(self, width, s * 0.72)
	else:
		var k: float = width / float(Fx.SHADOW_TEX.get_width())
		_shadow.scale = Vector2(k, k)
		_shadow.position.y = s * 0.72
		_shadow.visible = true

func activate(enemy_def: Dictionary, position: Vector2, mods: Dictionary = {}) -> void:
	def = enemy_def
	behavior = str(enemy_def.get("behavior", "walker"))
	SaveManager.discover("enemies", str(enemy_def.get("id", "")))
	var hp_mult: float = float(mods.get("hp", 1.0))
	var dmg_mult: float = float(mods.get("damage", 1.0))
	var spd_mult: float = float(mods.get("speed", 1.0))
	var gold_mult: float = float(mods.get("gold", 1.0))
	var size_mult: float = float(mods.get("size", 1.0))
	is_elite = bool(mods.get("is_elite", false))

	var global_hp_mult: float = float(GameData.run_config.get("enemy_hp_mult", 1.0))   # Balance Fase 8: +20% global
	hp = float(enemy_def.get("max_hp", 20)) * hp_mult * global_hp_mult
	speed = float(enemy_def.get("speed", 55)) * spd_mult * float(GameData.run_config.get("enemy_speed_mult", 1.0))   # knob 22.A (global)
	var global_dmg_mult: float = float(GameData.run_config.get("enemy_damage_mult", 1.0))   # Balance Fase 10: +15%
	contact_damage = float(enemy_def.get("contact_damage", 8)) * dmg_mult * global_dmg_mult
	_resist = float(enemy_def.get("projectile_resist", 0.0))
	_xp_value = int(enemy_def.get("xp_value", 1)) * (3 if is_elite else 1)
	_gold_value = int(round(float(enemy_def.get("gold_value", 1)) * gold_mult))
	# Silbato del Capataz: los élites dropean +recursos.
	if is_elite and is_instance_valid(GameState.player) and GameState.player.elite_loot_bonus > 0.0:
		_gold_value = int(round(_gold_value * (1.0 + GameState.player.elite_loot_bonus)))
	_base_color = mods.get("color", Color(enemy_def.get("color", "#6aa84f")))
	_max_hp = hp
	_apply_modifiers(mods.get("modifiers", []))

	global_position = position
	_prev_pos = position
	var s: float = float(enemy_def.get("size", 13)) * size_mult
	body.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
	shape.scale = Vector2.ONE * (s / 13.0)
	_setup_art(str(enemy_def.get("id", "")), s)
	_setup_shadow(s)
	_anim_t = randf() * TAU        # cada zombie bambolea en su propia fase

	_update_elite_marker(s)
	_reset_status()
	_reset_behavior()

	# Fase de emerger (el Enterrador casi no avisa; el resto ~0.5s).
	_emerge_total = 0.12 if behavior == "burrower" else 0.5
	_emerge_time = _emerge_total
	_state = State.EMERGING
	_set_tint(DIRT_COLOR)
	_set_gfx_scale(Vector2(1.0, 0.2))

	# El Colectivo fantasma cruza recto (no persigue).
	if behavior == "ghost_bus":
		_cross_dir = (GameState.player.global_position - position).normalized()
		if _cross_dir == Vector2.ZERO:
			_cross_dir = Vector2.RIGHT

	_active = true
	visible = true
	monitorable = true
	set_process(true)

func _reset_status() -> void:
	_flash_time = 0.0
	_contact_cd = 0.0
	_burn_dps = 0.0
	_burn_time = 0.0
	_burn_accum = 0.0
	_slow_factor = 1.0
	_slow_time = 0.0
	_stun_time = 0.0
	_haste_factor = 1.0
	_haste_time = 0.0
	_shrunk = false
	_shrink_scale = 1.0     # los enemigos son POOLED: sin esto uno reciclado nacería achicado
	_face = 1.0

func _reset_behavior() -> void:
	_spit_cd = float(def.get("spit_cooldown", 2.0))
	_zig_t = randf() * TAU
	_charge_state = 0
	_charge_timer = 0.0
	_charge_cd = float(def.get("charge_cooldown", 3.0))
	_scream_cd = float(def.get("scream_interval", 8.0))

## Aplica los modificadores de élite (data-driven). Se resetea a sí mismo.
func _apply_modifiers(ids: Array) -> void:
	_is_toxico = false
	_is_magnetico = false
	_sanguijuela = 0.0
	_fertil_count = 0
	_maldito_frac = 0.0
	_magnet_stored = 0
	_trail_cd = 0.0
	for id in ids:
		var m: Dictionary = GameData.elite_modifiers_by_id.get(id, {})
		if m.has("speed_mult"):
			speed *= float(m["speed_mult"])
		if m.has("damage_mult"):
			contact_damage *= float(m["damage_mult"])
		if m.has("proj_resist"):
			_resist = maxf(_resist, float(m["proj_resist"]))
		if bool(m.get("trail", false)):
			_is_toxico = true
			_trail_dps = float(m.get("trail_dps", 8))
			_trail_radius = float(m.get("trail_radius", 55))
			_trail_duration = float(m.get("trail_duration", 2.0))
			_trail_interval = float(m.get("trail_interval", 0.4))
		if bool(m.get("magnet", false)):
			_is_magnetico = true
			_magnet_radius = float(m.get("magnet_radius", 130))
		if m.has("spawn_on_death"):
			_fertil_count = int(m["spawn_on_death"])
			_fertil_id = str(m.get("spawn_id", "caminante"))
		if m.has("heal_elite_on_death"):
			_maldito_frac = float(m["heal_elite_on_death"])
		if m.has("lifesteal_on_hit"):
			_sanguijuela = float(m["lifesteal_on_hit"])
	if not ids.is_empty():
		var first: Dictionary = GameData.elite_modifiers_by_id.get(ids[0], {})
		if first.has("color"):
			_base_color = Color(first["color"])

## Silbato del Capataz: marca visible sobre los élites (chevron amarillo).
func _update_elite_marker(size: float) -> void:
	var want: bool = is_elite and is_instance_valid(GameState.player) and GameState.player.mark_elites
	if want and _elite_marker == null:
		_elite_marker = Polygon2D.new()
		_elite_marker.color = Color(1.0, 0.9, 0.25)
		_elite_marker.z_index = 30
		add_child(_elite_marker)
	elif not want and _elite_marker != null:
		_elite_marker.queue_free()
		_elite_marker = null
	if _elite_marker != null:
		var y := -size - 14.0
		_elite_marker.polygon = PackedVector2Array([Vector2(-8, y - 8), Vector2(8, y - 8), Vector2(0, y)])

func heal_hp(amount: float) -> void:
	hp = minf(hp + amount, _max_hp)

func deactivate() -> void:
	_active = false
	visible = false
	monitorable = false
	set_process(false)
	_set_gfx_scale(Vector2.ONE)
	_set_gfx_rot(0.0)
	global_position = OFF_SCREEN

func _process(delta: float) -> void:
	if GameState.player == null:
		return

	if _state == State.EMERGING:
		_emerge_time -= delta
		var t := 1.0 - clampf(_emerge_time / maxf(_emerge_total, 0.01), 0.0, 1.0)
		_set_gfx_scale(Vector2(1.0, lerpf(0.2, 1.0, t)))
		_set_tint(DIRT_COLOR.lerp(_norm_color(), t))
		if _emerge_time <= 0.0:
			_state = State.ACTIVE
			_set_gfx_scale(Vector2.ONE)
			_set_tint(_norm_color())
		return

	# --- Estados ---
	var eff_speed := speed
	var stunned := false
	if _stun_time > 0.0:
		_stun_time -= delta
		eff_speed = 0.0
		stunned = true
	elif _slow_time > 0.0:
		_slow_time -= delta
		eff_speed *= _slow_factor
	if _haste_time > 0.0:
		_haste_time -= delta
		eff_speed *= _haste_factor

	# --- Movimiento por comportamiento ---
	match behavior:
		"spitter": _move_spitter(delta, eff_speed)
		"dog": _move_dog(delta, eff_speed)
		"armored": _move_armored(delta, eff_speed)
		"crow": _move_crow(delta, eff_speed)
		"ghost_bus": _move_ghost(delta)
		"wailer":
			_move_chase(delta, eff_speed)
			_wail(delta)
		_:
			_move_chase(delta, eff_speed)

	# Evasión de obstáculos (los voladores los ignoran).
	if behavior != "crow" and behavior != "ghost_bus":
		_avoid_obstacles()

	_animate(delta, stunned)

	# --- Modificadores de élite en vivo ---
	if _is_toxico:
		_trail_cd -= delta
		if _trail_cd <= 0.0:
			_trail_cd = _trail_interval
			var puddle := TOXIC_PUDDLE.instantiate()
			GameState.world.add_child(puddle)
			puddle.global_position = global_position
			puddle.setup(_trail_radius, _trail_dps, _trail_duration)
	if _is_magnetico:
		for g in get_tree().get_nodes_in_group("gold_drop"):
			if not is_instance_valid(g):
				continue
			var gd: float = global_position.distance_to(g.global_position)
			if gd < _magnet_radius:
				g.global_position = g.global_position.move_toward(global_position, 220.0 * delta)
				if gd < 14.0:
					_magnet_stored += int(g.value)
					g.queue_free()

	# --- Daño de contacto al jugador ---
	if not stunned and contact_damage > 0.0:
		var pdist := GameState.player.global_position.distance_to(global_position)
		_contact_cd -= delta
		if pdist < CONTACT_DIST and _contact_cd <= 0.0:
			GameState.player.take_damage(contact_damage)
			_contact_cd = CONTACT_INTERVAL
			if _sanguijuela > 0.0:
				heal_hp(contact_damage * _sanguijuela)

	# --- Quemadura ---
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_accum += _burn_dps * delta
		if _burn_accum >= 1.0:
			var tick := floorf(_burn_accum)
			_burn_accum -= tick
			take_damage(tick)

	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0:
			_set_flash(false)

# ---------- Movimiento ----------

## Empuja al enemigo fuera de cualquier obstáculo (evita que se atasque adentro).
func _avoid_obstacles() -> void:
	for o in GameState.obstacles:
		var op: Vector2 = o["pos"]
		var mind: float = float(o["radius"]) + 15.0
		var d := global_position - op
		var dl := d.length()
		if dl < mind and dl > 0.01:
			global_position = op + d / dl * mind

func _target_pos() -> Vector2:
	var pp: Vector2 = GameState.player.global_position
	if not Structures.decoys.is_empty():
		return Structures.decoy_target(global_position, pp, 320.0)
	return pp

func _move_chase(delta: float, spd: float) -> void:
	if spd <= 0.0:
		return
	var d := _target_pos() - global_position
	var dist := d.length()
	if dist > 1.0:
		global_position += (d / dist) * spd * delta

func _move_spitter(delta: float, spd: float) -> void:
	var pp: Vector2 = GameState.player.global_position
	var d := pp - global_position
	var dist := d.length()
	var rng: float = float(def.get("spit_range", 300))
	if dist > rng and spd > 0.0:
		global_position += d.normalized() * spd * delta
	_spit_cd -= delta
	if _spit_cd <= 0.0 and dist <= rng * 1.2:
		_spit_cd = float(def.get("spit_cooldown", 2.2))
		var proj := ENEMY_PROJECTILE.instantiate()
		GameState.world.add_child(proj)
		proj.global_position = global_position
		proj.setup(d.normalized(), float(def.get("projectile_speed", 300)), float(def.get("projectile_damage", 8)) * float(GameData.run_config.get("enemy_damage_mult", 1.0)))

func _move_dog(delta: float, spd: float) -> void:
	if spd <= 0.0:
		return
	var d := _target_pos() - global_position
	var dist := d.length()
	if dist > 1.0:
		var dir := d / dist
		var perp := Vector2(-dir.y, dir.x)
		_zig_t += delta * 8.0
		global_position += (dir + perp * sin(_zig_t) * 0.6).normalized() * spd * delta

func _move_armored(delta: float, spd: float) -> void:
	var pp: Vector2 = GameState.player.global_position
	if _charge_state == 1:
		global_position += _charge_dir * float(def.get("charge_speed", 220)) * delta
		_charge_timer -= delta
		if _charge_timer <= 0.0:
			_charge_state = 0
			_charge_cd = float(def.get("charge_cooldown", 3.0))
		return
	var d := pp - global_position
	var dist := d.length()
	_charge_cd -= delta
	if _charge_cd <= 0.0 and dist < float(def.get("charge_range", 320)) and dist > 40.0:
		_charge_state = 1
		_charge_dir = d.normalized()
		_charge_timer = float(def.get("charge_range", 320)) / float(def.get("charge_speed", 220))
		return
	if dist > 1.0 and spd > 0.0:
		global_position += d.normalized() * spd * delta

func _move_crow(delta: float, spd: float) -> void:
	if spd <= 0.0:
		return
	# Sombrero del Espantapájaros: los cuervos ya no roban; van por el jugador.
	var no_steal: bool = is_instance_valid(GameState.player) and GameState.player.crows_dont_steal
	var target := null if no_steal else _nearest_gold()
	var tp: Vector2 = target.global_position if target != null else GameState.player.global_position
	var d := tp - global_position
	if d.length() > 1.0:
		global_position += d.normalized() * spd * delta
	if target != null and global_position.distance_to(tp) < 16.0:
		target.queue_free()   # se robó el drop de oro

func _nearest_gold() -> Node:
	var best := 1.0e20
	var nearest: Node = null
	for g in get_tree().get_nodes_in_group("gold_drop"):
		if not is_instance_valid(g):
			continue
		var dd: float = global_position.distance_squared_to(g.global_position)
		if dd < best:
			best = dd
			nearest = g
	return nearest

func _move_ghost(delta: float) -> void:
	global_position += _cross_dir * speed * delta
	if absf(global_position.x) > 1120.0 or absf(global_position.y) > 660.0:
		EnemyPool.despawn(self)   # cruzó el mapa, se va sin dropear

func _wail(delta: float) -> void:
	_scream_cd -= delta
	if _scream_cd > 0.0:
		return
	_scream_cd = float(def.get("scream_interval", 8.0))
	var r: float = float(def.get("scream_radius", 250))
	var factor: float = float(def.get("scream_haste", 1.4))
	var dur: float = float(def.get("scream_duration", 4.0))
	for e in EnemyPool.active_enemies():
		if e != self and is_instance_valid(e) and e.visible and e.global_position.distance_to(global_position) < r:
			e.apply_haste(factor, dur)

# ---------- Estados aplicados por armas/otros ----------

func apply_burn(dps: float, duration: float) -> void:
	if not _active:
		return
	_burn_dps = maxf(_burn_dps, dps)
	_burn_time = maxf(_burn_time, duration)

func apply_slow(factor: float, duration: float) -> void:
	if not _active:
		return
	_slow_factor = minf(_slow_factor, factor) if _slow_time > 0.0 else factor
	_slow_time = maxf(_slow_time, duration)

func apply_stun(duration: float) -> void:
	if not _active:
		return
	_stun_time = maxf(_stun_time, duration)

func apply_haste(factor: float, duration: float) -> void:
	if not _active:
		return
	_haste_factor = maxf(_haste_factor, factor)
	_haste_time = maxf(_haste_time, duration)

# ---------- Daño / muerte ----------

## Devuelve true si este golpe lo mató (para los rasgos on_kill / on_crit_kill).
func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 0.0, is_crit: bool = false, resistible: bool = false) -> bool:
	if not _active or _state == State.EMERGING:
		return false
	var dmg := amount
	if resistible and _resist > 0.0:
		dmg *= (1.0 - _resist)
	hp -= dmg
	_last_crit = is_crit
	_set_flash(true)
	_flash_time = 0.06
	EventBus.damage_dealt.emit(global_position, dmg, is_crit)
	if is_crit and is_instance_valid(GameState.player) and GameState.player.crit_stun:
		apply_stun(0.5)
	if knockback_force > 0.0 and knockback_dir != Vector2.ZERO and behavior != "ghost_bus":
		var kb_resist := 0.35 if is_elite else 1.0
		global_position += knockback_dir.normalized() * knockback_force * 0.03 * kb_resist
	if hp <= 0.0:
		_die()
		return true
	return false

func hp_fraction() -> float:
	return hp / maxf(_max_hp, 1.0)

## Rayo reductor: encoge al enemigo (una vez): -daño de contacto y -HP máx.
func apply_shrink(frac: float) -> void:
	if not _active or _shrunk:
		return
	_shrunk = true
	contact_damage *= (1.0 - frac)
	_max_hp *= (1.0 - frac)
	hp = minf(hp, _max_hp)
	_shrink_scale *= 0.7   # Rayo reductor: encoge también el arte
	_set_gfx_scale(Vector2.ONE * _shrink_scale)

func _die() -> void:
	if not _active:
		return
	_active = false
	set_process(false)
	_death_pos = global_position
	call_deferred("_finish_death")

func _finish_death() -> void:
	# Hinchado: deja charco tóxico.
	if behavior == "bloated":
		var puddle := TOXIC_PUDDLE.instantiate()
		GameState.world.add_child(puddle)
		puddle.global_position = _death_pos
		puddle.setup(float(def.get("toxic_radius", 72)), float(def.get("toxic_dps", 10)), float(def.get("toxic_duration", 2.0)))

	# Modificadores de muerte de élite.
	if _fertil_count > 0:
		var base := GameData.enemy_def(_fertil_id)
		if not base.is_empty():
			for i in _fertil_count:
				var a := randf() * TAU
				EnemyPool.spawn(base, _death_pos + Vector2(cos(a), sin(a)) * 30.0, {})   # NO élites → sin loop
	if _maldito_frac > 0.0:
		var target := _nearest_elite()
		if target != null:
			target.heal_hp(target._max_hp * _maldito_frac)

	# Magnético: suelta todo el oro absorbido junto.
	EventBus.enemy_died.emit(_death_pos, _xp_value, _gold_value + _magnet_stored)
	Audio.enemy_died(_death_pos, float(def.get("size", 12.0)), is_elite)   # pop compartido, pitch por tamaño
	if is_elite:
		EventBus.elite_died.emit(_death_pos, _last_crit)
	EnemyPool.despawn(self)

func _nearest_elite() -> Node:
	var best := 1.0e20
	var nearest: Node = null
	for e in EnemyPool.active_enemies():
		if e == self or not (is_instance_valid(e) and e.visible and e.is_elite):
			continue
		var d: float = _death_pos.distance_squared_to(e.global_position)
		if d < best:
			best = d
			nearest = e
	return nearest
