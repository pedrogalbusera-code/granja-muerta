## Obstacle: obstáculo del patio (tractor, fardo, pozo). Bloquea al jugador
## (StaticBody), a los proyectiles y a los enemigos (vía GameState.obstacles).
extends StaticBody2D

const KIND_COLOR := {
	"tractor": Color(0.55, 0.3, 0.2),
	"fardo": Color(0.75, 0.65, 0.3),
	"pozo": Color(0.2, 0.28, 0.35),
}

var block_radius: float = 40.0

@onready var body: Polygon2D = $Body
@onready var shape: CollisionShape2D = $CollisionShape2D

func setup(kind: String, radius: float) -> void:
	block_radius = radius
	body.color = KIND_COLOR.get(kind, Color(0.5, 0.4, 0.3))
	body.polygon = _circle(radius)
	var circ := CircleShape2D.new()   # única por instancia
	circ.radius = radius
	shape.shape = circ
	GameState.obstacles.append({ "pos": global_position, "radius": block_radius })

func _ready() -> void:
	add_to_group("obstacle")

func _circle(radius: float) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return PackedVector2Array(pts)
