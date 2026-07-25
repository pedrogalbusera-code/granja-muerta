## Boss: entidad única (no pooled) con barra de HP y patrones telegrafiados.
## Se registra como objetivo en EnemyPool para que las armas lo apunten.
extends Area2D

enum St { IDLE, TELEGRAPH, EXECUTE, RECOVER }

const CONTACT_DIST := 48.0
const ARENA := Vector2(940, 520)   # Fase 10: vuelve al tamaño pre-Fase9
const TOXIC_PUDDLE := preload("res://scenes/enemies/ToxicPuddle.tscn")
const ENEMY_PROJECTILE := preload("res://scenes/enemies/EnemyProjectile.tscn")
const BOSS_RELIC_DROP := preload("res://scenes/pickups/BossRelicDrop.tscn")

var def: Dictionary = {}
var hp: float = 0.0
var max_hp: float = 0.0
var contact_damage: float = 0.0
var speed: float = 0.0

var _state: int = St.IDLE
var _timer: float = 0.0
var _pattern: Dictionary = {}
var _charge_dir: Vector2 = Vector2.ZERO
var _enraged: bool = false
var _vulnerable: float = 0.0
var _flash: float = 0.0
var _contact_cd: float = 0.0
var _base_color: Color
var _dead: bool = false
var _dmg_mult: float = 1.0   # Balance Fase 10: +25% al daño de patrones
var is_elite: bool = false          # las armas consultan esta prop
var _burn_dps: float = 0.0
var _burn_time: float = 0.0
var _burn_accum: float = 0.0

# Modificadores de élite (dif 6)
var _resist: float = 0.0
var _mod_toxico: bool = false
var _mod_magnetico: bool = false
var _mod_sanguijuela: float = 0.0
var _mod_fertil: int = 0
var _mod_fertil_id: String = "caminante"
var _mod_maldito: float = 0.0
var _trail_cd: float = 0.0
var _trail_dps: float = 8.0
var _trail_radius: float = 55.0
var _trail_dur: float = 2.0
var _trail_int: float = 0.4

@onready var body: Polygon2D = $Body
@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var tele: Polygon2D = $Telegraph
var _outline: Polygon2D = null      # contorno oscuro del cuerpo (Fase 13)

# Sprite real del jefe (Fase 20-d / Fase JEFES). Reemplaza el placeholder de polígono.
# Mismo patrón que enemy.gd: shader actor_art para tint/flash/contorno. El hitbox
# NO cambia (el arte solo se escala para leerse) -> balance idéntico.
# Fase JEFES: el sprite se agranda MUY por encima de la caja de colisión para que el
# jefe se vea como una MOLE al lado de un zombie común (oversize enemigo = 2.1, jefe = 3.4).
# Un jefe queda ~3-6x más alto y ~6-9x más ancho que un caminante. El hitbox sigue igual.
const BOSS_ART_OVERSIZE := 3.4      # el sprite mide ~3.4x la caja de colisión (mole amenazante)
const BOSS_ART_OUTLINE := 1.9       # contorno más grueso: legibilidad nocturna a gran tamaño
# Bamboleo pesado del jefe: MÁS LENTO y PESADO que el del zombie (BOB_SPEED 9 / ANGLE .09
# / SQUASH .05). Los jefes son moles: se contonean despacio, con más squash y un vaivén
# vertical de peso ("heave") que el zombie no tiene.
const BOSS_BOB_SPEED := 3.4         # rad/s (zombie: 9.0) — se mueven despacio
const BOSS_BOB_ANGLE := 0.045       # rad de rotación del contoneo
const BOSS_BOB_SQUASH := 0.06       # squash & stretch vertical (pesado)
const BOSS_BOB_HEAVE := 0.045       # vaivén vertical: la mole sube y baja al pisar
var _art: Sprite2D = null
var _art_mat: ShaderMaterial = null
var _use_art: bool = false
var _art_base_scale: Vector2 = Vector2.ONE   # escala k para calzar el arte (el squash multiplica)
var _art_base_off: Vector2 = Vector2.ZERO    # offset de apoyo en el piso (el heave se suma al position)
var _art_h: float = 0.0                       # alto del arte en px de mundo (para el heave)
var _anim_t: float = 0.0                       # fase del bamboleo (aleatoria por jefe)
var _face: float = 1.0                         # -1 espeja el sprite hacia donde camina
var _prev_pos: Vector2 = Vector2.ZERO          # para medir la velocidad real del frame
var _shadow: Sprite2D = null                   # sombra de contacto (se reescala al tamaño del arte)

## Prepara el sprite del jefe escalado MUY por encima de su caja de colisión (mole),
## reescala la sombra a la huella del arte y sube el telegraph por encima del sprite
## para que el aviso de ataque no quede tapado. Sin arte -> deja el polígono.
func _setup_boss_art(id: String, s: float) -> void:
	var tex: Texture2D = GameData.boss_sprite(id)
	_use_art = tex != null
	body.visible = not _use_art
	if _outline != null:
		_outline.visible = not _use_art
	if not _use_art:
		return
	if _art == null:
		_art = Sprite2D.new()
		_art_mat = ShaderMaterial.new()
		_art_mat.shader = load("res://assets/shaders/actor_art.gdshader")
		_art.material = _art_mat
		add_child(_art)
	_art.texture = tex
	# Oversize por jefe (opcional): permite empujar a los que quedan chicos para su
	# hitbox (ej. el Chancho es ancho y bajo) sin tocar la colisión ni el balance.
	var oversize: float = float(def.get("art_oversize", BOSS_ART_OVERSIZE))
	var box := 2.0 * s * oversize
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var k: float = box / maxf(tw, th)
	_art_base_scale = Vector2.ONE * k
	_art.scale = _art_base_scale
	_art_h = th * k
	# Apoyado en el piso: los pies quedan un poco abajo del centro del hitbox.
	_art_base_off = Vector2(0, -th * 0.5 + s * 0.5 / k)
	_art.offset = _art_base_off
	_art.position = Vector2.ZERO
	_art_mat.set_shader_parameter("outline_width", BOSS_ART_OUTLINE)
	_art_mat.set_shader_parameter("tint", Color.WHITE)
	_set_flash(false)
	_anim_t = randf() * TAU
	_prev_pos = global_position
	# Sombra proporcional al ARTE (no al hitbox): una mole tira una sombra grande.
	if _shadow != null:
		var sw: float = tw * k * 0.72          # huella ~ ancho visible del sprite
		var sk: float = sw / float(Fx.SHADOW_TEX.get_width())
		_shadow.scale = Vector2(sk, sk)
		_shadow.position = Vector2(0, s * 0.7)
	# El telegraph (aviso de ataque) sube POR ENCIMA del sprite: con una mole tapando
	# el suelo, los avisos chicos (charge/summon) quedarían ocultos detrás del arte.
	tele.z_index = 1
	tele.z_as_relative = true

## Flash blanco del golpe. Sobre el Polygon2D se pintaba blanco; sobre la textura
## hay que mezclar a blanco en el shader (igual que enemy.gd).
func _set_flash(on: bool) -> void:
	if _use_art:
		_art_mat.set_shader_parameter("flash", 1.0 if on else 0.0)
	else:
		body.color = Color.WHITE if on else _base_color

func setup(boss_def: Dictionary, hp_mult: float, modifiers: Array = []) -> void:
	def = boss_def
	var global_boss_mult: float = float(GameData.run_config.get("boss_hp_mult", 1.0))   # Balance Fase 8/21.B: jefes MUCHO más tanque (el Chancho r8 debe durar 40-60s)
	# 21.B: escalado extra por ronda de jefe (r8/14/20) para que los jefes tardíos no
	# caigan más rápido que el crecimiento de la build (boss_hp_wave_geom compuesto).
	var wave_geom: float = pow(float(GameData.run_config.get("boss_hp_wave_geom", 1.0)), maxf(0.0, float(GameState.current_wave - 8)))
	max_hp = float(boss_def.get("hp", 800)) * hp_mult * global_boss_mult * wave_geom
	hp = max_hp
	_dmg_mult = float(GameData.run_config.get("boss_damage_mult", 1.0))   # Balance Fase 10: +25% daño
	contact_damage = float(boss_def.get("contact_damage", 20)) * _dmg_mult
	speed = float(boss_def.get("speed", 70)) * float(GameData.run_config.get("boss_speed_mult", 1.0))   # +15% velocidad
	_base_color = Color(boss_def.get("color", "#e0a0b0"))
	var s: float = float(boss_def.get("size", 40))
	# Cuerpo REDONDO (matchea la colisión) con contorno oscuro grueso, para unificar
	# con los enemigos y no verse como un cuadrado pegado (Fase 13).
	body.polygon = _circle(s)
	if _outline == null:
		_outline = Polygon2D.new()
		_outline.color = Color(0.12, 0.09, 0.07)
		_outline.z_index = -1
		add_child(_outline)
		move_child(_outline, body.get_index())   # justo detrás del cuerpo
	_outline.polygon = _circle(s + 4.0)
	shape.scale = Vector2.ONE * (s / 13.0)
	_shadow = Fx.add_shadow(self, 2.0 * s * 1.15, s * 0.7)   # sombra (Fase 13; se reescala al arte)
	tele.visible = false
	_timer = float(boss_def.get("pattern_interval", 2.6))
	_apply_modifiers(modifiers)
	body.color = _base_color
	_setup_boss_art(str(boss_def.get("id", "")), s)   # Fase 20-d: sprite real si existe
	SaveManager.discover("bosses", str(boss_def.get("id", "")))   # Fase JEFES: aparece en el códice
	EnemyPool.register_target(self)
	var display_name := str(boss_def.get("name", "BOSS"))
	if not modifiers.is_empty():
		display_name = "%s [%s]" % [display_name, str(GameData.elite_modifiers_by_id.get(modifiers[0], {}).get("name", ""))]
	EventBus.boss_spawned.emit(display_name, max_hp)
	EventBus.boss_health_changed.emit(hp, max_hp)

func _apply_modifiers(ids: Array) -> void:
	for id in ids:
		var m: Dictionary = GameData.elite_modifiers_by_id.get(id, {})
		if m.has("speed_mult"):
			speed *= float(m["speed_mult"])
		if m.has("damage_mult"):
			contact_damage *= float(m["damage_mult"])
		if m.has("proj_resist"):
			_resist = maxf(_resist, float(m["proj_resist"]))
		if bool(m.get("trail", false)):
			_mod_toxico = true
			_trail_dps = float(m.get("trail_dps", 8))
			_trail_radius = float(m.get("trail_radius", 55))
			_trail_dur = float(m.get("trail_duration", 2.0))
			_trail_int = float(m.get("trail_interval", 0.4))
		if bool(m.get("magnet", false)):
			_mod_magnetico = true
		if m.has("spawn_on_death"):
			_mod_fertil = int(m["spawn_on_death"])
			_mod_fertil_id = str(m.get("spawn_id", "caminante"))
		if m.has("heal_elite_on_death"):
			_mod_maldito = float(m["heal_elite_on_death"])
		if m.has("lifesteal_on_hit"):
			_mod_sanguijuela = float(m["lifesteal_on_hit"])
	if not ids.is_empty():
		var first: Dictionary = GameData.elite_modifiers_by_id.get(ids[0], {})
		if first.has("color"):
			_base_color = Color(first["color"])

func _process(delta: float) -> void:
	if GameState.run_over or GameState.player == null:
		return
	var pp: Vector2 = GameState.player.global_position

	if not _enraged and hp <= max_hp * float(def.get("enrage_at", 0.0)):
		_enraged = true
		speed *= float(def.get("enrage_speed_mult", 1.0))

	if _vulnerable > 0.0:
		_vulnerable -= delta
	if bool(def.get("aspirate", false)) or _mod_magnetico:
		_aspirate(delta)
	if _mod_toxico:
		_trail_cd -= delta
		if _trail_cd <= 0.0:
			_trail_cd = _trail_int
			var puddle := TOXIC_PUDDLE.instantiate()
			GameState.world.add_child(puddle)
			puddle.global_position = global_position
			puddle.setup(_trail_radius, _trail_dps, _trail_dur)

	match _state:
		St.IDLE: _idle(delta, pp)
		St.TELEGRAPH: _telegraph(delta)
		St.EXECUTE: _execute(delta)
		St.RECOVER: _recover(delta)

	_contact_cd -= delta
	if pp.distance_to(global_position) < CONTACT_DIST and _contact_cd <= 0.0:
		GameState.player.take_damage(contact_damage)
		_contact_cd = 0.6
		if _mod_sanguijuela > 0.0:
			heal_hp(contact_damage * _mod_sanguijuela)

	# Quemadura (DoT de armas; los bosses SÍ se queman, pero son inmunes a CC).
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_accum += _burn_dps * delta
		if _burn_accum >= 1.0:
			var tick := floorf(_burn_accum)
			_burn_accum -= tick
			take_damage(tick)

	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_set_flash(false)

	if _use_art:
		_animate_boss(delta)

## Bamboleo procedural PESADO de la mole: contoneo lento + squash & stretch + un vaivén
## vertical de peso, y espejado hacia donde camina. Se mide del desplazamiento REAL del
## frame (igual que enemy.gd) así sirve para perseguir y para embestir, sin tocar patrones.
## Más lento/pesado que el zombie a propósito (son moles).
func _animate_boss(delta: float) -> void:
	var vel := (global_position - _prev_pos) / maxf(delta, 0.0001)
	_prev_pos = global_position
	var moving := vel.length() > 4.0
	if moving:
		_anim_t += delta * BOSS_BOB_SPEED
		if absf(vel.x) > 1.0:
			_face = signf(vel.x)
	var bob := sin(_anim_t) if moving else 0.0
	var squash := cos(_anim_t * 2.0) * BOSS_BOB_SQUASH if moving else 0.0
	# Vaivén vertical: la mole se alza y cae al pisar (siempre >= 0, apoya en el piso).
	var heave := absf(sin(_anim_t)) * _art_h * BOSS_BOB_HEAVE if moving else 0.0
	_art.rotation = bob * BOSS_BOB_ANGLE
	_art.scale = _art_base_scale * Vector2(_face * (1.0 - squash * 0.5), 1.0 + squash)
	_art.position = Vector2(0, -heave)

# Estados: los bosses se queman pero ignoran slow/stun/haste.
func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_time = maxf(_burn_time, duration)

func apply_slow(_factor: float, _duration: float) -> void:
	pass

func apply_stun(_duration: float) -> void:
	pass

func apply_haste(_factor: float, _duration: float) -> void:
	pass

func heal_hp(amount: float) -> void:
	hp = minf(hp + amount, max_hp)
	EventBus.boss_health_changed.emit(hp, max_hp)

func _idle(delta: float, pp: Vector2) -> void:
	var d := pp - global_position
	if d.length() > 60.0:
		global_position += d.normalized() * speed * delta
	global_position = _clamp(global_position)
	_timer -= delta
	if _timer <= 0.0:
		_pattern = def["patterns"][randi() % def["patterns"].size()]
		_state = St.TELEGRAPH
		_timer = float(_pattern.get("telegraph", 0.7))
		_show_telegraph()

func _telegraph(delta: float) -> void:
	# Parpadeo de aviso legible.
	tele.modulate.a = 0.35 + 0.35 * sin(_timer * 30.0)
	_timer -= delta
	if _timer <= 0.0:
		tele.visible = false
		_start_execute()

func _start_execute() -> void:
	_state = St.EXECUTE
	var pp: Vector2 = GameState.player.global_position
	match str(_pattern.get("type", "")):
		"charge":
			_charge_dir = (pp - global_position).normalized()
			_timer = float(_pattern.get("duration", 0.8))
		"stomp":
			if pp.distance_to(global_position) <= float(_pattern.get("radius", 190)):
				GameState.player.take_damage(float(_pattern.get("damage", 30)) * _dmg_mult)
			_vfx_ring(float(_pattern.get("radius", 190)), Color(1.0, 0.5, 0.2, 0.4))
			_timer = 0.3
		"summon":
			var base := GameData.enemy_def(str(_pattern.get("enemy", "gallina")))
			if not base.is_empty():
				for i in int(_pattern.get("count", 4)):
					var a := randf() * TAU
					EnemyPool.spawn(base, _clamp(global_position + Vector2(cos(a), sin(a)) * 60.0), {})
			_timer = 0.3
		"scream":
			# La Novia del Silo: acelera toda la horda (como la Llorona, en todo el mapa).
			for e in EnemyPool.active_enemies():
				if e != self and is_instance_valid(e) and e.has_method("apply_haste"):
					e.apply_haste(float(_pattern.get("haste", 1.4)), float(_pattern.get("duration", 5.0)))
			_timer = 0.4
		"shoot":
			# El Patrón: dispara al jugador (el único enemigo que te dispara).
			var n := int(_pattern.get("count", 1))
			for i in n:
				var proj := ENEMY_PROJECTILE.instantiate()
				GameState.world.add_child(proj)
				proj.global_position = global_position
				var spread := deg_to_rad(float(_pattern.get("spread", 0.0)) * (float(i) / maxf(n - 1, 1) - 0.5))
				proj.setup((pp - global_position).normalized().rotated(spread), 420.0, float(_pattern.get("damage", 20)) * _dmg_mult)
			_timer = 0.3

func _execute(delta: float) -> void:
	if str(_pattern.get("type", "")) == "charge":
		global_position = _clamp(global_position + _charge_dir * float(_pattern.get("speed", 450)) * delta)
		_timer -= delta
		if _timer <= 0.0:
			if bool(def.get("overheat_after_charge", false)):
				_vulnerable = 1.5   # ventana de daño x2
			_state = St.RECOVER
			_timer = 0.6
	else:
		_timer -= delta
		if _timer <= 0.0:
			_state = St.RECOVER
			_timer = 0.5

func _recover(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_state = St.IDLE
		_timer = float(def.get("pattern_interval", 2.6)) / (1.3 if _enraged else 1.0)

func take_damage(amount: float, _kb_dir: Vector2 = Vector2.ZERO, _kb_force: float = 0.0, is_crit: bool = false, _resistible: bool = false) -> bool:
	if _dead:
		return false
	var dmg := amount
	if _resistible_mod(_resistible):
		dmg *= (1.0 - _resist)
	if _vulnerable > 0.0:
		dmg *= 2.0
	hp -= dmg
	_set_flash(true)
	_flash = 0.05
	EventBus.damage_dealt.emit(global_position, dmg, is_crit)
	EventBus.boss_health_changed.emit(maxf(hp, 0.0), max_hp)
	if hp <= 0.0:
		_die()
		return true
	return false

func _resistible_mod(resistible: bool) -> bool:
	return resistible and _resist > 0.0

func hp_fraction() -> float:
	return hp / maxf(max_hp, 1.0)

func apply_shrink(_frac: float) -> void:
	pass   # los bosses no se encogen

## La muerte suele dispararse dentro de un callback de física (area_entered);
## diferimos los efectos (fin de ronda / clear_active) fuera del flush.
func _die() -> void:
	if _dead:
		return
	_dead = true
	set_process(false)
	EnemyPool.unregister_target(self)
	call_deferred("_finish_die")

func _finish_die() -> void:
	if _mod_fertil > 0:
		var base := GameData.enemy_def(_mod_fertil_id)
		if not base.is_empty():
			for i in _mod_fertil:
				var a := randf() * TAU
				EnemyPool.spawn(base, global_position + Vector2(cos(a), sin(a)) * 50.0, {})
	if _mod_maldito > 0.0:
		for e in EnemyPool.active_enemies():
			if is_instance_valid(e) and e != self and e.get("is_elite"):
				e.heal_hp(e._max_hp * _mod_maldito)
				break
	# Reliquia de jefe: drop garantizado (única por run) — la ronda NO termina acá.
	var boss_id := str(def.get("id", ""))
	if GameData.boss_relics.has(boss_id) and GameState.world != null:
		var drop := BOSS_RELIC_DROP.instantiate()
		GameState.world.add_child(drop)
		drop.global_position = global_position
		drop.setup(boss_id)
	EventBus.boss_died.emit()
	queue_free()

func _aspirate(delta: float) -> void:
	for g in get_tree().get_nodes_in_group("gold_drop"):
		if not is_instance_valid(g):
			continue
		var gd: float = global_position.distance_to(g.global_position)
		if gd < 240.0:
			g.global_position = g.global_position.move_toward(global_position, 260.0 * delta)
			if gd < 24.0:
				hp = minf(hp + 6.0, max_hp)
				g.queue_free()
				EventBus.boss_health_changed.emit(hp, max_hp)

## Debug/captura (Fase JEFES): congela un telegraph para verificar que el aviso se lee
## POR ENCIMA del sprite grande. kind = "stomp" | "charge" | "summon".
func debug_freeze_telegraph(kind: String) -> void:
	_pattern = {"type": kind, "radius": 190}
	_state = St.TELEGRAPH
	_timer = 9999.0
	_show_telegraph()
	tele.modulate.a = 0.55
	set_process(false)   # queda quieto con el aviso puesto

func _show_telegraph() -> void:
	tele.visible = true
	tele.modulate.a = 0.5
	var t := str(_pattern.get("type", ""))
	if t == "stomp":
		tele.polygon = _circle(float(_pattern.get("radius", 190)))
		tele.color = Color(1.0, 0.4, 0.2, 0.5)
	elif t == "charge":
		tele.polygon = _circle(70.0)
		tele.color = Color(1.0, 0.2, 0.2, 0.5)
	else:
		tele.polygon = _circle(80.0)
		tele.color = Color(0.6, 0.4, 1.0, 0.5)

func _vfx_ring(radius: float, color: Color) -> void:
	if GameState.world == null:
		return
	var poly := Polygon2D.new()
	poly.polygon = _circle(radius)
	poly.color = color
	poly.global_position = global_position
	poly.z_index = 45
	GameState.world.add_child(poly)
	var tw := poly.create_tween()
	tw.tween_property(poly, "modulate:a", 0.0, 0.3)
	tw.tween_callback(poly.queue_free)

func _clamp(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, -ARENA.x, ARENA.x), clampf(pos.y, -ARENA.y, ARENA.y))

func _square(s: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])

func _circle(radius: float) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return PackedVector2Array(pts)

func _exit_tree() -> void:
	EnemyPool.unregister_target(self)
