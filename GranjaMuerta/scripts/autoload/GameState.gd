## GameState: estado de la run actual + referencias globales de escena.
extends Node

# Referencias vivas (las setean Player y Arena al entrar en escena)
var player: Node2D = null
var world: Node2D = null
var obstacles: Array = []      # [{pos:Vector2, radius:float}] para colisión barata de enemigos

# Estado de la run
var gold: int = 0
var xp: int = 0
var level: int = 1
var xp_needed: int = 5
var current_wave: int = 0
var total_waves: int = 20
var difficulty: int = 1
var character_id: String = "granjero"
var apuestas: Array = []          # ids de apuestas del Sótano activas esta run

## Suma un parámetro (enemy_hp, gold_mult, etc.) de las apuestas activas.
func apuesta_value(key: String) -> float:
	var total := 0.0
	for a in GameData.sector_def("sotano").get("apuestas", []):
		if a["id"] in apuestas:
			total += float(a.get(key, 0.0))
	return total
var wave_time_left: float = 0.0
var run_over: bool = false
var legendary_offered: bool = false   # máx 1 artefacto legendario por run en tienda

# Resumen de la run (pantalla final)
var kills: int = 0
var total_gold_earned: int = 0
var used_melee: bool = false      # para el desafío del Militar (solo distancia)
var used_firearm: bool = false    # para el desafío del Hippie (sin armas de fuego)

func _ready() -> void:
	_ensure_input_actions()
	EventBus.enemy_died.connect(_on_enemy_died)
	# Modo captura/prueba: fija la dificultad al bootear directo en la arena.
	if OS.has_environment("GM_DIFF"):
		difficulty = clampi(int(OS.get_environment("GM_DIFF")), 1, 6)
	# GM_CHAR (Fase 25): elige el personaje para las capturas (default granjero).
	if OS.has_environment("GM_CHAR"):
		character_id = OS.get_environment("GM_CHAR")

func reset_run() -> void:
	gold = 0
	xp = 0
	level = 1
	xp_needed = 5
	current_wave = 0
	wave_time_left = 0.0
	run_over = false
	legendary_offered = false
	kills = 0
	total_gold_earned = 0
	used_melee = false
	used_firearm = false

func _on_enemy_died(_pos: Vector2, _xp: int, _gold: int) -> void:
	kills += 1

func add_gold(amount: int) -> void:
	gold += amount
	if amount > 0:
		total_gold_earned += amount
	EventBus.gold_changed.emit(gold)

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.gold_changed.emit(gold)
	return true

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = int(round(xp_needed * 1.35)) + 3
		EventBus.level_up.emit(level)
	EventBus.xp_changed.emit(xp, xp_needed, level)

## Ingreso pasivo de fin de ronda: Cosecha + interés compuesto suave sobre el oro.
func apply_harvest() -> void:
	if player == null:
		return
	var harvest: int = int(player.stats.get_stat("harvest"))
	var interest_rate: float = float(GameData.run_config.get("harvest_interest", 0.05))
	var interest: int = int(floor(gold * interest_rate))
	var income: int = harvest + interest
	if income > 0:
		add_gold(income)

## Crea move_up/down/left/right por código si no existen (WASD + flechas).
func _ensure_input_actions() -> void:
	var bindings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"toggle_build": [KEY_TAB],
		"toggle_fps": [KEY_F3],
		"pause": [KEY_ESCAPE],
	}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for keycode in bindings[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			InputMap.action_add_event(action, ev)
