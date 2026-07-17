## Projectile: bala/objeto lanzado. Soporta perforación (pierce) y boomerang
## (vuela hasta el rango y vuelve al dueño). El daño ya viene calculado.
extends Area2D

var _dir: Vector2 = Vector2.ZERO
var _speed: float = 520.0
var _damage: float = 10.0
var _knockback: float = 0.0
var _is_crit: bool = false
var _pierce: int = 0            # enemigos extra que atraviesa (0 = 1 golpe)
var _boomerang: bool = false
var _range: float = 600.0
var _owner: Node2D = null
var _armor_pierce: bool = false

var _life: float = 3.0
var _traveled: float = 0.0
var _returning: bool = false
var _hit: Array = []

@onready var body: Polygon2D = $Body

func setup(cfg: Dictionary) -> void:
	_dir = cfg.get("dir", Vector2.RIGHT)
	_speed = float(cfg.get("speed", 520.0))
	_damage = float(cfg.get("damage", 10.0))
	_knockback = float(cfg.get("knockback", 0.0))
	_is_crit = bool(cfg.get("crit", false))
	_pierce = int(cfg.get("pierce", 0))
	_boomerang = bool(cfg.get("boomerang", false))
	_range = float(cfg.get("range", 600.0))
	_owner = cfg.get("owner", null)
	_armor_pierce = bool(cfg.get("pierce_armor", false))
	rotation = _dir.angle()
	body.color = cfg.get("color", Color(1, 0.9, 0.3))
	if _is_crit:
		scale = Vector2(1.5, 1.5)

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

func _on_body_entered(b: Node) -> void:
	if b.is_in_group("obstacle"):   # los obstáculos frenan los disparos
		queue_free()

func _process(delta: float) -> void:
	var step := _speed * delta
	global_position += _dir * step
	_traveled += step
	_life -= delta

	if _boomerang:
		if not _returning and _traveled >= _range:
			_returning = true
			_hit.clear()   # puede volver a golpear en la vuelta
		if _returning and is_instance_valid(_owner):
			_dir = (_owner.global_position - global_position).normalized()
			if global_position.distance_to(_owner.global_position) < 20.0:
				queue_free()
				return
	elif _traveled >= _range:
		queue_free()
		return

	if _life <= 0.0:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if not area.has_method("take_damage"):
		return
	if area in _hit:
		return
	_hit.append(area)
	# Solo los proyectiles NO perforantes son resistidos por el Chancho blindado.
	# pierce_armor (P90) ignora esa resistencia siempre.
	var resistible := _pierce <= 0 and not _boomerang and not _armor_pierce
	area.take_damage(_damage, _dir, _knockback, _is_crit, resistible)
	if not _boomerang:
		if _pierce <= 0:
			queue_free()
		else:
			_pierce -= 1
