## EnemyPool: object pooling de enemigos. Reutiliza nodos en vez de
## instanciar/liberar en caliente. Base para soportar 300+ enemigos a 60 FPS.
extends Node

const ENEMY_SCENE := preload("res://scenes/actors/Enemy.tscn")
const INITIAL_SIZE := 200

var _available: Array = []   # nodos inactivos listos para reusar
var _active: Array = []      # nodos actualmente en juego
var _extra: Array = []       # objetivos no-pooled (bosses) para el apuntado de armas

## Reinicia el pool dentro del contenedor de mundo dado (llamado por Arena).
func setup(world: Node2D) -> void:
	for e in _active:
		if is_instance_valid(e):
			e.queue_free()
	for e in _available:
		if is_instance_valid(e):
			e.queue_free()
	_active.clear()
	_available.clear()
	for i in INITIAL_SIZE:
		var e := ENEMY_SCENE.instantiate()
		world.add_child(e)
		e.deactivate()
		_available.append(e)

func spawn(data: Dictionary, position: Vector2, mods: Dictionary = {}) -> Node:
	var e
	if _available.is_empty():
		e = ENEMY_SCENE.instantiate()
		if GameState.world:
			GameState.world.add_child(e)
	else:
		e = _available.pop_back()
	_active.append(e)
	e.activate(data, position, mods)
	return e

func despawn(e) -> void:
	_active.erase(e)
	if is_instance_valid(e):
		e.deactivate()
		_available.append(e)

func active_enemies() -> Array:
	if _extra.is_empty():
		return _active
	return _active + _extra

## Registra un objetivo no-pooled (boss) para que las armas lo apunten y le peguen.
func register_target(node: Node) -> void:
	if node not in _extra:
		_extra.append(node)

func unregister_target(node: Node) -> void:
	_extra.erase(node)

func active_count() -> int:
	return _active.size()

func available_count() -> int:
	return _available.size()

func total_count() -> int:
	return _active.size() + _available.size()

func extra_count() -> int:
	return _extra.size()

func clear_active() -> void:
	for e in _active.duplicate():
		despawn(e)

## Panel de ajuste en vivo (Fase 23): escala una stat de TODOS los enemigos vivos por
## 'factor'. Así los sliders de HP/daño/velocidad tienen efecto inmediato (no solo en el
## proximo spawn). field: "hp" | "damage" | "speed".
func debug_scale_active(field: String, factor: float) -> void:
	if factor <= 0.0:
		return
	for e in _active:
		if not is_instance_valid(e):
			continue
		match field:
			"hp":
				e.hp *= factor
				e._max_hp *= factor
			"damage":
				e.contact_damage *= factor
			"speed":
				e.speed *= factor
