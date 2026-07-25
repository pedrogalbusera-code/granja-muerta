## DropGfx (Fase 13): dibuja el drop en código, estilo tinta (contorno oscuro
## grueso + relleno). Reemplaza los rombos planos. Se dibuja UNA vez (queue_redraw
## al setear el tipo); el brillito/parpadeo lo hace el pickup con un pulse barato
## (sin redraw por frame — hay muchos gems en pantalla). Chicos, para no competir
## con los enemigos.
extends Node2D

enum Shape { XP, GOLD, HEART }

const OUTLINE := Color(0.12, 0.09, 0.07)

# Fase 20: sprite real por forma (drops.jpeg). Si falta el arte -> dibujo en código.
const ICON_NAME := { Shape.GOLD: "moneda", Shape.XP: "gema", Shape.HEART: "corazon" }
const ICON_SIZE := 20.0     # lado mayor del sprite en px de mundo (chico, no compite)

var shape: int = Shape.XP


func set_shape(s: int) -> void:
	shape = s
	queue_redraw()

func _circle(c: Vector2, r: float, col: Color, n: int = 20) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, col)

func _draw() -> void:
	# Sprite real si existe (Fase 20); si no, el dibujo en código de la Fase 13.
	var tex: Texture2D = GameData.drop_icon(ICON_NAME.get(shape, ""))
	if tex != null:
		var ts := tex.get_size()
		var sc: float = ICON_SIZE / maxf(ts.x, ts.y)
		var w := ts.x * sc; var h := ts.y * sc
		draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false)
		return
	match shape:
		Shape.GOLD:
			# Moneda: aro oscuro + oro + rim interno + glint.
			_circle(Vector2.ZERO, 8.2, OUTLINE)
			_circle(Vector2.ZERO, 6.5, Color(0.93, 0.72, 0.18))
			_circle(Vector2.ZERO, 4.6, Color(1.0, 0.86, 0.34))
			_circle(Vector2(-2.0, -2.2), 1.6, Color(1.0, 0.97, 0.8))   # brillo
		Shape.HEART:
			# Corazón simple (dos lóbulos + punta). Listo por si suman drops de vida.
			var r := 3.6
			_heart(OUTLINE, 1.7)
			_heart(Color(0.86, 0.24, 0.28), 0.0)
			_circle(Vector2(-2.2, -3.0), 1.1, Color(1.0, 0.8, 0.82))
			r = r
		_:
			# XP: rombo chico VERDE con contorno (antes era azul).
			var d := PackedVector2Array([Vector2(0, -7), Vector2(5.4, 0), Vector2(0, 7), Vector2(-5.4, 0)])
			draw_colored_polygon(_expand_diamond(d, 1.9), OUTLINE)
			draw_colored_polygon(d, Color(0.42, 0.82, 0.36))
			_circle(Vector2(-1.4, -1.8), 1.0, Color(0.85, 1.0, 0.8))

func _expand_diamond(d: PackedVector2Array, e: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in d:
		out.append(p * (1.0 + e / p.length()))
	return out

func _heart(col: Color, e: float) -> void:
	var r := 3.6 + e
	_circle(Vector2(-3.0, -2.0), r, col)
	_circle(Vector2(3.0, -2.0), r, col)
	var tri := PackedVector2Array([Vector2(-6.0 - e, -1.0), Vector2(6.0 + e, -1.0), Vector2(0, 7.0 + e)])
	draw_colored_polygon(tri, col)
