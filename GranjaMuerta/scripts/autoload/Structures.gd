## Structures: administra las estructuras [E] de los artefactos. Las (re)spawnea
## al inicio de cada ronda y mantiene el registro de señuelos para los enemigos.
extends Node

const STRUCTURE_SCENE := preload("res://scenes/structures/Structure.tscn")
const SPREAD_ARENA := Vector2(680, 360)   # dentro del patio, con margen a la cerca
const MIN_SPACING := 150.0                # separación mínima entre estructuras
const CENTER_CLEAR := 120.0               # deja libre el arranque del jugador (centro)

var owned: Array = []        # efectos de artefactos-estructura
var decoys: Array = []       # estructuras señuelo vivas
var _instances: Array = []

func _ready() -> void:
	EventBus.run_started.connect(_reset)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.player_died.connect(_clear_instances)

func _reset() -> void:
	owned.clear()
	_clear_instances()

func add_structure(effect: Dictionary) -> void:
	owned.append(effect)
	if GameState.world != null and not GameState.run_over:
		_spawn(effect, _one_position(_used_positions()))

## Al inicio de cada ronda: reaparecen TODAS repartidas por el patio (no apiladas).
func _on_wave_started(_n: int, _t: int) -> void:
	_clear_instances()
	var positions := _spread_positions(owned.size())
	for i in owned.size():
		_spawn(owned[i], positions[i])

func _spawn(effect: Dictionary, pos: Vector2) -> void:
	var s := STRUCTURE_SCENE.instantiate()
	GameState.world.add_child(s)
	s.setup(effect, pos)
	_instances.append(s)

## Genera n posiciones repartidas por todo el patio, separadas entre sí.
func _spread_positions(n: int) -> Array:
	var pts: Array = []
	for i in n:
		pts.append(_one_position(pts))
	return pts

func _one_position(existing: Array) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -1.0
	for attempt in 24:
		var p := Vector2(randf_range(-SPREAD_ARENA.x, SPREAD_ARENA.x), randf_range(-SPREAD_ARENA.y, SPREAD_ARENA.y))
		if p.length() < CENTER_CLEAR:
			continue
		var nearest := 1.0e20
		for q in existing:
			nearest = minf(nearest, p.distance_to(q))
		if existing.is_empty():
			return p
		if nearest >= MIN_SPACING:
			return p
		if nearest > best_score:   # guarda el mejor por si ninguno cumple
			best_score = nearest
			best = p
	return best

func _used_positions() -> Array:
	var out: Array = []
	for s in _instances:
		if is_instance_valid(s):
			out.append(s.global_position)
	return out

func _clear_instances() -> void:
	for s in _instances:
		if is_instance_valid(s):
			s.queue_free()
	_instances.clear()
	decoys.clear()

func register_decoy(s: Node) -> void:
	if s not in decoys:
		decoys.append(s)

func unregister_decoy(s: Node) -> void:
	decoys.erase(s)

## Punto al que debería ir un enemigo: el señuelo vivo más cercano dentro de
## max_range, o la posición del jugador si no hay ninguno.
func decoy_target(from_pos: Vector2, player_pos: Vector2, max_range: float) -> Vector2:
	if decoys.is_empty():
		return player_pos
	var best := max_range * max_range
	var target := player_pos
	for d in decoys:
		if is_instance_valid(d) and d.alive:
			var dd: float = from_pos.distance_squared_to(d.global_position)
			if dd < best:
				best = dd
				target = d.global_position
	return target
