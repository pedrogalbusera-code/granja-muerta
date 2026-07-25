## Stats: sistema central de estadísticas en runtime.
## valor final = base (del personaje) + modificadores (items/mejoras/equipo).
## Todo el gameplay (daño, velocidad, HP, imán, etc.) lee de acá.
class_name Stats
extends RefCounted

# Bases sobre las que actúan las stats porcentuales.
const BASE_MOVE_SPEED := 230.0
const BASE_PICKUP_RANGE := 90.0

var _base: Dictionary = {}          # stat_id -> float (personaje + mejoras permanentes)
var _modifiers: Array = []          # [{ "id": String, "values": Dictionary }] equipo temporal
var _total: Dictionary = {}
var _dirty: bool = true

func set_base(values: Dictionary) -> void:
	_base = values.duplicate(true)
	_dirty = true

## Sube permanentemente una stat base (mejoras de nivel / compras de tienda).
func add_flat(stat: String, amount: float) -> void:
	_base[stat] = float(_base.get(stat, 0.0)) + amount
	_dirty = true

## Aplica un paquete de stats de una vez: { "damage_percent": 3, "move_speed": -2 }.
func grant(values: Dictionary) -> void:
	for k in values:
		add_flat(k, float(values[k]))

## Modificadores con id (equipo / vestimenta de Fase 3): se pueden quitar.
func add_modifier(id: String, values: Dictionary) -> void:
	_modifiers.append({ "id": id, "values": values })
	_dirty = true

func remove_modifier(id: String) -> void:
	for i in range(_modifiers.size() - 1, -1, -1):
		if _modifiers[i]["id"] == id:
			_modifiers.remove_at(i)
	_dirty = true

func get_stat(stat: String) -> float:
	if _dirty:
		_recalc()
	return float(_total.get(stat, 0.0))

func all_totals() -> Dictionary:
	if _dirty:
		_recalc()
	return _total

func _recalc() -> void:
	_total = _base.duplicate()
	for m in _modifiers:
		var values: Dictionary = m["values"]
		for stat in values:
			_total[stat] = float(_total.get(stat, 0.0)) + float(values[stat])
	_dirty = false

# --- Valores derivados / interpretados ---

func move_speed_px() -> float:
	return BASE_MOVE_SPEED * (1.0 + get_stat("move_speed") / 100.0)

func pickup_range_px() -> float:
	return BASE_PICKUP_RANGE * (1.0 + get_stat("pickup_range") / 100.0)

## Armadura con rendimiento decreciente: fracción de daño reducida (0..1).
## 30 de armadura ≈ 50% de reducción; nunca llega a 100%.
func armor_reduction() -> float:
	var a := get_stat("armor")
	if a <= 0.0:
		return 0.0
	return a / (a + 30.0)

## Esquiva con rendimiento decreciente y tope 60%.
func dodge_chance() -> float:
	var d := get_stat("dodge")
	if d <= 0.0:
		return 0.0
	return minf(0.60, 0.60 * d / (d + 50.0))

func crit_multiplier() -> float:
	return 1.0 + get_stat("crit_damage") / 100.0

## Chance de crítico EFECTIVA (0..1) con rendimiento decreciente (Fase 21.B).
## La chance CRUDA (crit_chance de stats + `extra` de armas: high_crit, Karambit) se
## comprime con eff = ceiling·raw/(raw+scale). Así stackear crítico rinde cada vez
## menos: la chance es un objetivo de build (techo ~35-40%), no algo que se junta solo.
## Antes era lineal sin tope y un build llegaba a 50%+ en r9 y >100% al final.
func crit_chance_effective(extra: float = 0.0) -> float:
	var raw := get_stat("crit_chance") + extra
	if raw <= 0.0:
		return 0.0
	var ceiling: float = float(GameData.run_config.get("crit_softcap_ceiling", 0.0))
	var scale: float = float(GameData.run_config.get("crit_softcap_scale", 0.0))
	if ceiling <= 0.0 or scale <= 0.0:
		return clampf(raw / 100.0, 0.0, 1.0)   # sin soft-cap configurado: lineal (compat)
	var eff: float = ceiling * raw / (raw + scale)
	return clampf(eff / 100.0, 0.0, 1.0)
