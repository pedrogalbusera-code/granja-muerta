## EnemyProjectile: proyectil que dispara un enemigo (Escupidor). Daña al jugador.
extends Area2D

var _dir: Vector2 = Vector2.ZERO
var _speed: float = 300.0
var _damage: float = 8.0
var _life: float = 3.0

@onready var body: Polygon2D = $Body

func setup(dir: Vector2, speed: float, damage: float) -> void:
	_dir = dir
	_speed = speed
	_damage = damage
	rotation = dir.angle()

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	global_position += _dir * _speed * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()

func _on_body_entered(b: Node) -> void:
	if b == GameState.player:
		GameState.player.take_damage(_damage)
		queue_free()
