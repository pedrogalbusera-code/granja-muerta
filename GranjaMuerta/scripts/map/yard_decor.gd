## YardDecor (Fase 13): decoración sutil DENTRO del patio para que la arena no se
## vea vacía. Matas de pasto y piedritas dibujadas en código (estilo tinta, bajo
## contraste — nunca compiten con enemigos/drops, regla de MAPA.md). No bloquean
## el movimiento (puro dibujo, sin colisión). Aleatorias por run.
extends Node2D

const SPREAD := Vector2(1150, 660)   # un poco más allá del área jugable, hacia la cerca
const N_TUFTS := 64
const N_PEBBLES := 34
const INK := Color(0.16, 0.13, 0.09, 0.85)

var _tufts: Array = []     # {pos, scale, blades:[angles], col}
var _pebbles: Array = []   # {pos, rx, ry, col}


func _ready() -> void:
	z_index = -28    # sobre el piso/velo, bajo las sombras (-5) y entidades
	for i in N_TUFTS:
		var blades := []
		var n := randi_range(3, 5)
		for b in n:
			blades.append(randf_range(-0.5, 0.5))
		var g := randf_range(0.30, 0.46)
		_tufts.append({
			"pos": Vector2(randf_range(-SPREAD.x, SPREAD.x), randf_range(-SPREAD.y, SPREAD.y)),
			"scale": randf_range(0.8, 1.5), "blades": blades,
			"col": Color(g * 0.9, g, g * 0.45),   # verde oliva apagado
		})
	for i in N_PEBBLES:
		var v := randf_range(0.34, 0.5)
		_pebbles.append({
			"pos": Vector2(randf_range(-SPREAD.x, SPREAD.x), randf_range(-SPREAD.y, SPREAD.y)),
			"rx": randf_range(3.0, 6.0), "ry": randf_range(2.0, 3.5),
			"col": Color(v, v * 0.95, v * 0.85),
		})
	queue_redraw()

func _ellipse(c: Vector2, rx: float, ry: float, col: Color, n: int = 12) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _draw() -> void:
	for p in _pebbles:
		_ellipse(p["pos"], p["rx"] + 1.0, p["ry"] + 1.0, INK)          # contorno
		_ellipse(p["pos"], p["rx"], p["ry"], p["col"])
		_ellipse(p["pos"] - Vector2(p["rx"] * 0.3, p["ry"] * 0.4), p["rx"] * 0.4, p["ry"] * 0.4, p["col"].lightened(0.3))
	for t in _tufts:
		var base: Vector2 = t["pos"]
		var sc: float = t["scale"]
		# Cada mata: base oscura + hojas (triángulos finos) con contorno.
		for lean in t["blades"]:
			var tip := base + Vector2(lean, -1).normalized() * randf_range(7, 11) * sc
			var w := 1.6 * sc
			var perp := Vector2(1, 0) * w
			draw_colored_polygon(PackedVector2Array([base - perp, base + perp, tip]), t["col"])
		_ellipse(base, 3.0 * sc, 1.4 * sc, INK)   # matita base
