## ActorGfx: gráfico del personaje jugable.
##
## Fase 25: si el personaje tiene HOJA DE POSES recortada
## (assets/sprites/personaje_<id>_{idle,walk_a,walk_b,hurt}.png) muestra el SPRITE
## real con el shader unificador (contorno oscuro + flash + tint), igual que los
## enemigos. Si NO tiene arte, cae a la SILUETA DIBUJADA EN CÓDIGO de la Fase 13
## (el placeholder digno) — el juego nunca se rompe por arte faltante.
##
## El movimiento procedural (bamboleo, inclinación, squash, flash) lo aplica el
## Player sobre ESTE nodo; el sprite/silueta viven adentro, así el procedural se
## APILA encima del frame en vez de reemplazarlo.
extends Node2D

# --- Sprite real (Fase 25) ---
const ART_SHADER := preload("res://assets/shaders/actor_art.gdshader")
const ART_OUTLINE := 1.5              # mismo grosor que los enemigos (Fase 13)
const PLAYER_S := 14.0                # ~radio de colisión del jugador
const PLAYER_OVERSIZE := 2.2          # el arte mide ~2.2x la caja (se lee sin tocar el hitbox)
const POSES := ["idle", "walk_a", "walk_b", "hurt"]

var _art: Sprite2D = null
var _mat: ShaderMaterial = null
var _tex: Dictionary = {}             # pose -> Texture2D
var _use_art: bool = false
var _base_scale: float = 1.0
var _cur_pose: String = ""
var display_width: float = 40.0       # ancho aprox en pantalla (para dimensionar la sombra)

# --- Silueta de granjero dibujada (fallback, Fase 13) ---
const OUTLINE := Color(0.12, 0.09, 0.07)
const OUTLINE_EXPAND := 2.8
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
var _flash := 0.0                     # 0..1: 1 = blanco (golpe)


## Carga las 4 poses del personaje. Si hay al menos una, usa el sprite; si no,
## la silueta con el color del personaje. Devuelve el ancho aprox en pantalla.
func setup(char_id: String, base_color: Color) -> float:
	fill_color = base_color
	_tex.clear()
	for p in POSES:
		var t: Texture2D = GameData.character_sprite(char_id, p)
		if t != null:
			_tex[p] = t
	_use_art = not _tex.is_empty()
	if _use_art:
		_ensure_art()
		var base: Texture2D = _tex.get("idle", _tex.values()[0])
		var box := 2.0 * PLAYER_S * PLAYER_OVERSIZE
		_base_scale = box / maxf(float(base.get_width()), float(base.get_height()))
		_art.scale = Vector2(_base_scale, _base_scale)
		# Apoyado en el piso: los pies (borde inferior del recorte) quedan un poco
		# abajo del centro del hitbox. Todas las poses comparten lienzo -> un solo offset.
		_art.offset = Vector2(0, -float(base.get_height()) * 0.5 + PLAYER_S * 0.35 / _base_scale)
		display_width = float(base.get_width()) * _base_scale
		_apply_flash()
		set_pose("idle", false)
	else:
		if _art != null:
			_art.visible = false
		display_width = 2.0 * (BRIM_RX + OUTLINE_EXPAND)
		queue_redraw()
	return display_width

func _ensure_art() -> void:
	if _art != null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = ART_SHADER
	_mat.set_shader_parameter("tint", Color.WHITE)
	_mat.set_shader_parameter("flash", 0.0)
	_mat.set_shader_parameter("outline_color", Color(0.05, 0.04, 0.06, 1.0))
	_mat.set_shader_parameter("outline_width", ART_OUTLINE)
	_art = Sprite2D.new()
	_art.material = _mat
	add_child(_art)

func has_art() -> bool:
	return _use_art

## Cambia la textura mostrada. `mirror` espeja el paso (fallback del "paso espejado"
## cuando no hay walk_b): reusa walk_a volteado en X para el otro paso del ciclo.
func set_pose(pose: String, mirror: bool = false) -> void:
	if not _use_art:
		return
	var tex: Texture2D = _tex.get(pose, null)
	if tex == null:
		# Fallback de arte faltante: walk_* -> idle, hurt -> idle.
		tex = _tex.get("idle", _tex.values()[0] if not _tex.is_empty() else null)
	if tex == null:
		return
	_art.texture = tex
	var sx := -_base_scale if mirror else _base_scale
	_art.scale = Vector2(sx, _base_scale)
	_cur_pose = pose

## True si el personaje tiene una pose walk_b PROPIA (dos pasos reales); si no,
## el Player usará el paso espejado de walk_a.
func has_walk_b() -> bool:
	return _tex.has("walk_b")

func set_fill(c: Color) -> void:
	fill_color = c
	if not _use_art:
		queue_redraw()

func set_flash(on: bool) -> void:
	var v := 1.0 if on else 0.0
	if v == _flash:
		return
	_flash = v
	if _use_art:
		_apply_flash()
	else:
		queue_redraw()

func _apply_flash() -> void:
	if _mat != null:
		_mat.set_shader_parameter("flash", _flash)

# ---------- Silueta dibujada (fallback) ----------

func _ellipse(c: Vector2, rx: float, ry: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _capsule(c: Vector2, hw: float, top: float, bot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 6
	for i in range(steps + 1):
		var a := PI + PI * i / steps
		pts.append(c + Vector2(cos(a) * hw, top + hw + sin(a) * hw))
	for i in range(steps + 1):
		var a := PI * i / steps
		pts.append(c + Vector2(cos(a) * hw, bot - hw + sin(a) * hw))
	return pts

func _shapes(expand: float) -> Array:
	var e := expand
	return [
		_capsule(BODY_C, BODY_HW + e, BODY_TOP - e, BODY_BOT + e),
		_ellipse(HEAD_C, HEAD_R + e, HEAD_R + e),
		_ellipse(CROWN_C, CROWN_R + e, CROWN_R + e),
		_ellipse(BRIM_C, BRIM_RX + e, BRIM_RY + e),
	]

func _draw() -> void:
	if _use_art:
		return
	for poly in _shapes(OUTLINE_EXPAND):
		draw_colored_polygon(poly, OUTLINE)
	var fc := fill_color.lerp(Color.WHITE, _flash)
	var hat := fill_color.darkened(0.42).lerp(Color.WHITE, _flash)
	draw_colored_polygon(_capsule(BODY_C, BODY_HW, BODY_TOP, BODY_BOT), fc)
	draw_colored_polygon(_ellipse(HEAD_C, HEAD_R, HEAD_R), fc.lerp(Color(1, 0.9, 0.8), 0.15))
	draw_colored_polygon(_ellipse(CROWN_C, CROWN_R, CROWN_R), hat)
	draw_colored_polygon(_ellipse(BRIM_C, BRIM_RX, BRIM_RY), hat)
