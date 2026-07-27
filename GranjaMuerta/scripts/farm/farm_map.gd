## FarmMap: la pantalla del MAPA DE LA GRANJA (Fase 27). Se llega desde la ventana
## del living. El fondo es la ilustracion de la granja; encima hay 8 zonas clicables
## (una por sector) mas la casa del centro que vuelve al living. Cada sector abre su
## pantalla de mejoras (la misma logica que ya vivia en el living). Mismo sistema de
## hotspots que la Fase 26: Button transparente + Panel de glow + Label en Rye con
## contorno, hover/foco por lerp y sonido al click. Rects en data/farm_hotspots.json.
extends Control

const HOTSPOTS_PATH := "res://data/farm_hotspots.json"
const HOUSE_SCENE := "res://scenes/house/House.tscn"
const RES_NAME := { "materiales": "Materiales", "semillas": "Semillas", "reliquias": "Reliquias" }
const FADE_TIME := 0.25

const RUINS_DIR := "res://assets/ui/ruinas/"

@onready var ruins_layer: Control = $Ruins
@onready var hotspots_layer: Control = $Hotspots
@onready var hud: Control = $Hud
@onready var overlay: Control = $Overlay
@onready var fade: ColorRect = $Fade

var _hotspot_vis: Array = []          # [{ glow, label, target, badge, locked, req, sector }]
var _res_label: Label
var _first_btn: Button
var _ruin_nodes: Dictionary = {}      # sid -> { "ruin": Control, "light": Control }

func _ready() -> void:
	if not SaveManager.is_sector_built("sotano"):
		GameState.apuestas.clear()
	# GM_FARMSHOT: recursos de muestra para que se vean los costos flotando.
	if OS.has_environment("GM_FARMSHOT"):
		SaveManager.add_resource("materiales", 60)
		SaveManager.add_resource("semillas", 5)
		SaveManager.add_resource("reliquias", 2)
	# GM_FARM_BUILD=id,id,...: reconstruye esos sectores (capturas de mezcla).
	if OS.has_environment("GM_FARM_BUILD"):
		for sid in OS.get_environment("GM_FARM_BUILD").split(",", false):
			SaveManager.build_sector(sid.strip_edges())
	_build_ruins()
	_build_hotspots()
	_build_hud()
	_refresh()
	# Fundido de entrada (0.25 s).
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, FADE_TIME)
	# Foco inicial para teclado/joystick (no solo mouse).
	if _first_btn != null:
		_first_btn.grab_focus()
	if OS.has_environment("GM_FARMSHOT"):
		call_deferred("_farm_shot")
	# GM_FARM_OVL=<sector_id>: abre el overlay de ese sector y lo captura (tuning).
	elif OS.has_environment("GM_FARM_OVL"):
		call_deferred("_farm_ovl_shot", OS.get_environment("GM_FARM_OVL"))

# ---------- Hotspots ----------

func _build_hotspots() -> void:
	_hotspot_vis.clear()
	_first_btn = null
	for c in hotspots_layer.get_children():
		c.queue_free()
	var data: Dictionary = _load_json(HOTSPOTS_PATH)
	for h in data.get("hotspots", []):
		_make_hotspot(h)

# ---------- Ruinas (Fase 27.B) ----------
## Cada sector NO reconstruido se tapa con su ilustracion en ruinas (sprite encima
## del fondo, debajo de los hotspots). Al reconstruir la ruina se desvanece. Los
## sectores con luz propia (Cocina/Altarcito) muestran su glow solo reconstruidos.
func _build_ruins() -> void:
	_ruin_nodes.clear()
	for c in ruins_layer.get_children():
		c.queue_free()
	var data: Dictionary = _load_json(HOTSPOTS_PATH)
	var entries: Array = []
	for h in data.get("hotspots", []):
		if h.has("ruin_texture"):
			entries.append(h)
	# Dibujo por ruin_z (menor = mas atras).
	entries.sort_custom(func(a, b): return int(a.get("ruin_z", 0)) < int(b.get("ruin_z", 0)))
	for h in entries:
		var sid := str(h.get("id", ""))
		var node := {}
		if not SaveManager.is_sector_built(sid):
			var ruin := _make_ruin_sprite(h)
			if ruin != null:
				ruins_layer.add_child(ruin)
				node["ruin"] = ruin
		else:
			var light := _make_light(h)
			if light != null:
				ruins_layer.add_child(light)
				node["light"] = light
		_ruin_nodes[sid] = node

func _make_ruin_sprite(h: Dictionary) -> Control:
	var tex := _load_ruin_texture(str(h.get("ruin_texture", "")))
	if tex == null:
		return _plan_b_ruin(h)      # sin archivo: recorte oscurecido/desaturado
	var tr := TextureRect.new()
	tr.texture = tex
	tr.position = _vec(h.get("ruin_pos", [0, 0]))
	tr.scale = Vector2.ONE * float(h.get("ruin_scale", 1.0))
	# El orden entre ruinas lo da el orden de agregado (ver _build_ruins, ordenado por
	# ruin_z). NO usamos z_index: subiria la ruina por encima de la capa Hotspots.
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

## Plan B: sin `ruina *.png`, tapamos la zona con un panel gris azulado translucido
## (oscurece y desatura la estructura sana). Nunca crashea por falta de archivo.
func _plan_b_ruin(h: Dictionary) -> Control:
	push_warning("farm ruinas: falta textura de %s, plan B (zona oscurecida)" % h.get("id", "?"))
	var r: Array = h.get("rect", [0, 0, 10, 10])
	var p := Panel.new()
	p.position = Vector2(float(r[0]), float(r[1]))
	p.size = Vector2(float(r[2]), float(r[3]))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.26, 0.29, 0.38, 0.6)
	sb.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", sb)
	return p

## Glow aditivo suave (fuego de la Cocina, velas del Altarcito) — solo reconstruido.
func _make_light(h: Dictionary) -> Control:
	if not h.has("ruin_light"):
		return null
	var L: Dictionary = h["ruin_light"]
	var col := _color(L.get("color", [1, 1, 1]))
	var radius := float(L.get("radius", 80))
	var tr := TextureRect.new()
	tr.texture = _radial_glow_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(radius * 2.0, radius * 2.0)
	tr.position = _vec(L.get("pos", [0, 0])) - Vector2(radius, radius)
	tr.modulate = Color(col.r, col.g, col.b, 0.8)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	tr.material = mat
	return tr

func _load_ruin_texture(file: String) -> Texture2D:
	if file == "":
		return null
	var path := RUINS_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var tex = load(path)
	return tex if tex is Texture2D else null

func _radial_glow_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t

func _make_hotspot(h: Dictionary) -> void:
	var r: Array = h.get("rect", [0, 0, 10, 10])
	var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var glow_col := Color(1.0, 0.8, 0.4)
	if h.has("glow"):
		var g: Array = h["glow"]
		glow_col = Color(float(g[0]), float(g[1]), float(g[2]))

	var action := str(h.get("action", ""))
	var sector_id := ""
	if action.begins_with("sector:"):
		sector_id = action.substr(7)

	# Estado del sector: construido / bloqueado (pide Reliquias) / con costo.
	var built := sector_id != "" and SaveManager.is_sector_built(sector_id)
	var cost: Dictionary = {}
	var locked := false
	var req_text := ""
	if sector_id != "" and not built:
		var sdef := GameData.sector_def(sector_id)
		cost = sdef.get("build_cost", {})
		locked = cost.has("reliquias")
		req_text = "Requiere %s" % _cost_text(cost)

	# Boton transparente = la zona clicable (da foco de teclado/joystick + hover).
	var btn := Button.new()
	btn.flat = true
	btn.position = rect.position
	btn.custom_minimum_size = rect.size
	btn.size = rect.size
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.clip_contents = false
	hotspots_layer.add_child(btn)
	if _first_btn == null:
		_first_btn = btn

	# Resplandor calido con contorno de tinta (aparece al hover/foco).
	var glow := Panel.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.self_modulate.a = 0.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.16)
	sb.set_border_width_all(3)
	sb.border_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.9)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.5)
	sb.shadow_size = 18
	glow.add_theme_stylebox_override("panel", sb)
	btn.add_child(glow)

	# Etiqueta grande (Rye) con contorno, aparece con el resplandor.
	var label := Label.new()
	Fonts.as_display(label)
	Fonts.ink_outline(label, 5)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	label.text = str(h.get("label", ""))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lw: float = maxf(rect.size.x, 200.0)
	label.size = Vector2(lw, 44)
	label.position = Vector2(rect.size.x * 0.5 - lw * 0.5, rect.size.y * 0.5 - 22.0)
	label.self_modulate.a = 0.0
	btn.add_child(label)

	# Chapa de estado: costo flotando (no construido) o candado (bloqueado).
	var badge: PanelContainer = null
	var badge_label: Label = null
	if sector_id != "" and not built:
		badge = PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _badge_box())
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_label = Label.new()
		Fonts.as_hud(badge_label)
		badge_label.add_theme_font_size_override("font_size", 15)
		badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_label.text = ("🔒" if locked else _cost_text(cost))
		badge.add_child(badge_label)
		btn.add_child(badge)
		# Centrada arriba de la zona.
		badge.reset_size()
		badge.position = Vector2(rect.size.x * 0.5 - 90.0, -14.0)
		badge.custom_minimum_size = Vector2(180, 0)

	var vis := {
		"glow": glow, "label": label, "target": 0.0,
		"badge": badge_label, "locked": locked, "req": req_text, "cost": _cost_text(cost),
	}
	_hotspot_vis.append(vis)
	btn.mouse_entered.connect(func(): vis["target"] = 1.0)
	btn.mouse_exited.connect(func(): vis["target"] = 0.0)
	btn.focus_entered.connect(func(): vis["target"] = 1.0)
	btn.focus_exited.connect(func(): vis["target"] = 0.0)
	btn.pressed.connect(func(): _hotspot_pressed(action, glow))

func _process(delta: float) -> void:
	var k := clampf(delta * 12.0, 0.0, 1.0)
	for v in _hotspot_vis:
		var g: Panel = v["glow"]
		var a: float = lerpf(g.self_modulate.a, float(v["target"]), k)
		g.self_modulate.a = a
		var l: Label = v["label"]
		l.self_modulate.a = clampf((a - 0.15) / 0.85, 0.0, 1.0)
		# La chapa bloqueada revela su requisito al hover; el costo siempre visible.
		var badge: Label = v["badge"]
		if badge != null and bool(v["locked"]):
			badge.text = ("🔒  %s" % v["req"]) if float(v["target"]) > 0.5 else "🔒"

func _hotspot_pressed(action: String, glow: Panel) -> void:
	Audio.play_event("combinar")
	glow.pivot_offset = glow.size * 0.5
	var tw := create_tween()
	tw.tween_property(glow, "scale", Vector2(1.06, 1.06), 0.08)
	tw.tween_property(glow, "scale", Vector2.ONE, 0.12)
	if action == "living":
		_return_to_living()
	elif action.begins_with("sector:"):
		_open_sector(action.substr(7))

func _badge_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.02, 0.72)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(6)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.9, 0.8, 0.55, 0.35)
	return sb

# ---------- HUD ----------

func _build_hud() -> void:
	for c in hud.get_children():
		c.queue_free()
	var res_panel := PanelContainer.new()
	res_panel.add_theme_stylebox_override("panel", _hud_box())
	res_panel.position = Vector2(936, 14)
	res_panel.custom_minimum_size = Vector2(330, 0)
	hud.add_child(res_panel)
	_res_label = Label.new()
	Fonts.as_hud(_res_label)
	_res_label.add_theme_font_size_override("font_size", 18)
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	res_panel.add_child(_res_label)

	# Pista de navegacion abajo a la izquierda.
	var hint_panel := PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", _hud_box())
	hint_panel.position = Vector2(16, 682)
	hud.add_child(hint_panel)
	var hint := Label.new()
	Fonts.as_hud(hint)
	hint.add_theme_font_size_override("font_size", 14)
	hint.modulate = Color(0.85, 0.85, 0.85)
	hint.text = "ESC / la casa: volver al living"
	hint_panel.add_child(hint)

func _hud_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.03, 0.55)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	return sb

func _refresh() -> void:
	var r: Dictionary = SaveManager.resources()
	if _res_label != null:
		_res_label.text = "Materiales %d    Semillas %d    Reliquias %d" % [
			int(r.get("materiales", 0)), int(r.get("semillas", 0)), int(r.get("reliquias", 0))]

# ---------- Navegacion ----------

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if overlay.visible:
			_close_overlay()
		else:
			_return_to_living()

func _return_to_living() -> void:
	set_process_unhandled_key_input(false)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, FADE_TIME)
	tw.tween_callback(func(): get_tree().change_scene_to_file(HOUSE_SCENE))

# ---------- Overlay de un sector (rebuild + mejoras) ----------

func _open_sector(sid: String) -> void:
	var sdef := GameData.sector_def(sid)
	_build_overlay(str(sdef.get("name", sid)), func(vbox): _build_sector_content(vbox, sid))

func _build_sector_content(vbox: VBoxContainer, sid: String) -> void:
	var sdef := GameData.sector_def(sid)
	var built := SaveManager.is_sector_built(sid)
	var desc := Label.new()
	Fonts.as_body(desc)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text = str(sdef.get("desc", ""))
	vbox.add_child(desc)
	vbox.add_child(HSeparator.new())

	if not built:
		var cost: Dictionary = sdef.get("build_cost", {})
		var st := Label.new()
		st.text = "En ruinas — reconstruilo para usar sus mejoras."
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(st)
		var b := Button.new()
		b.text = "Reconstruir  (%s)" % _cost_text(cost)
		b.custom_minimum_size = Vector2(0, 44)
		b.disabled = not SaveManager.can_afford(cost)
		b.pressed.connect(func(): _do_build(sid, cost))
		vbox.add_child(b)
		if sdef.has("unlocks_character"):
			var u := Label.new()
			Fonts.as_body_italic(u)
			u.text = "Reconstruirlo desbloquea un personaje."
			vbox.add_child(u)
		return

	for upg in sdef.get("upgrades", []):
		vbox.add_child(_upgrade_row(sid, upg))
	if not sdef.get("upgrades", []).is_empty():
		var respec := Button.new()
		respec.text = "Respec (recuperás 80%)"
		respec.pressed.connect(func(): _do_respec(sid))
		vbox.add_child(respec)
	if sdef.has("apuestas"):
		_build_apuestas(vbox, sdef["apuestas"])

func _build_apuestas(vbox: VBoxContainer, apuestas: Array) -> void:
	vbox.add_child(HSeparator.new())
	var head := Label.new()
	Fonts.as_smallcaps(head)
	head.add_theme_font_size_override("font_size", 16)
	head.text = "APUESTAS (endurecen la run por más recursos):"
	vbox.add_child(head)
	for a in apuestas:
		var cb := CheckButton.new()
		cb.text = "%s — %s" % [a.get("name", ""), a.get("desc", "")]
		cb.button_pressed = a["id"] in GameState.apuestas
		var aid: String = a["id"]
		cb.toggled.connect(func(on):
			if on and aid not in GameState.apuestas:
				GameState.apuestas.append(aid)
			elif not on:
				GameState.apuestas.erase(aid))
		vbox.add_child(cb)

func _upgrade_row(sid: String, upg: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lvl := SaveManager.sector_level(sid, upg["id"])
	var max_lvl := int(upg.get("max", 1))
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(360, 0)
	lbl.text = "%s  [%d/%d]" % [upg.get("name", upg["id"]), lvl, max_lvl]
	row.add_child(lbl)
	if lvl >= max_lvl:
		var maxed := Label.new()
		maxed.text = "MÁX"
		maxed.modulate = Color(0.5, 1, 0.5)
		row.add_child(maxed)
	else:
		var cost: Dictionary = GameData.upgrade_cost(upg, lvl)
		var b := Button.new()
		b.text = "Mejorar (%s)" % _cost_text(cost)
		b.disabled = not SaveManager.can_afford(cost)
		b.pressed.connect(func(): _do_upgrade(sid, upg["id"], lvl, cost))
		row.add_child(b)
	return row

func _do_build(sid: String, cost: Dictionary) -> void:
	if SaveManager.spend(cost):
		SaveManager.build_sector(sid)
		var sdef := GameData.sector_def(sid)
		if sdef.has("unlocks_character"):
			SaveManager.unlock_character(str(sdef["unlocks_character"]))
		SaveManager.save_game()
		_open_sector(sid)
		_refresh()
		_build_hotspots()          # la chapa de costo/candado del sector se va
		_fade_out_ruin(sid)        # la ruina se desvanece dejando ver la estructura sana

func _do_upgrade(sid: String, upg_id: String, cur_lvl: int, cost: Dictionary) -> void:
	if SaveManager.spend(cost):
		SaveManager.set_sector_level(sid, upg_id, cur_lvl + 1)
		SaveManager.save_game()
		_open_sector(sid)
		_after_change()

func _do_respec(sid: String) -> void:
	SaveManager.respec_sector(sid)
	_open_sector(sid)
	_after_change()

## Tras mejorar (no reconstruir): refresca HUD y las chapas de estado del mapa.
func _after_change() -> void:
	_refresh()
	_build_hotspots()

## Al reconstruir: la ruina se desvanece (0.4 s) con su sonido; si el sector tiene
## luz propia (Cocina/Altarcito), aparece recien ahora.
func _fade_out_ruin(sid: String) -> void:
	var node: Dictionary = _ruin_nodes.get(sid, {})
	var ruin = node.get("ruin", null)
	if ruin == null or not is_instance_valid(ruin):
		_reveal_light(sid)
		return
	Audio.play_event("shop_buy")
	var tw := create_tween()
	tw.tween_property(ruin, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		if is_instance_valid(ruin):
			ruin.queue_free()
		_reveal_light(sid))
	node.erase("ruin")
	_ruin_nodes[sid] = node

func _reveal_light(sid: String) -> void:
	var data: Dictionary = _load_json(HOTSPOTS_PATH)
	for h in data.get("hotspots", []):
		if str(h.get("id", "")) == sid and h.has("ruin_light"):
			var light := _make_light(h)
			if light != null:
				light.modulate.a = 0.0
				ruins_layer.add_child(light)
				create_tween().tween_property(light, "modulate:a", 0.8, 0.5)
				var node: Dictionary = _ruin_nodes.get(sid, {})
				node["light"] = light
				_ruin_nodes[sid] = node
			return

# ---------- Overlay generico (con fundido) ----------

func _build_overlay(title: String, content_fn: Callable) -> void:
	for c in overlay.get_children():
		c.queue_free()
	overlay.visible = true
	overlay.modulate.a = 0.0
	create_tween().tween_property(overlay, "modulate:a", 1.0, 0.2)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.7)
	overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -400
	panel.offset_top = -300
	panel.offset_right = 400
	panel.offset_bottom = 300
	overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header := Label.new()
	Fonts.as_display(header)
	header.add_theme_font_size_override("font_size", 28)
	header.text = title
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 460)
	vbox.add_child(scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	content_fn.call(content)

	var close := Button.new()
	close.text = "Cerrar (ESC)"
	close.custom_minimum_size = Vector2(160, 40)
	close.pressed.connect(_close_overlay)
	vbox.add_child(close)
	close.grab_focus()

func _close_overlay() -> void:
	var tw := create_tween()
	tw.tween_property(overlay, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func():
		overlay.visible = false
		for c in overlay.get_children():
			c.queue_free()
		if _first_btn != null:
			_first_btn.grab_focus())
	_refresh()

# ---------- Helpers ----------

func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%d %s" % [int(cost[k]), RES_NAME.get(k, k)])
	return ", ".join(parts)

func _vec(a) -> Vector2:
	if a is Array and a.size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.ZERO

func _color(a) -> Color:
	if a is Array and a.size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return Color.WHITE

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("farm_map: no existe %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

# ---------- Captura (GM_FARMSHOT): mapa limpio + cada hotspot resaltado ----------

## El prefijo sale de GM_SHOT -> <base>_limpio.png y <base>_0..8.png (9 hotspots).
func _farm_shot() -> void:
	var base: String = OS.get_environment("GM_SHOT").trim_suffix(".png") if OS.has_environment("GM_SHOT") else "res://farm"
	# Mapa limpio: sin glow (el foco inicial resalta el primer hotspot, lo apagamos).
	if _first_btn != null:
		_first_btn.release_focus()
	for v in _hotspot_vis:
		v["target"] = 0.0
		v["glow"].self_modulate.a = 0.0
		v["label"].self_modulate.a = 0.0
	await get_tree().create_timer(0.6).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_limpio.png" % base)
	print("SHOT farm limpio saved")
	for i in _hotspot_vis.size():
		for v in _hotspot_vis:
			v["target"] = 0.0
			v["glow"].self_modulate.a = 0.0
		_hotspot_vis[i]["target"] = 1.0
		_hotspot_vis[i]["glow"].self_modulate.a = 1.0
		_hotspot_vis[i]["label"].self_modulate.a = 1.0
		for _f in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [base, i])
		print("SHOT farm hotspot %d saved" % i)
	get_tree().quit()

## GM_FARM_OVL: captura el overlay de mejoras de un sector (para revisar el "otro lado").
func _farm_ovl_shot(sid: String) -> void:
	var base: String = OS.get_environment("GM_SHOT").trim_suffix(".png") if OS.has_environment("GM_SHOT") else "res://farm"
	_open_sector(sid)
	await get_tree().create_timer(0.5).timeout
	for _f in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_ovl_%s.png" % [base, sid])
	print("SHOT farm overlay %s saved" % sid)
	get_tree().quit()
