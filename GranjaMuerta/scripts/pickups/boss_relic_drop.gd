## BossRelicDrop: la Reliquia que suelta un jefe al morir. Queda en el piso,
## brilla, y al pisarla otorga el artefacto de reliquia (único por run).
extends Area2D

const COLLECT_DIST := 34.0
const RELIC_COLOR := Color(1.0, 0.82, 0.3)

var relic_def: Dictionary = {}
var _pulse: float = 0.0

@onready var body: Polygon2D = $Body
@onready var gem: Polygon2D = $Gem

func setup(boss_id: String) -> void:
	relic_def = GameData.boss_relics.get(boss_id, {})
	body.color = RELIC_COLOR

func _process(delta: float) -> void:
	var p := GameState.player
	if p == null or GameState.run_over:
		return
	_pulse += delta * 5.0
	gem.scale = Vector2.ONE * (1.0 + 0.25 * sin(_pulse))
	body.rotation += delta * 1.5
	# Imán suave hacia el jugador (que no se pierda con la horda encima).
	var to_p: Vector2 = p.global_position - global_position
	var dist := to_p.length()
	if dist < 200.0:
		global_position += to_p.normalized() * 140.0 * delta
	if dist < COLLECT_DIST:
		if not relic_def.is_empty() and not Artifacts.owns(str(relic_def.get("id", ""))):
			Artifacts.add(relic_def)
			EventBus.boss_relic_collected.emit(str(relic_def.get("name", "Reliquia")))
			# Popup rico igual que los drops de élite: foto (si hay) + qué suma.
			var eff: Dictionary = relic_def.get("effect", {}).get("stats", {})
			var detail := GameData.describe_stats(eff).replace("\n", " · ")
			var extra: Dictionary = relic_def.get("extra_stats", {})
			if not extra.is_empty():
				detail += (" · " if detail != "" else "") + GameData.describe_stats(extra).replace("\n", " · ")
			EventBus.pickup_notice.emit("★ %s" % relic_def.get("name", "Reliquia"),
				GameData.artifact_icon(str(relic_def.get("id", ""))), detail)
		queue_free()
