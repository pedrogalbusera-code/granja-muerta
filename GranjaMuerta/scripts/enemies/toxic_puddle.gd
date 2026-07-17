## ToxicPuddle: charco de veneno en el piso (Hinchado al morir, élite Tóxico).
## Daña al jugador que esté dentro, en ticks. Se desvanece solo.
extends Node2D

const TICK := 0.5

var _radius: float = 70.0
var _dps: float = 10.0
var _life: float = 2.0
var _tick_accum: float = 0.0

@onready var body: Polygon2D = $Body

func setup(radius: float, dps: float, duration: float) -> void:
	_radius = radius
	_dps = dps
	_life = duration
	body.polygon = _circle(radius)

func _process(delta: float) -> void:
	_life -= delta
	modulate.a = clampf(_life, 0.0, 1.0)
	var p := GameState.player
	if p != null and not GameState.run_over:
		_tick_accum += delta
		if _tick_accum >= TICK:
			_tick_accum -= TICK
			if p.global_position.distance_to(global_position) <= _radius:
				p.take_damage(_dps * TICK)
	if _life <= 0.0:
		queue_free()

func _circle(radius: float) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return PackedVector2Array(pts)
