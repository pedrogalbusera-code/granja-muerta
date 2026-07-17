## ActorGfx (Fase 13): silueta de personaje DIBUJADA EN CÓDIGO (sin arte nuevo),
## al estilo de los sprites pintados: contorno oscuro grueso + relleno cálido.
## Es el placeholder digno del jugador (y de los 13 personajes: misma silueta,
## color distintivo). Técnica del contorno: se dibujan las mismas primitivas dos
## veces — primero DILATADAS y oscuras (se fusionan en un solo contorno), después
## el relleno encima. Así no quedan líneas internas donde las formas se solapan.
extends Node2D

const OUTLINE := Color(0.12, 0.09, 0.07)
const OUTLINE_EXPAND := 2.8          # grosor del contorno (px)

# Silueta de granjero (coords locales; pies en +y, sombrero en -y).
const BODY_C := Vector2(0, 3)
const BODY_HW := 10.0
const BODY_TOP := -8.0
const BODY_BOT := 16.0
const HEAD_C := Vector2(0, -10)
const HEAD_R := 7.5
const BRIM_C := Vector2(0, -15)
const BRIM_RX := 15.0
const BRIM_RY := 4.6
const CROWN_C := Vector2(0, -19)
const CROWN_R := 6.0

var fill_color := Color(0.85, 0.62, 0.34)
var _flash := 0.0                    # 0..1: 1 = blanco (golpe)


func set_fill(c: Color) -> void:
	fill_color = c
	queue_redraw()

func set_flash(on: bool) -> void:
	var v := 1.0 if on else 0.0
	if v != _flash:
		_flash = v
		queue_redraw()

func _ellipse(c: Vector2, rx: float, ry: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _capsule(c: Vector2, hw: float, top: float, bot: float) -> PackedVector2Array:
	# Rectángulo redondeado vertical (hombros->pies), esquinas de radio hw.
	var pts := PackedVector2Array()
	var steps := 6
	# arco superior (izq->der)
	for i in range(steps + 1):
		var a := PI + PI * i / steps
		pts.append(c + Vector2(cos(a) * hw, top + hw + sin(a) * hw))
	# arco inferior (der->izq)
	for i in range(steps + 1):
		var a := PI * i / steps
		pts.append(c + Vector2(cos(a) * hw, bot - hw + sin(a) * hw))
	return pts

func _shapes(expand: float) -> Array:
	# Devuelve las 4 primitivas (dilatadas por `expand`) en orden de dibujo.
	var e := expand
	return [
		_capsule(BODY_C, BODY_HW + e, BODY_TOP - e, BODY_BOT + e),
		_ellipse(HEAD_C, HEAD_R + e, HEAD_R + e),
		_ellipse(CROWN_C, CROWN_R + e, CROWN_R + e),
		_ellipse(BRIM_C, BRIM_RX + e, BRIM_RY + e),
	]

func _draw() -> void:
	# Pase 1: contorno (formas dilatadas y oscuras -> se fusionan).
	for poly in _shapes(OUTLINE_EXPAND):
		draw_colored_polygon(poly, OUTLINE)
	# Pase 2: relleno. La cara/cuerpo en el color del personaje; el sombrero un
	# tono más oscuro del mismo para dar volumen sin arte.
	var fc := fill_color.lerp(Color.WHITE, _flash)
	var hat := fill_color.darkened(0.42).lerp(Color.WHITE, _flash)
	draw_colored_polygon(_capsule(BODY_C, BODY_HW, BODY_TOP, BODY_BOT), fc)
	draw_colored_polygon(_ellipse(HEAD_C, HEAD_R, HEAD_R), fc.lerp(Color(1,0.9,0.8), 0.15))
	draw_colored_polygon(_ellipse(CROWN_C, CROWN_R, CROWN_R), hat)
	draw_colored_polygon(_ellipse(BRIM_C, BRIM_RX, BRIM_RY), hat)
