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
		# Tarjeta rica (F19): imagen (o emblema del rango) + qué hace + costo + humor.
		var lines := GameData.pickup_lines(d)
		EventBus.pickup_notice.emit({
			"title": "%s (%s)" % [d.get("name", "?"), GameData.rank_name(rank)],
			"icon": GameData.item_icon(piece_id, "clothing"),   # null hasta que haya arte
			"effect": lines["effect"],
			"cost": lines["cost"],
			"flavor": GameData.item_desc("clothing", piece_id),
			"accent": GameData.rank_color(rank),
		})
		queue_free()
