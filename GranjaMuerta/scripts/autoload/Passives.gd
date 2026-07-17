## Passives: aplica la pasiva del personaje actual con hooks a eventos.
## farm_nohit (Granjero) y crit_per_weapon (Policía) son data-driven; las
## especiales (Hijo/Vaca) las maneja el propio Player.
extends Node

var _passive: Dictionary = {}
var _hit_this_wave: bool = false
var _round_kills: int = 0          # Carnicero: kills de la ronda

func _ready() -> void:
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_ended.connect(_on_wave_ended)
	EventBus.player_hit.connect(_on_player_hit)
	EventBus.synergies_changed.connect(_on_synergies_changed)
	EventBus.level_up.connect(_on_level_up)
	EventBus.enemy_died.connect(_on_enemy_died)

## La llama el Player al aplicar el personaje (una vez por run).
func setup(char_def: Dictionary) -> void:
	_passive = char_def.get("passive", {})
	_hit_this_wave = false
	_round_kills = 0
	_apply_crit_per_weapon()

func _on_wave_started(_n: int, _t: int) -> void:
	_hit_this_wave = false
	# Carnicero: el robo de vida se resetea por ronda.
	if _type() == "bloodlust":
		_round_kills = 0
		_apply_bloodlust()

func _on_player_hit(_amount: float) -> void:
	_hit_this_wave = true

func _on_wave_ended(_wave: int) -> void:
	if _type() == "farm_nohit" and not _hit_this_wave:
		if GameState.player != null:
			GameState.player.grant_stats(_passive.get("stats", {}))
	elif _type() == "home_cooking" and GameState.player != null:
		# Mujer: comida casera de la tienda (se cura).
		GameState.player.heal(GameState.player.max_hp * float(_passive.get("heal_pct", 0.3)))

func _on_level_up(_lvl: int) -> void:
	# Científico: 25% de una mejora extra aleatoria (buena o levemente mala).
	if _type() == "mad_science" and GameState.player != null and randf() < float(_passive.get("chance", 0.25)):
		var pool := GameData.level_upgrades
		if not pool.is_empty():
			var extra: Dictionary = pool[randi() % pool.size()]
			GameState.player.grant_stats(extra.get("stats", {}))

func _on_enemy_died(_pos: Vector2, _xp: int, _gold: int) -> void:
	if _type() == "bloodlust":
		_round_kills += 1
		if _round_kills % int(_passive.get("per_kills", 10)) == 0:
			_apply_bloodlust()

func _apply_bloodlust() -> void:
	var p := GameState.player
	if p == null:
		return
	var stacks := int(_round_kills / int(_passive.get("per_kills", 10)))
	p.stats.remove_modifier("passive_bloodlust")
	p.stats.add_modifier("passive_bloodlust", { "life_steal": float(_passive.get("life_steal", 1)) * stacks })

func _type() -> String:
	return str(_passive.get("type", ""))

func _on_synergies_changed(_active: Array) -> void:
	_apply_crit_per_weapon()

## Policía: +per% crítico por cada arma cuyas categorías incluyan LEY o PRECISO.
func _apply_crit_per_weapon() -> void:
	if str(_passive.get("type", "")) != "crit_per_weapon":
		return
	var p := GameState.player
	if p == null:
		return
	var cats: Array = _passive.get("categories", [])
	var count := 0
	for w in p.weapons:
		for c in w.categories():
			if c in cats:
				count += 1
				break
	p.stats.remove_modifier("passive_crit")
	p.stats.add_modifier("passive_crit", { "crit_chance": float(_passive.get("per", 1)) * count })
