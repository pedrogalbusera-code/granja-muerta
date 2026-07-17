## Artifacts: administra los artefactos comprados y aplica sus efectos.
## Tipos: stat, round_heal/round_gold/round_stack (por ronda), streak/on_kill/
## block_hit/revive (condicionales), item_mod (potencia otro item), structure [E].
extends Node

var owned: Array = []                 # defs de artefactos
var _dynamic: Dictionary = {}         # id -> stacks (round_stack/streak/on_kill)
var _block_cd: Dictionary = {}        # id -> cooldown restante
var _revive_available: bool = false
var _revive_pct: float = 0.0
var _revive_used: bool = false

func _ready() -> void:
	EventBus.run_started.connect(_reset)
	EventBus.wave_started.connect(_on_round_start)
	EventBus.player_hit.connect(_on_player_hit)
	EventBus.elite_died.connect(_on_elite_died)

func _reset() -> void:
	owned.clear()
	_dynamic.clear()
	_block_cd.clear()
	_revive_available = false
	_revive_used = false
	_revive_pct = 0.0

func owns(id: String) -> bool:
	for d in owned:
		if d.get("id", "") == id:
			return true
	return false

func add(def: Dictionary) -> void:
	owned.append(def)
	SaveManager.discover("artifacts", str(def.get("id", "")))
	var p := GameState.player
	p.add_item_categories(def.get("categories", []))   # cuenta a sinergias
	var e: Dictionary = def.get("effect", {})
	var id: String = def.get("id", "")
	match str(e.get("type", "")):
		"stat":
			p.stats.add_modifier("art_" + id, e.get("stats", {}))
		"structure":
			Structures.add_structure(e)
		"item_mod":
			_recompute_item_mods()
		"round_stack", "streak", "on_kill":
			_dynamic[id] = 0
			_apply_dynamic(def)
		"block_hit":
			_block_cd[id] = 0.0
		"revive":
			_revive_available = true
			_revive_pct = float(e.get("hp_pct", 0.3))
	if def.has("extra_stats"):
		p.stats.add_modifier("art_" + id + "_extra", def["extra_stats"])
	# Reliquias de jefe: banderas de comportamiento + estructura gratis.
	if def.has("player_flags"):
		p.apply_relic_flags(def["player_flags"])
	if def.has("grant_structure"):
		Structures.add_structure(def["grant_structure"])
	p.on_stats_changed()
	EventBus.artifacts_changed.emit()

func _recompute_item_mods() -> void:
	var p := GameState.player
	for def in owned:
		var e: Dictionary = def.get("effect", {})
		if str(e.get("type", "")) == "item_mod":
			var mod_id: String = "art_" + str(def.get("id", ""))
			if owns(str(e.get("target", ""))):
				p.stats.add_modifier(mod_id, e.get("stats", {}))
			else:
				p.stats.remove_modifier(mod_id)
	p.on_stats_changed()

func _apply_dynamic(def: Dictionary) -> void:
	var id: String = def.get("id", "")
	var stacks: int = int(_dynamic.get(id, 0))
	var base: Dictionary = def.get("effect", {}).get("stats", {})
	var scaled: Dictionary = {}
	for k in base:
		scaled[k] = float(base[k]) * stacks
	GameState.player.stats.add_modifier("art_" + id, scaled)
	GameState.player.on_stats_changed()

func _on_round_start(n: int, _total: int) -> void:
	var p := GameState.player
	for def in owned:
		var e: Dictionary = def.get("effect", {})
		var id: String = def.get("id", "")
		match str(e.get("type", "")):
			"round_stack", "streak":
				_dynamic[id] = mini(int(_dynamic.get(id, 0)) + 1, int(e.get("max", 1)))
				_apply_dynamic(def)
			"on_kill":
				if bool(e.get("reset_each_round", false)):
					_dynamic[id] = 0
					_apply_dynamic(def)
			"round_heal":
				if n % int(e.get("every", 1)) == 0:
					var amt = e.get("amount", 0)
					if typeof(amt) == TYPE_STRING and amt == "full":
						p.heal(p.max_hp)
					else:
						p.heal(float(amt))
			"round_gold":
				if n % int(e.get("every", 1)) == 0:
					GameState.add_gold(int(e.get("amount", 0)))

func _on_player_hit(_amount: float) -> void:
	for def in owned:
		if str(def.get("effect", {}).get("type", "")) == "streak":
			_dynamic[def.get("id", "")] = 0
			_apply_dynamic(def)

func _on_elite_died(_pos: Vector2, _by_crit: bool) -> void:
	for def in owned:
		var e: Dictionary = def.get("effect", {})
		if str(e.get("type", "")) == "on_kill" and bool(e.get("elite_only", false)):
			var id: String = def.get("id", "")
			_dynamic[id] = int(_dynamic.get(id, 0)) + 1
			_apply_dynamic(def)

func _process(delta: float) -> void:
	for id in _block_cd:
		if _block_cd[id] > 0.0:
			_block_cd[id] -= delta

func try_block() -> bool:
	for def in owned:
		if str(def.get("effect", {}).get("type", "")) == "block_hit":
			var id: String = def.get("id", "")
			if float(_block_cd.get(id, 0.0)) <= 0.0:
				_block_cd[id] = float(def.get("effect", {}).get("cooldown", 20.0))
				return true
	return false

func try_revive() -> float:
	if _revive_available and not _revive_used:
		_revive_used = true
		return _revive_pct
	return 0.0
