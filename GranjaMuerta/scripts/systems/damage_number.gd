## DamageNumber: texto flotante de daño que sube y se desvanece.
extends Node2D

var _velocity: Vector2 = Vector2(0, -60)
var _life: float = 0.6
var _age: float = 0.0

@onready var label: Label = $Label

func _ready() -> void:
	# Números de daño: Alegreya Sans Bold + contorno de tinta grueso (se leen sobre
	# cualquier fondo — piso dorado de día, negro de noche). Coherente con el entintado.
	Fonts.as_damage(label, 5)

func setup(amount: float, is_crit: bool) -> void:
	label.text = str(int(round(amount)))
	if is_crit:
		label.text += "!"
		label.modulate = Color(1.0, 0.85, 0.2)
		scale = Vector2(1.4, 1.4)
		_velocity = Vector2(0, -85)
	else:
		label.modulate = Color.WHITE

## Daño RECIBIDO por el jugador: rojo, con "-", sube un poco más despacio.
func setup_player(amount: float, is_dot: bool) -> void:
	var shown: int = maxi(1, int(round(amount)))
	label.text = "-%d" % shown
	# Siempre rojo (el DoT usa un rojo un toque anaranjado para distinguirlo sutil).
	label.modulate = Color(1.0, 0.28, 0.24) if not is_dot else Color(1.0, 0.5, 0.2)
	z_index = 60
	_velocity = Vector2(randf_range(-14, 14), -52)
	_life = 0.7

## Curación recibida por el jugador: verde, con "+".
func setup_player_heal(amount: float) -> void:
	var shown: int = maxi(1, int(round(amount)))
	label.text = "+%d" % shown
	label.modulate = Color(0.4, 1.0, 0.45)
	z_index = 60
	_velocity = Vector2(randf_range(-12, 12), -48)
	_life = 0.7

func _process(delta: float) -> void:
	_age += delta
	global_position += _velocity * delta
	_velocity.y += 40.0 * delta   # desacelera la subida
	modulate.a = 1.0 - (_age / _life)
	if _age >= _life:
		queue_free()
