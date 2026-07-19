## Repro determinista del inf/NaN del iman de drops (pickup.gd:59-62).
## Corre: godot --headless --path GranjaMuerta --script res://tools/nan_repro.gd
##
## CAUSA RAIZ: `pull` no tiene piso. Cuando dist > range + 130 se vuelve NEGATIVO y
## el iman pasa a EMPUJAR: el drop se aleja, dist crece, pull se hace mas negativo.
## Runaway exponencial -> overflow -> length()=inf -> pull=-inf -> normalized()*(-inf)
## = (0,0)*(-inf) = NaN -> la posicion queda NaN y el drop escupe el warning por
## siempre (nunca se recolecta porque dist=NaN nunca es < COLLECT_DIST).
extends SceneTree

func _init() -> void:
	print("=== SIN CLAMP (codigo actual) ===")
	_sim(false)
	print("")
	print("=== CON CLAMP (fix) ===")
	_sim(true)
	quit()

## Un drop MAGNETIZADO que quedo lejos (pasa con la Bujia: always_magnet fuerza la
## rama para TODOS los drops, sin importar la distancia).
func _sim(fixed: bool) -> void:
	var pos := Vector2(-404.0, 135.0)      # born_at real del diagnostico
	var player := Vector2(101.0, 518.0)    # player real del diagnostico
	var range_px := 135.0                  # range real del diagnostico
	var delta := 1.0 / 60.0
	for frame in 100000:
		var to_p := player - pos
		var dist := to_p.length()
		var pull: float = 260.0 + (range_px - dist) * 2.0
		if fixed:
			pull = clampf(pull, 260.0, 650.0)
		else:
			pull = minf(pull, 650.0)
		pos += to_p.normalized() * pull * delta
		if dist < 16.0:
			print("  frame %d: RECOLECTADO (dist=%.1f) — comportamiento correcto" % [frame, dist])
			return
		if frame % 200 == 0 and frame <= 1200:
			print("  frame %5d  dist=%14.1f  pull=%14.1f  pos_finita=%s" % [
				frame, dist, pull, str(pos.is_finite())])
		if not pos.is_finite():
			print("  frame %d: POSICION NO FINITA -> aca arranca el spam del warning" % frame)
			return
	print("  (100000 frames sin recolectar)")
