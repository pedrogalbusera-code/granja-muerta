## Pickup: gema de XP u oro. Se atrae al jugador (imán) según su Rango de
## recolección, y aplica Ganancia de XP % al recolectar.
extends Area2D

enum Kind { XP, GOLD }

const COLLECT_DIST := 16.0
const XP_COLOR := Color(0.35, 0.8, 1.0)
const GOLD_COLOR := Color(1.0, 0.85, 0.15)

var kind: Kind = Kind.XP
var value: int = 1

var _magnet: bool = false
var _spawn_vel: Vector2 = Vector2.ZERO
var _pulse_t: float = 0.0       # fase del brillito/bob (aleatoria por gema)
var _shadow: Sprite2D = null

@onready var _gfx: Node2D = $Gfx    # forma dibujada en código (Fase 13)

func setup(k: Kind, v: int, scatter: Vector2 = Vector2.ZERO) -> void:
	kind = k
	value = v
	_gfx.set_shape(1 if k == Kind.GOLD else 0)   # 1=GOLD, 0=XP (DropGfx.Shape)
	_pulse_t = randf() * TAU
	if _shadow == null:
		_shadow = Fx.add_shadow(self, 14.0, 3.0, 0.7)
	_spawn_vel = scatter
	add_to_group("pickup")          # para el vacuum de fin de ronda
	if k == Kind.GOLD:
		add_to_group("gold_drop")   # el Cuervo los busca

## Recolección forzada (vacuum al terminar la ronda) — evita acumulación.
func force_collect() -> void:
	if is_instance_valid(GameState.player) and not GameState.run_over:
		_collect()
	else:
		queue_free()

func _process(delta: float) -> void:
	var player := GameState.player
	if player == null:
		return

	# Brillito/parpadeo barato (sin redraw): un hover + pulse leve de la forma.
	_pulse_t += delta * 4.0
	var ps := 1.0 + 0.09 * sin(_pulse_t)
	_gfx.scale = Vector2(ps, ps)
	_gfx.position.y = -1.6 * (0.5 + 0.5 * sin(_pulse_t))

	if _spawn_vel.length() > 5.0:
		global_position += _spawn_vel * delta
		_spawn_vel = _spawn_vel.lerp(Vector2.ZERO, delta * 6.0)

	var to_p := player.global_position - global_position
	var dist := to_p.length()
	var range: float = player.stats.pickup_range_px()

	if _magnet or dist < range or player.always_magnet:   # Bujía: imán permanente
		_magnet = true
		# El tiron es mas fuerte cuanto MAS CERCA esta el drop, con piso y techo.
		# El piso (260) es imprescindible: sin el, un drop magnetizado que quedo LEJOS
		# (dist > range+130) daba pull NEGATIVO y el iman se volvia un EMPUJADOR — se
		# alejaba, dist crecia, pull se hacia mas negativo: runaway exponencial hasta
		# desbordar el float (dist=inf -> pull=-inf -> normalized()*(-inf) = NaN). El
		# drop quedaba en NaN, imposible de recolectar (dist=NaN nunca es < COLLECT_DIST)
		# y escupiendo "Vector2 cannot be normalized" cada frame para siempre.
		# Se llega ahi porque _magnet es pegajoso y la Bujia (always_magnet) mete en esta
		# rama a TODOS los drops sin mirar la distancia. Ver tools/nan_repro.gd.
		var pull: float = clampf(260.0 + (range - dist) * 2.0, 260.0, 650.0)
		global_position += to_p.normalized() * pull * delta

	if dist < COLLECT_DIST:
		_collect()

func _collect() -> void:
	if kind == Kind.XP:
		var bonus: float = 1.0 + GameState.player.stats.get_stat("xp_bonus") / 100.0
		GameState.add_xp(maxi(1, int(round(value * bonus))))
		Audio.play_event("xp", global_position)
	else:
		GameState.add_gold(value)
		Audio.play_event("coin", global_position)
	queue_free()
