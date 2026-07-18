## Meta: drops de recursos de meta-progresión durante la run, contadores de
## desafíos y desbloqueos de personajes. Guarda al final de cada ronda y al morir.
extends Node

# Recursos ganados en la run actual (para el resumen final).
var run_gained: Dictionary = { "materiales": 0, "semillas": 0, "reliquias": 0 }
var newly_unlocked: Array = []       # personajes desbloqueados esta run

var _semillas_accum: float = 0.0     # semillas de élites (fraccional); se depositan enteras
var _elite_crit_kills: int = 0

## Parámetros de economía meta (F18, en datos: run_config.meta_economy).
func _eco() -> Dictionary:
	return GameData.run_config.get("meta_economy", {})

func _ready() -> void:
	EventBus.run_started.connect(_on_run_started)
	EventBus.wave_ended.connect(_on_wave_ended)
	EventBus.elite_died.connect(_on_elite_died)
	EventBus.run_won.connect(_on_run_won)
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_up.connect(_on_level_up)
	EventBus.enemy_died.connect(_on_enemy_died)

func _on_run_started() -> void:
	run_gained = { "materiales": 0, "semillas": 0, "reliquias": 0 }
	newly_unlocked.clear()
	_semillas_accum = 0.0
	_elite_crit_kills = 0
	SaveManager.data["stats"]["runs"] = int(SaveManager.data["stats"].get("runs", 0)) + 1

func _award(kind: String, amount: int) -> void:
	SaveManager.add_resource(kind, amount)
	run_gained[kind] = int(run_gained.get(kind, 0)) + amount

func _on_wave_ended(wave: int) -> void:
	# F18: materiales por ronda superada, curva suave desde datos. Apuesta "Doble o nada".
	var eco := _eco()
	var per := float(eco.get("mat_per_wave_base", 1.0)) + float(eco.get("mat_per_wave_slope", 0.09)) * (wave - 1)
	var mats := int(round(per * (1.0 + GameState.apuesta_value("mat_mult"))))
	_award("materiales", maxi(0, mats))
	_deposit_semillas()                           # deposita la parte entera acumulada
	SaveManager.save_game()                       # guardado al final de cada ronda

func _on_elite_died(_pos: Vector2, by_crit: bool) -> void:
	# F18: semillas por élite FRACCIONAL (se acumulan; ~3/run ganada). Apuesta "La yeta".
	_semillas_accum += float(_eco().get("semillas_per_elite", 0.23)) + float(GameState.apuesta_value("semilla_bonus"))
	if by_crit:
		_elite_crit_kills += 1
		if _elite_crit_kills >= 3:
			_try_unlock("policia")

func _on_run_won() -> void:
	# F18: reliquias por victoria (x2 la PRIMERA vez, ver CASA.md) + apuesta "El patrón mira".
	# El bonus de primera victoria se calcula ANTES de incrementar wins.
	var eco := _eco()
	var first_win: bool = int(SaveManager.data["stats"].get("wins", 0)) == 0
	var rel := int(eco.get("reliquias_per_win", 1)) + int(GameState.apuesta_value("reliquia_bonus"))
	if first_win:
		rel += int(eco.get("reliquias_first_win_bonus", 1))
	_award("reliquias", rel)
	_deposit_semillas()
	SaveManager.data["stats"]["wins"] = int(SaveManager.data["stats"].get("wins", 0)) + 1
	SaveManager.unlock_difficulty(GameState.character_id, GameState.difficulty + 1)
	if GameState.character_id == "granjero":
		SaveManager.set_challenge("farmer_win", 1)
		_try_unlock("hijo")
	if not GameState.used_melee:                    # Militar: ganar solo con armas a distancia
		SaveManager.set_challenge("ranged_win", 1)
		_try_unlock("militar")
	if not GameState.used_firearm:                  # Hippie: ganar sin armas de fuego
		SaveManager.set_challenge("no_firearm_win", 1)
		_try_unlock("hippie")
	_check_illness_unlock()
	SaveManager.save_game()

func _on_player_died() -> void:
	SaveManager.add_challenge("deaths", 1)
	SaveManager.data["stats"]["deaths"] = int(SaveManager.data["stats"].get("deaths", 0)) + 1
	if SaveManager.challenge("deaths") >= 15:
		_try_unlock("vaca")
	_check_illness_unlock()
	_deposit_semillas()
	SaveManager.save_game()

func _on_level_up(_lvl: int) -> void:
	# Científico: llegar a nivel 20 en una run.
	if GameState.level >= 20:
		SaveManager.set_challenge("reach_level_20", 1)
		_try_unlock("cientifico")

func _on_enemy_died(_pos: Vector2, _xp: int, _gold: int) -> void:
	# Carnicero: 500 kills melee acumulativos.
	if GameState.player != null and GameState.player.has_melee_weapon():
		SaveManager.add_challenge("melee_kills", 1)
		if SaveManager.challenge("melee_kills") >= 500:
			_try_unlock("carnicero")

func _check_illness_unlock() -> void:
	# Vagabundo: terminar una run con 10+ de Enfermedad.
	if GameState.player != null and GameState.player.stats.get_stat("illness") >= 10.0:
		SaveManager.set_challenge("illness_10", 1)
		_try_unlock("vagabundo")

## Deposita la parte ENTERA de las semillas acumuladas; guarda el resto fraccional.
func _deposit_semillas() -> void:
	var whole := int(floor(_semillas_accum))
	if whole > 0:
		_award("semillas", whole)
		_semillas_accum -= float(whole)

func _try_unlock(id: String) -> void:
	if SaveManager.unlock_character(id):
		newly_unlocked.append(id)
