## Events: eventos de ronda data-driven, activos según dificultad. Solo UN evento
## a la vez (nunca se pisan) y todo su estado se limpia al terminar la ronda.
extends Node

const EVERY_BY_DIFF := { 4: 5, 5: 3, 6: 2 }   # cada cuántas rondas (dif 3 = 1 por run)

var active: Dictionary = {}
var _last_event_wave: int = -99
var _diff3_used: bool = false

func _ready() -> void:
	EventBus.run_started.connect(_reset)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_ended.connect(_on_wave_ended)

func _reset() -> void:
	active = {}
	_last_event_wave = -99
	_diff3_used = false

func _on_wave_started(n: int, _total: int) -> void:
	active = {}
	var diff: int = GameState.difficulty
	# Sin eventos en rondas de boss.
	if not GameData.boss_for_wave(n).is_empty():
		return
	if not _should_trigger(diff, n):
		return
	var pool: Array = GameData.events.filter(func(e): return int(e.get("from_diff", 3)) <= diff)
	if pool.is_empty():
		return
	active = (pool[randi() % pool.size()] as Dictionary).duplicate(true)
	_last_event_wave = n
	if diff == 3:
		_diff3_used = true
	if str(active.get("type", "")) == "estampida":
		active["_side"] = randi() % 4
	# Efecto de stats al jugador (Apagón: +Suerte) mientras dura el evento.
	if active.has("player_stats") and GameState.player != null:
		GameState.player.stats.add_modifier("event", active["player_stats"])
		GameState.player.on_stats_changed()
	EventBus.event_started.emit(str(active.get("name", "Evento")))

func _on_wave_ended(_n: int) -> void:
	if not active.is_empty():
		if GameState.player != null:
			GameState.player.stats.remove_modifier("event")   # limpia el estado del evento
			GameState.player.on_stats_changed()
		active = {}
		EventBus.event_ended.emit()

func _should_trigger(diff: int, n: int) -> bool:
	if diff < 3:
		return false
	if diff == 3:
		# 1 evento suave por run.
		return not _diff3_used and n >= 3 and randf() < 0.2
	var every: int = int(EVERY_BY_DIFF.get(diff, 5))
	return n - _last_event_wave >= every

# ---------- Accesores (los leen WaveManager y Player) ----------

func enemy_speed_mult() -> float:
	return float(active.get("enemy_speed_mult", 1.0))

func gold_mult() -> float:
	return float(active.get("gold_mult", 1.0))

func player_speed_mult() -> float:
	return float(active.get("player_speed_mult", 1.0))

## Lado fijo de spawn durante Estampida (0-3), o -1 si no aplica.
func spawn_side() -> int:
	if str(active.get("type", "")) == "estampida":
		return int(active.get("_side", -1))
	return -1
