## ClothingDrop: pieza de vestimenta soltada por un élite. Queda en el piso
## (sin imán) hasta que el jugador la pisa; ahí se equipa (o fusiona).
extends Area2D

const COLLECT_DIST := 26.0

var piece_id: String = ""
var rank: int = 2
var _pulse: float = 0.0

@onready var body: Polygon2D = $Body
@onready var gem: Polygon2D = $Gem

func setup(id: String, r: int) -> void:
	piece_id = id
	rank = r
	body.color = GameData.rank_color(r)

func _process(delta: float) -> void:
	var p := GameState.player
	if p == null:
		return
	_pulse += delta * 4.0
	gem.scale = Vector2.ONE * (1.0 + 0.15 * sin(_pulse))
	if global_position.distance_to(p.global_position) < COLLECT_DIST:
		p.equip_clothing(piece_id, rank)
		var d := GameData.clothing_def(piece_id)
		# Detalle: qué suma (stats) + categorías. La vestimenta aún no tiene arte -> icono null.
		var detail := GameData.describe_stats(d.get("stats", {})).replace("\n", " · ")
		var cats: Array = d.get("categories", [])
		if not cats.is_empty():
			detail += "\n" + ", ".join(cats)
		EventBus.pickup_notice.emit("%s (%s)" % [d.get("name", "?"), GameData.rank_name(rank)],
			GameData.item_icon(piece_id, "clothing"), detail)
		queue_free()
