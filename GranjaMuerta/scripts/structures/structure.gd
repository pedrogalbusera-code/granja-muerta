## Structure [E]: entidad en el mapa con HP propio. Recibe daño de los zombies
## cercanos; si la rompen, reaparece la próxima ronda. Comportamiento por 'kind'.
extends Node2D

const PROJECTILE_SCENE := preload("res://scenes/weapons/Projectile.tscn")
const CONTACT_RADIUS := 30.0
const ENEMY_DPS := 7.0   # daño que cada zombie adyacente le hace por segundo
const ARENA := Vector2(940, 520)   # Fase 10: vuelve al tamaño pre-Fase9

const EMERGE_TIME := 0.55
const DIRT_COLOR := Color(0.32, 0.22, 0.14)

var kind: String = "decoy"
var params: Dictionary = {}
var max_hp: float = 40.0
var hp: float = 40.0
var alive: bool = false

var _tick: float = 0.0
var _spawn_pos: Vector2 = Vector2.ZERO
var _has_spawn_pos: bool = false
var _base_color: Color = Color.GRAY
var _emerging: bool = false
var _emerge_t: float = 0.0

@onready var body: Polygon2D = $Body
@onready var hp_fill: ColorRect = $HPBarFill
var _shadow: Sprite2D = null      # sombra de contacto (Fase 13)

const KIND_COLOR := {
	"decoy": Color(0.7, 0.6, 0.3),
	"gold": Color(0.9, 0.8, 0.3),
	"turret": Color(0.5, 0.6, 0.7),
	"heal": Color(0.9, 0.5, 0.3),
	"slow_aura": Color(0.5, 0.4, 0.7),
	"stun_pulse": Color(0.4, 0.6, 0.9),
	"crosser": Color(0.6, 0.35, 0.2),
}

var _cross_dir: Vector2 = Vector2.RIGHT

func setup(effect: Dictionary, pos = null) -> void:
	kind = str(effect.get("kind", "decoy"))
	params = effect
	# El Taller (mejora "piezas") sube el HP de las estructuras.
	var hp_mult: float = 1.0 + SaveManager.sector_level("taller", "piezas") * 0.10
	max_hp = float(effect.get("hp", 40.0)) * hp_mult
	_base_color = KIND_COLOR.get(kind, Color.GRAY)
	body.color = _base_color
	if _shadow == null:
		_shadow = Fx.add_shadow(self, 40.0, 15.0)   # sombra de contacto (Fase 13)
	if pos != null:
		_spawn_pos = pos
		_has_spawn_pos = true
	respawn()

func respawn() -> void:
	hp = max_hp
	alive = true
	visible = true
	_tick = 0.0
	if _has_spawn_pos:
		global_position = _spawn_pos
	else:
		var a := randf() * TAU
		global_position = GameState.player.global_position + Vector2(cos(a), sin(a)) * randf_range(70.0, 140.0)
	global_position.x = clampf(global_position.x, -ARENA.x, ARENA.x)
	global_position.y = clampf(global_position.y, -ARENA.y, ARENA.y)
	_update_bar()
	_start_emerge()
	if kind == "decoy":
		Structures.register_decoy(self)
	if kind == "crosser":
		_cross_dir = Vector2.RIGHT.rotated(randf() * TAU)

## Animación de aparición: surge de la tierra (achatada + color tierra) con polvo.
func _start_emerge() -> void:
	_emerging = true
	_emerge_t = EMERGE_TIME
	body.scale = Vector2(1.0, 0.15)
	body.color = DIRT_COLOR
	_spawn_dust()

func _spawn_dust() -> void:
	if GameState.world == null:
		return
	for i in 6:
		var d := Polygon2D.new()
		var s := randf_range(3.0, 6.0)
		d.polygon = PackedVector2Array([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)])
		d.color = DIRT_COLOR
		d.z_index = 19
		d.global_position = global_position
		GameState.world.add_child(d)
		var a := randf() * TAU
		var target: Vector2 = global_position + Vector2(cos(a), sin(a)) * randf_range(18.0, 38.0) + Vector2(0, -6)
		var tw := d.create_tween()
		tw.tween_property(d, "global_position", target, 0.4)
		tw.parallel().tween_property(d, "modulate:a", 0.0, 0.4)
		tw.tween_callback(d.queue_free)

func _process(delta: float) -> void:
	if not alive:
		return

	# Mientras emerge: solo anima, no recibe daño ni ejecuta su comportamiento.
	if _emerging:
		_emerge_t -= delta
		var t: float = 1.0 - clampf(_emerge_t / EMERGE_TIME, 0.0, 1.0)
		body.scale = Vector2(1.0, lerpf(0.15, 1.0, t))
		body.color = DIRT_COLOR.lerp(_base_color, t)
		if _emerge_t <= 0.0:
			_emerging = false
			body.scale = Vector2.ONE
			body.color = _base_color
		return

	# Daño por zombies adyacentes (el cruzador es indestructible: pasa de largo).
	if kind != "crosser":
		var adjacent := 0
		for e in EnemyPool.active_enemies():
			if is_instance_valid(e) and e.visible and e.global_position.distance_to(global_position) < CONTACT_RADIUS:
				adjacent += 1
		if adjacent > 0:
			hp -= adjacent * ENEMY_DPS * delta
			_update_bar()
			if hp <= 0.0:
				_break()
				return

	_tick += delta
	match kind:
		"turret": _behavior_turret()
		"gold": _behavior_gold()
		"heal": _behavior_heal(delta)
		"decoy": _behavior_decoy(delta)
		"slow_aura": _behavior_slow_aura(delta)
		"stun_pulse": _behavior_stun_pulse()
		"crosser": _behavior_crosser(delta)

func _behavior_turret() -> void:
	var cd := float(params.get("cooldown", 0.8))
	if _tick < cd:
		return
	_tick = 0.0
	var range: float = float(params.get("range", 400.0))
	var best := range * range
	var target: Node = null
	for e in EnemyPool.active_enemies():
		if not (is_instance_valid(e) and e.visible):
			continue
		var d: float = global_position.distance_squared_to(e.global_position)
		if d < best:
			best = d
			target = e
	if target == null:
		return
	var p := PROJECTILE_SCENE.instantiate()
	GameState.world.add_child(p)
	p.global_position = global_position
	var dir: Vector2 = (target.global_position - global_position).normalized()
	p.setup({ "dir": dir, "speed": 700.0, "damage": float(params.get("damage", 8.0)),
		"knockback": 40.0, "color": Color(0.6, 0.8, 1.0), "range": range })

func _behavior_gold() -> void:
	var interval := float(params.get("interval", 5.0))
	if _tick >= interval:
		_tick = 0.0
		GameState.add_gold(int(params.get("amount", 1)))

func _behavior_heal(delta: float) -> void:
	var radius := float(params.get("radius", 120.0))
	if GameState.player.global_position.distance_to(global_position) <= radius:
		GameState.player.heal(float(params.get("heal", 2.0)) * delta)

func _behavior_decoy(_delta: float) -> void:
	# Los zombies cercanos lo persiguen (via registro) y se frenan al llegar.
	pass

func _behavior_slow_aura(_delta: float) -> void:
	var r := float(params.get("radius", 150))
	for e in EnemyPool.active_enemies():
		if is_instance_valid(e) and e.visible and e.global_position.distance_to(global_position) < r:
			e.apply_slow(float(params.get("slow", 0.7)), 0.5)

func _behavior_stun_pulse() -> void:
	var interval := float(params.get("interval", 6.0))
	if _tick < interval:
		return
	_tick = 0.0
	var r := float(params.get("radius", 180))
	for e in EnemyPool.active_enemies():
		if is_instance_valid(e) and e.visible and e.global_position.distance_to(global_position) < r:
			e.apply_stun(float(params.get("stun", 1.0)))

func _behavior_crosser(delta: float) -> void:
	global_position += _cross_dir * float(params.get("speed", 220)) * delta
	if absf(global_position.x) > ARENA.x:
		_cross_dir.x = -_cross_dir.x
	if absf(global_position.y) > ARENA.y:
		_cross_dir.y = -_cross_dir.y
	for e in EnemyPool.active_enemies():
		if is_instance_valid(e) and e.visible and e.global_position.distance_to(global_position) < 42.0:
			e.take_damage(float(params.get("damage", 20)), _cross_dir, 200.0, false, false)

func _break() -> void:
	alive = false
	visible = false
	if kind == "decoy":
		Structures.unregister_decoy(self)

func _update_bar() -> void:
	hp_fill.size.x = 30.0 * clampf(hp / max_hp, 0.0, 1.0)

func _exit_tree() -> void:
	if kind == "decoy":
		Structures.unregister_decoy(self)
