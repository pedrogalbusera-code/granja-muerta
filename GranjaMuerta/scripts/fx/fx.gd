## Fx: primitivas visuales compartidas (Fase 13). Sombra de contacto que ancla
## los recortes al piso y mata el look "pegatina". Sin arte nuevo: la sombra es
## un degradado generado en `tools/` (assets/fx/shadow.png).
class_name Fx
extends Object

const SHADOW_TEX: Texture2D = preload("res://assets/fx/shadow.png")

## Sombra de contacto para cualquier entidad. `width_px` = ancho aprox del sprite;
## la elipse queda ~0.42x de alto. Se agrega como PRIMER hijo (va bajo el cuerpo).
## z absoluto -5: sobre el piso (-30) y bajo los cuerpos (>=0).
static func add_shadow(entity: Node2D, width_px: float, y_off: float = 0.0, alpha: float = 1.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = SHADOW_TEX
	s.z_index = -5
	s.z_as_relative = false
	s.position = Vector2(0, y_off)
	var k: float = width_px / float(SHADOW_TEX.get_width())
	s.scale = Vector2(k, k)
	s.modulate = Color(1, 1, 1, alpha)
	entity.add_child(s)
	entity.move_child(s, 0)   # debajo del cuerpo en orden de dibujo
	return s
