## MapArt (Fase 9, reworked Fase 10): arma el patio con el arte real. Piso tileado
## + cerca perimetral + decoración/animales FUERA de la cerca + campos de trigo al
## norte + la casa lejana (al norte, fuera de vista desde el centro: se descubre
## caminando hacia arriba). Cámara sigue al jugador (vive en el Player).
## Legibilidad: el piso va modulado hacia abajo (FLOOR_MODULATE). Animales ESTÁTICOS.
extends Node2D

const DIR := "res://assets/sprites/mapa/"

# Extensión del patio jugable (coincide con el clamp del jugador, tamaño pre-Fase9).
const PLAY := Vector2(960, 540)
const FENCE := Vector2(990, 570)     # la cerca, apenas afuera del área jugable
const FLOOR_TILE := 720.0            # tamaño en px de cada baldosa de piso
const FLOOR_OVERLAP := 2.0           # los tiles se pisan 2px -> sin junta visible (Fase 15-A2)
const FLOOR_HALF := Vector2(1900, 1220)   # medio-rectángulo cubierto de piso

# Piso (Fase 13): más claro y cálido que antes (era muddy) pero bajo en contraste
# para no competir con enemigos/drops. El velo dorado levanta los oscuros.
const FLOOR_MODULATE := Color(0.86, 0.78, 0.60)
const FLOOR_VEIL := Color(0.92, 0.70, 0.32, 0.30)   # capa dorada semitransparente encima

# Escalas (los sprites fuente son grandes; los llevamos a tamaño de juego).
const FENCE_SCALE := 0.24
const DECOR := {
	"fondo_arbol":   {"scale": 0.42, "z": -18},
	"fondo_arbusto": {"scale": 0.34, "z": -16},
	"fondo_maiz":    {"scale": 0.34, "z": -17},
	"fondo_silo":    {"scale": 0.36, "z": -18},
	"fondo_molino":  {"scale": 0.36, "z": -19},
	"fondo_espantapajaros": {"scale": 0.32, "z": -16},
}
const ANIMAL := {
	"animal_vaca":    0.18,
	"animal_oveja":   0.19,
	"animal_chiva":   0.19,
	"animal_gallina": 0.15,
}

var _tex_cache: Dictionary = {}

const YARD_DECOR := preload("res://scripts/map/yard_decor.gd")

func _ready() -> void:
	_build_floor()
	_build_yard_decor()
	_build_fence()
	_build_wheat()
	_build_decor()
	_build_animals()
	_build_house()

## Matas de pasto/piedritas DENTRO del patio (Fase 13): la arena no se veía vacía.
func _build_yard_decor() -> void:
	var d := Node2D.new()
	d.set_script(YARD_DECOR)
	add_child(d)

func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		_tex_cache[name] = load(DIR + name + ".png")
	return _tex_cache[name]

func _spr(name: String, pos: Vector2, scale: float, z: int, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex(name)
	s.position = pos
	s.scale = Vector2(scale, scale)
	s.z_index = z
	(parent if parent != null else self).add_child(s)
	return s

# ---------- Piso (tileado) ----------

func _build_floor() -> void:
	var t := _tex("piso")
	if t == null:
		return
	# Fase 15-A2 punto 2 — SIN JUNTAS: las líneas finas del centro eran las juntas
	# entre tiles. Con variantes/rotaciones distintas por tile (Fase 13) el borde de
	# un tile NO continuaba el del vecino -> discontinuidad visible en cada junta.
	# Fix: tileado MIRROR por paridad — flip_h por paridad de columna, flip_v por
	# paridad de fila. Así el borde derecho de un tile es EXACTAMENTE el borde derecho
	# del vecino espejado -> píxeles idénticos en la junta -> costura cero. El motivo
	# 2x2 del espejo + la riqueza de la textura + el velo alcanzan para la variedad.
	# Overlap chico cubre cualquier gap sub-pixel por redondeo de float.
	var reg: float = float(minf(t.get_width(), t.get_height()))
	var sc: float = (FLOOR_TILE + FLOOR_OVERLAP) / reg
	var cols := int(FLOOR_HALF.x / FLOOR_TILE) + 1
	var rows := int(FLOOR_HALF.y / FLOOR_TILE) + 1
	for cx in range(-cols, cols + 1):
		for cy in range(-rows, rows + 1):
			var s := Sprite2D.new()
			s.texture = t
			s.position = Vector2(cx * FLOOR_TILE, cy * FLOOR_TILE)
			s.scale = Vector2(sc, sc)
			s.z_index = -30
			s.modulate = FLOOR_MODULATE
			s.flip_h = (cx & 1) == 0     # espejo por paridad -> juntas idénticas
			s.flip_v = (cy & 1) == 0
			add_child(s)
	# Velo dorado: levanta los oscuros (des-embarra) y unifica; z sobre el piso.
	var veil := Polygon2D.new()
	veil.polygon = PackedVector2Array([
		Vector2(-FLOOR_HALF.x, -FLOOR_HALF.y), Vector2(FLOOR_HALF.x, -FLOOR_HALF.y),
		Vector2(FLOOR_HALF.x, FLOOR_HALF.y), Vector2(-FLOOR_HALF.x, FLOOR_HALF.y)])
	veil.color = FLOOR_VEIL
	veil.z_index = -29
	add_child(veil)

# ---------- Cerca ----------

func _build_fence() -> void:
	var seg_w: float = _tex("valla_tramo").get_width() * FENCE_SCALE
	for sy in [-1.0, 1.0]:
		_fence_run(Vector2(-FENCE.x, FENCE.y * sy), Vector2(FENCE.x, FENCE.y * sy), seg_w, false)
	for sx in [-1.0, 1.0]:
		_fence_run(Vector2(FENCE.x * sx, -FENCE.y), Vector2(FENCE.x * sx, FENCE.y), seg_w, true)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var e := _spr("valla_esquinero", Vector2(FENCE.x * sx, FENCE.y * sy), FENCE_SCALE, -3)
			e.flip_h = sx > 0.0

## Coloca una fila de tramos entre a y b. rot=true los pone verticales.
func _fence_run(a: Vector2, b: Vector2, step: float, rot: bool) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var n := int(length / step)
	if n < 1:
		n = 1
	var real_step := length / float(n)
	var seed_i := int(absf(a.x + a.y * 7.0))
	for i in range(1, n):
		var pos := a + dir * (real_step * i)
		var broken := (seed_i + i) % 5 == 0
		var name := "valla_roto" if broken else "valla_tramo"
		var s := _spr(name, pos, FENCE_SCALE, -3)
		if rot:
			s.rotation = PI / 2.0

# ---------- Campos de trigo altos (profundidad, tapan parte del fondo) ----------

func _build_wheat() -> void:
	# Banda de maíz/trigo alto al NORTE, entre el patio y la casa lejana: da
	# profundidad y tapa parte del horizonte. (El maíz hace de trigo por ahora.)
	var y := -FENCE.y - 230.0
	var x := -1050.0
	while x <= 1050.0:
		var s := _spr("fondo_maiz", Vector2(x, y + randf_range(-30, 30)), 0.5 * randf_range(0.92, 1.12), -20)
		s.flip_h = int(x) % 2 == 0
		x += randf_range(240, 300)

# ---------- Decoración fuera de la cerca ----------

func _build_decor() -> void:
	var kinds := DECOR.keys()
	var slots := [
		Vector2(-1300, -560), Vector2(-820, -760), Vector2(760, -740), Vector2(1280, -500),
		Vector2(1380, -80), Vector2(1320, 360), Vector2(1140, 700), Vector2(680, 860),
		Vector2(120, 900), Vector2(-480, 870), Vector2(-1020, 720), Vector2(-1340, 280),
		Vector2(-1360, -180),
	]
	var ki := 0
	for i in slots.size():
		var kind: String = kinds[ki % kinds.size()]
		ki += 1
		var cfg: Dictionary = DECOR[kind]
		_spr(kind, slots[i], float(cfg["scale"]) * randf_range(0.9, 1.15), int(cfg["z"]))

# ---------- Animales (ESTÁTICOS, Fase 10) ----------

func _build_animals() -> void:
	# Noche eterna (dif 4+): ya no quedan animales.
	if GameState.difficulty >= 4:
		return
	var spots := [
		{"k": "animal_vaca", "p": Vector2(-1180, 380)},
		{"k": "animal_oveja", "p": Vector2(-1280, 140)},
		{"k": "animal_oveja", "p": Vector2(1200, -360)},
		{"k": "animal_chiva", "p": Vector2(1260, 260)},
		{"k": "animal_gallina", "p": Vector2(-760, 820)},
		{"k": "animal_gallina", "p": Vector2(720, 840)},
	]
	for sp in spots:
		var s := _spr(sp["k"], sp["p"], float(ANIMAL[sp["k"]]), -15)
		s.flip_h = sp["p"].x > 0.0   # que miren "hacia adentro"

# ---------- Casa lejana (al norte, fuera de vista desde el centro) ----------

func _build_house() -> void:
	var house_pos := Vector2(-140, -1180)
	var scale := 0.62   # grande: tiene que imponer cuando caminás hacia arriba
	_spr("casa_casa", house_pos, scale, -22)
	var tw := _tex("casa_casa").get_width() * scale
	var th := _tex("casa_casa").get_height() * scale
	var chimney := house_pos + Vector2(tw * 0.24, -th * 0.42)
	var smoke := CPUParticles2D.new()
	smoke.position = chimney
	smoke.z_index = -21
	smoke.amount = 18
	smoke.lifetime = 3.6
	smoke.direction = Vector2(0, -1)
	smoke.gravity = Vector2(5, -16)
	smoke.initial_velocity_min = 12.0
	smoke.initial_velocity_max = 24.0
	smoke.scale_amount_min = 5.0
	smoke.scale_amount_max = 11.0
	smoke.color = Color(0.55, 0.55, 0.57, 0.5)
	add_child(smoke)
	# Resplandor cálido tenue en las ventanas.
	var glow := _spr("casa_casa", house_pos, scale, -21)
	glow.self_modulate = Color(1.0, 0.85, 0.4, 0.12)
