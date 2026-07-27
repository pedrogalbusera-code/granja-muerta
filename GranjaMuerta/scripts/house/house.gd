## House: el LIVING como hub central (Fase 26). La ilustración del living es el fondo;
## sobre ella hay 4 zonas clicables (hotspots, definidas en data/living_hotspots.json)
## que abren las pantallas del juego. Mantiene toda la meta-progresión previa
## (personaje/dificultad, sectores, colección) ahora colgada de esos hotspots.
extends Control

const HOTSPOTS_PATH := "res://data/living_hotspots.json"
const RES_NAME := { "materiales": "Materiales", "semillas": "Semillas", "reliquias": "Reliquias" }
const FADE_TIME := 0.25
const CHAR_COLOR := {
	"granjero": Color(0.25, 0.55, 0.95), "policia": Color(0.3, 0.4, 0.8),
	"hijo": Color(0.4, 0.8, 0.9), "vaca": Color(0.9, 0.9, 0.85),
}

var selected_char: String = "granjero"
var selected_diff: int = 1

@onready var hotspots_layer: Control = $Hotspots
@onready var hud: Control = $Hud
@onready var overlay: Control = $Overlay
@onready var fade: ColorRect = $Fade

var _hotspot_vis: Array = []          # [{ btn, glow, label, target }] para el lerp de resplandor
var _res_label: Label
var _unlock_label: Label
var _unlock_bar: ProgressBar

func _ready() -> void:
	selected_char = str(SaveManager.data.get("selected_character", "granjero"))
	selected_diff = int(SaveManager.data.get("selected_difficulty", 1))
	if not SaveManager.is_character_unlocked(selected_char):
		selected_char = "granjero"
	# GM_CHAR (Fase 25): fuerza el personaje para las capturas, sin importar el unlock.
	if OS.has_environment("GM_CHAR"):
		selected_char = OS.get_environment("GM_CHAR")
	if not SaveManager.is_sector_built("sotano"):
		GameState.apuestas.clear()
	_apply_saved_settings()
	_build_hotspots()
	_build_hud()
	_refresh()
	# Fundido de entrada (0.25 s). Que el living aparezca, no aparezca de golpe.
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, FADE_TIME)

	# Capturas que se quedan EN el living (no navegan a la arena) aunque capture.ps1
	# haya seteado GM_SHOT con la ruta de salida.
	var house_local_shot := OS.has_environment("GM_HOUSESHOT") or OS.has_environment("GM_LIVINGSHOT") or OS.has_environment("GM_CODEX") or OS.has_environment("GM_SECTORSHOT")
	if OS.has_environment("GM_AUTOTEST") or OS.has_environment("GM_ARCHTEST"):
		if OS.has_environment("GM_AUTOTEST"):
			_open_sectors()      # ejercita los overlays
			_open_challenges()
			_open_collection()
		overlay.visible = false
		call_deferred("_on_play")
	# Arnés de arena (17.3): ENEMY/WEAPON/BOSS/FPS test corren DENTRO de la arena
	# (arena._ready los dispara), pero nada navegaba House→Main para ellos → el juego
	# se quedaba clavado en la pantalla de la casa para siempre (el "cuelgue de 2 horas").
	# Ahora se auto-arrancan como el AUTOTEST: entran directo a la arena con los defaults.
	elif (OS.has_environment("GM_ENEMYTEST") or OS.has_environment("GM_BOSSTEST") or OS.has_environment("GM_WEAPONTEST") or OS.has_environment("GM_DMGTEST") or OS.has_environment("GM_FPSTEST") or OS.has_environment("GM_CARDTEST") or OS.has_environment("GM_SHOPICONTEST") or OS.has_environment("GM_SHOT")) and not house_local_shot:
		overlay.visible = false
		call_deferred("_on_play")
	# GM_CODEX (Fase 11): abre la COLECCIÓN y guarda una captura de las fichas.
	if OS.has_environment("GM_CODEX"):
		call_deferred("_codex_shot")
	# GM_HOUSESHOT: captura la pantalla del living.
	if OS.has_environment("GM_HOUSESHOT"):
		call_deferred("_house_shot")
	# GM_LIVINGSHOT (Fase 26): captura el living con cada hotspot resaltado por turno.
	if OS.has_environment("GM_LIVINGSHOT"):
		call_deferred("_living_shot")
	# GM_SECTORSHOT (Fase 18): abre SECTORES con algo de recursos para ver los costos.
	if OS.has_environment("GM_SECTORSHOT"):
		SaveManager.add_resource("materiales", 37)
		SaveManager.add_resource("semillas", 3)
		SaveManager.add_resource("reliquias", 2)
		call_deferred("_sector_shot")

# ---------- Hotspots del living ----------

func _build_hotspots() -> void:
	_hotspot_vis.clear()
	for c in hotspots_layer.get_children():
		c.queue_free()
	var data: Dictionary = _load_json(HOTSPOTS_PATH)
	for h in data.get("hotspots", []):
		_make_hotspot(h)

func _make_hotspot(h: Dictionary) -> void:
	var r: Array = h.get("rect", [0, 0, 10, 10])
	var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var glow_col := Color(1.0, 0.8, 0.4)
	if h.has("glow"):
		var g: Array = h["glow"]
		glow_col = Color(float(g[0]), float(g[1]), float(g[2]))

	# Botón transparente = la zona clicable (da foco de teclado/joystick + hover gratis).
	var btn := Button.new()
	btn.flat = true
	btn.position = rect.position
	btn.custom_minimum_size = rect.size
	btn.size = rect.size
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.clip_contents = false
	hotspots_layer.add_child(btn)

	# Resplandor cálido con contorno de tinta (aparece al hover/foco).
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
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	label.text = str(h.get("label", ""))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Centrada sobre la zona, con un ancho cómodo aunque la zona sea angosta (la puerta).
	var lw: float = maxf(rect.size.x, 190.0)
	label.size = Vector2(lw, 44)
	label.position = Vector2(rect.size.x * 0.5 - lw * 0.5, rect.size.y * 0.5 - 22.0)
	label.self_modulate.a = 0.0
	btn.add_child(label)

	var vis := { "glow": glow, "label": label, "target": 0.0 }
	_hotspot_vis.append(vis)
	var action := str(h.get("action", ""))
	btn.mouse_entered.connect(func(): vis["target"] = 1.0)
	btn.mouse_exited.connect(func(): vis["target"] = 0.0)
	btn.focus_entered.connect(func(): vis["target"] = 1.0)
	btn.focus_exited.connect(func(): vis["target"] = 0.0)
	btn.pressed.connect(func(): _hotspot_pressed(action, glow))

func _process(delta: float) -> void:
	# Lerp del resplandor hacia su objetivo (hover/foco = 1, si no 0). Suave, sin tweens.
	var k := clampf(delta * 12.0, 0.0, 1.0)
	for v in _hotspot_vis:
		var g: Panel = v["glow"]
		var a: float = lerpf(g.self_modulate.a, float(v["target"]), k)
		g.self_modulate.a = a
		var l: Label = v["label"]
		l.self_modulate.a = clampf((a - 0.15) / 0.85, 0.0, 1.0)

func _hotspot_pressed(action: String, glow: Panel) -> void:
	Audio.play_event("combinar")                 # pulso sonoro del click
	# Pulso visual: un flash de escala en el resplandor.
	glow.pivot_offset = glow.size * 0.5
	var tw := create_tween()
	tw.tween_property(glow, "scale", Vector2(1.06, 1.06), 0.08)
	tw.tween_property(glow, "scale", Vector2.ONE, 0.12)
	match action:
		"mapa": _open_farm_map()
		"sectores": _open_sectors()
		"pelear": _open_pelear()
		"coleccion": _open_collection()
		"opciones": _open_options()

## La ventana al patio: fundido a negro y a la pantalla del mapa de la granja (Fase 27).
func _open_farm_map() -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, FADE_TIME)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/farm/FarmMap.tscn"))

# ---------- HUD del living ----------

func _build_hud() -> void:
	for c in hud.get_children():
		c.queue_free()
	# Recursos arriba a la derecha, sobre un fondo semitransparente.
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

	# Próximo desbloqueo abajo a la izquierda (el anzuelo siempre visible).
	var unlock_panel := PanelContainer.new()
	unlock_panel.add_theme_stylebox_override("panel", _hud_box())
	unlock_panel.position = Vector2(16, 654)
	unlock_panel.custom_minimum_size = Vector2(360, 0)
	hud.add_child(unlock_panel)
	var ubox := VBoxContainer.new()
	ubox.add_theme_constant_override("separation", 3)
	unlock_panel.add_child(ubox)
	_unlock_label = Label.new()
	Fonts.as_hud(_unlock_label)
	_unlock_label.add_theme_font_size_override("font_size", 15)
	ubox.add_child(_unlock_label)
	_unlock_bar = ProgressBar.new()
	_unlock_bar.custom_minimum_size = Vector2(330, 8)
	_unlock_bar.show_percentage = false
	_unlock_bar.max_value = 1.0
	ubox.add_child(_unlock_bar)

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
	_refresh_unlock_hook()

## Próximo desbloqueo: primer personaje bloqueado con su progreso (barrita).
func _refresh_unlock_hook() -> void:
	if _unlock_label == null:
		return
	for cdef in GameData.characters:
		var id: String = cdef["id"]
		if SaveManager.is_character_unlocked(id):
			continue
		var name: String = str(cdef.get("name", id))
		var u: Dictionary = cdef.get("unlock", {})
		var pct := 0.0
		if str(u.get("type", "")) == "challenge":
			var need: int = maxi(1, int(u.get("need", 1)))
			pct = clampf(float(SaveManager.challenge(str(u.get("id", "")))) / float(need), 0.0, 1.0)
		elif str(u.get("type", "")) == "sector":
			pct = 1.0 if SaveManager.is_sector_built(str(u.get("id", ""))) else 0.0
		_unlock_label.text = "Próximo desbloqueo: %s — %d%%" % [name, int(pct * 100.0)]
		_unlock_bar.value = pct
		_unlock_bar.visible = true
		return
	_unlock_label.text = "Todos los personajes desbloqueados ✓"
	_unlock_bar.visible = false

# ---------- Navegación (ESC / atrás / salir) ----------

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if overlay.visible:
			_close_overlay()
		else:
			_confirm_quit()

func _confirm_quit() -> void:
	_build_overlay("¿Salir del juego?", func(vbox: VBoxContainer):
		var l := Label.new()
		l.text = "Vas a cerrar La Granja Muerta. Tu progreso ya está guardado."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(l)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		vbox.add_child(row)
		var yes := Button.new()
		yes.text = "Salir"
		yes.custom_minimum_size = Vector2(160, 44)
		yes.pressed.connect(func(): get_tree().quit())
		row.add_child(yes)
		var no := Button.new()
		no.text = "Quedarme"
		no.custom_minimum_size = Vector2(160, 44)
		no.pressed.connect(_close_overlay)
		row.add_child(no)
	)

# ---------- Jugar ----------

func _on_play() -> void:
	SaveManager.data["selected_character"] = selected_char
	SaveManager.data["selected_difficulty"] = selected_diff
	SaveManager.save_game()
	GameState.character_id = selected_char
	GameState.difficulty = selected_diff
	if OS.has_environment("GM_DIFF"):
		GameState.difficulty = clampi(int(OS.get_environment("GM_DIFF")), 1, 6)
	# Fundido a negro y a la arena (salvo en modo test/captura, que va directo).
	if OS.has_environment("GM_AUTOTEST") or OS.has_environment("GM_ARCHTEST") or OS.has_environment("GM_ENEMYTEST") or OS.has_environment("GM_BOSSTEST") or OS.has_environment("GM_WEAPONTEST") or OS.has_environment("GM_DMGTEST") or OS.has_environment("GM_FPSTEST") or OS.has_environment("GM_CARDTEST") or OS.has_environment("GM_SHOPICONTEST") or OS.has_environment("GM_SHOT"):
		get_tree().change_scene_to_file("res://scenes/main/Main.tscn")
		return
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, FADE_TIME)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/main/Main.tscn"))

# ---------- Overlay: SALIR A PELEAR (personaje → dificultad) ----------

func _open_pelear() -> void:
	_build_overlay("SALIR A PELEAR", _build_pelear_content)

func _build_pelear_content(vbox: VBoxContainer) -> void:
	# Personaje seleccionado en grande (retrato + pasiva + arma + HP + categorías).
	var info := _char_info_row()
	vbox.add_child(info)
	vbox.add_child(HSeparator.new())

	# Grilla de personajes (desbloqueados clicables; bloqueados en gris con su desafío).
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for cdef in GameData.characters:
		grid.add_child(_char_pick(cdef))
	vbox.add_child(grid)
	vbox.add_child(HSeparator.new())

	# Dificultad 1..6 (bloqueadas con candado y requisito).
	var dhead := Label.new()
	Fonts.as_smallcaps(dhead)
	dhead.add_theme_font_size_override("font_size", 18)
	dhead.text = _diff_header_text()
	vbox.add_child(dhead)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	var max_d := SaveManager.max_difficulty(selected_char)
	for d in range(1, 7):
		var b := Button.new()
		b.custom_minimum_size = Vector2(50, 48)
		if d <= max_d:
			b.text = str(d)
			b.modulate = Color(1, 1, 0.6) if d == selected_diff else Color.WHITE
			var dd := d
			b.pressed.connect(func(): _select_diff(dd))
		else:
			b.text = "🔒\n%d" % d
			b.add_theme_font_size_override("font_size", 12)
			b.disabled = true
			b.modulate = Color(0.55, 0.55, 0.6)
		drow.add_child(b)
	vbox.add_child(drow)

	# EMPEZAR.
	var go := Button.new()
	Fonts.as_display(go)
	go.text = "EMPEZAR"
	go.custom_minimum_size = Vector2(220, 52)
	go.pressed.connect(func(): _close_overlay(); _on_play())
	vbox.add_child(go)

func _char_info_row() -> Control:
	var cdef := GameData.character_def(selected_char)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	# Retrato (sprite idle si existe).
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(96, 120)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex: Texture2D = GameData.character_sprite(selected_char, "idle") if GameData.has_method("character_sprite") else null
	if tex != null:
		portrait.texture = tex
	else:
		var cr := ColorRect.new()
		cr.color = CHAR_COLOR.get(selected_char, Color.GRAY)
		cr.custom_minimum_size = Vector2(60, 100)
		row.add_child(cr)
	if tex != null:
		row.add_child(portrait)
	# Textos.
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := Label.new()
	Fonts.as_smallcaps(nm)
	nm.add_theme_font_size_override("font_size", 24)
	nm.text = str(cdef.get("name", selected_char))
	col.add_child(nm)
	var pasiva := Label.new()
	Fonts.as_body(pasiva)
	pasiva.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pasiva.text = str(cdef.get("passive_desc", ""))
	col.add_child(pasiva)
	var stats := Label.new()
	Fonts.as_hud(stats)
	var wname: String = str(GameData.weapon_def(str(cdef.get("weapon", ""))).get("name", cdef.get("weapon", ""))) if GameData.has_method("weapon_def") else str(cdef.get("weapon", ""))
	var hp := int(cdef.get("base_stats", {}).get("max_hp", 0))
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.text = "HP %d    Arma: %s    Afín: %s    Enemiga: %s" % [
		hp, wname, ", ".join(cdef.get("affine", [])), str(cdef.get("enemy", ""))]
	col.add_child(stats)
	row.add_child(col)
	return row

func _char_pick(cdef: Dictionary) -> Control:
	var id: String = cdef["id"]
	var unlocked := SaveManager.is_character_unlocked(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if unlocked:
		b.text = str(cdef.get("name", id))
		b.modulate = Color(1, 1, 0.6) if id == selected_char else Color.WHITE
		b.pressed.connect(func(): _select_char(id))
	else:
		b.text = "🔒 %s" % str(cdef.get("name", id))
		b.tooltip_text = "%s  %s" % [cdef.get("unlock_desc", ""), _challenge_progress(cdef)]
		b.disabled = true
	return b

func _select_char(id: String) -> void:
	selected_char = id
	selected_diff = mini(selected_diff, SaveManager.max_difficulty(id))
	_open_pelear()      # reconstruye el overlay con el nuevo seleccionado

func _select_diff(d: int) -> void:
	selected_diff = d
	_open_pelear()

func _diff_header_text() -> String:
	var max_d := SaveManager.max_difficulty(selected_char)
	var char_name: String = str(GameData.character_def(selected_char).get("name", selected_char))
	if max_d >= 6:
		return "Dificultad ✓ (todas desbloqueadas con %s)" % char_name
	return "Dificultad — 🔒 Dif %d: ganá la Dif %d con %s" % [max_d + 1, max_d, char_name]

# ---------- Overlay: OPCIONES ----------

func _open_options() -> void:
	_build_overlay("OPCIONES", _build_options_content)

func _build_options_content(vbox: VBoxContainer) -> void:
	var head := Label.new()
	Fonts.as_smallcaps(head)
	head.add_theme_font_size_override("font_size", 18)
	head.text = "Audio"
	vbox.add_child(head)
	_volume_slider(vbox, "Master", "Master")
	_volume_slider(vbox, "Efectos (SFX)", "SFX")
	_volume_slider(vbox, "Música", "Music")
	_volume_slider(vbox, "Ambiente", "Ambient")
	vbox.add_child(HSeparator.new())
	var vhead := Label.new()
	Fonts.as_smallcaps(vhead)
	vhead.add_theme_font_size_override("font_size", 18)
	vhead.text = "Video"
	vbox.add_child(vhead)
	var fs := CheckButton.new()
	fs.text = "Pantalla completa"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
		_set_setting("fullscreen", on))
	vbox.add_child(fs)

func _volume_slider(vbox: VBoxContainer, label: String, bus: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	Fonts.as_hud(l)
	l.custom_minimum_size = Vector2(150, 0)
	l.text = label
	row.add_child(l)
	var s := HSlider.new()
	s.custom_minimum_size = Vector2(300, 0)
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	var idx := AudioServer.get_bus_index(bus)
	var cur := 0.8
	if idx != -1:
		cur = db_to_linear(AudioServer.get_bus_volume_db(idx))
	s.value = clampf(cur, 0.0, 1.0)
	s.value_changed.connect(func(v):
		var b := AudioServer.get_bus_index(bus)
		if b != -1:
			AudioServer.set_bus_volume_db(b, linear_to_db(maxf(v, 0.0001)))
		_set_setting("vol_" + bus, v))
	row.add_child(s)
	vbox.add_child(row)

# ---------- Ajustes persistentes ----------

func _apply_saved_settings() -> void:
	var s: Dictionary = SaveManager.data.get("settings", {})
	for bus in ["Master", "SFX", "Music", "Ambient"]:
		if s.has("vol_" + bus):
			var idx := AudioServer.get_bus_index(bus)
			if idx != -1:
				AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(float(s["vol_" + bus]), 0.0001)))
	if bool(s.get("fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _set_setting(key: String, value) -> void:
	var s: Dictionary = SaveManager.data.get("settings", {})
	s[key] = value
	SaveManager.data["settings"] = s
	SaveManager.save_game()

# ---------- Overlay genérico (con fundido) ----------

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

func _close_overlay() -> void:
	var tw := create_tween()
	tw.tween_property(overlay, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func():
		overlay.visible = false
		for c in overlay.get_children():
			c.queue_free())
	_refresh()

# ---------- Overlay: Sectores ----------

func _open_sectors() -> void:
	_build_overlay("LA GRANJA — Reconstruí los sectores", _build_sectors_content)

func _build_sectors_content(vbox: VBoxContainer) -> void:
	for sdef in GameData.sectors:
		var sid: String = sdef["id"]
		var built := SaveManager.is_sector_built(sid)
		var header := Label.new()
		header.add_theme_font_size_override("font_size", 18)
		header.text = "%s  %s" % [sdef.get("name", sid), "" if built else "(en ruinas)"]
		vbox.add_child(header)
		if not built:
			var cost: Dictionary = sdef.get("build_cost", {})
			var b := Button.new()
			b.text = "Reconstruir  (%s)" % _cost_text(cost)
			b.disabled = not SaveManager.can_afford(cost)
			b.pressed.connect(func(): _do_build(sid, cost))
			vbox.add_child(b)
		else:
			for upg in sdef.get("upgrades", []):
				vbox.add_child(_upgrade_row(sid, upg))
			if not sdef.get("upgrades", []).is_empty():
				var respec := Button.new()
				respec.text = "Respec (recuperás 80%)"
				respec.pressed.connect(func(): _do_respec(sid))
				vbox.add_child(respec)
			if sdef.has("apuestas"):
				_build_apuestas(vbox, sdef["apuestas"])
		vbox.add_child(HSeparator.new())

func _build_apuestas(vbox: VBoxContainer, apuestas: Array) -> void:
	var head := Label.new()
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

func _do_respec(sid: String) -> void:
	SaveManager.respec_sector(sid)
	_open_sectors()
	_refresh()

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
		_open_sectors()
		_refresh()

func _do_upgrade(sid: String, upg_id: String, cur_lvl: int, cost: Dictionary) -> void:
	if SaveManager.spend(cost):
		SaveManager.set_sector_level(sid, upg_id, cur_lvl + 1)
		SaveManager.save_game()
		_open_sectors()
		_refresh()

# ---------- Overlay: Desafíos (usado por GM_AUTOTEST) ----------

func _open_challenges() -> void:
	_build_overlay("DESAFÍOS", _build_challenges_content)

func _build_challenges_content(vbox: VBoxContainer) -> void:
	var s: Dictionary = SaveManager.data.get("stats", {})
	var stat_lbl := Label.new()
	stat_lbl.text = "Runs: %d    Victorias: %d    Muertes: %d" % [
		int(s.get("runs", 0)), int(s.get("wins", 0)), int(s.get("deaths", 0))]
	vbox.add_child(stat_lbl)
	vbox.add_child(HSeparator.new())
	var head := Label.new()
	head.add_theme_font_size_override("font_size", 18)
	head.text = "Personajes por desbloquear:"
	vbox.add_child(head)
	for cdef in GameData.characters:
		if SaveManager.is_character_unlocked(cdef["id"]):
			continue
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = "🔒 %s — %s  %s" % [cdef.get("name", "?"), cdef.get("unlock_desc", ""), _challenge_progress(cdef)]
		vbox.add_child(l)

# ---------- Overlay: Colección ----------

func _open_collection() -> void:
	_build_overlay("COLECCIÓN", _build_collection_content)

func _build_collection_content(vbox: VBoxContainer) -> void:
	var hint := Label.new()
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(0.7, 0.7, 0.7)
	hint.text = "Pasá el mouse por una ficha para leer su descripción. La vestimenta y algunos items todavía esperan su arte."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hint)
	_collection_section(vbox, "Armas", "weapons", GameData.weapons)
	_collection_section(vbox, "Artefactos", "artifacts", GameData.artifacts)
	_collection_section(vbox, "Vestimenta", "clothing", GameData.clothing)
	_collection_section(vbox, "Enemigos", "enemies", GameData.enemies)
	_collection_section(vbox, "Jefes", "bosses", GameData.bosses_list())

func _collection_section(vbox: VBoxContainer, title: String, cat: String, pool: Array) -> void:
	var found := 0
	for d in pool:
		if SaveManager.is_discovered(cat, str(d.get("id", ""))):
			found += 1
	var header := Label.new()
	header.add_theme_font_size_override("font_size", 18)
	header.text = "%s  (%d/%d)" % [title, found, pool.size()]
	vbox.add_child(header)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	for d in pool:
		flow.add_child(_collection_card(cat, d))
	vbox.add_child(flow)
	vbox.add_child(HSeparator.new())

## Ficha de colección: placeholder de imagen + nombre + descripción SOLO al hover.
func _collection_card(cat: String, d: Dictionary) -> Control:
	var id: String = str(d.get("id", ""))
	var found: bool = SaveManager.is_discovered(cat, id)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(132, 128)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.13, 0.16, 0.95)
	style.set_border_width_all(2)
	style.border_color = Color(0.35, 0.35, 0.4) if found else Color(0.22, 0.22, 0.25)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if found:
		card.tooltip_text = GameData.item_desc(cat, id)
	else:
		card.tooltip_text = "Todavía no lo descubriste. Aparecé con él jugando."

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	var img := Panel.new()
	img.custom_minimum_size = Vector2(0, 74)
	img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img_style := StyleBoxFlat.new()
	img_style.bg_color = Color(0.08, 0.08, 0.1) if found else Color(0.06, 0.06, 0.07)
	img_style.set_corner_radius_all(4)
	img.add_theme_stylebox_override("panel", img_style)
	var icon: Texture2D = GameData.collection_icon(cat, id)
	if found and icon != null:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 4; tr.offset_top = 4; tr.offset_right = -4; tr.offset_bottom = -4
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.add_child(tr)
	else:
		var qmark := Label.new()
		qmark.text = "🖼" if found else "?"
		qmark.modulate = Color(0.4, 0.4, 0.45)
		qmark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		qmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.add_child(qmark)
	v.add_child(img)

	var name_l := Label.new()
	Fonts.as_smallcaps(name_l)
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if found:
		name_l.text = str(d.get("name", id))
	else:
		name_l.text = "???"
		name_l.modulate = Color(0.5, 0.5, 0.5)
	v.add_child(name_l)

	return card

func _challenge_progress(cdef: Dictionary) -> String:
	var u: Dictionary = cdef.get("unlock", {})
	if str(u.get("type", "")) != "challenge":
		return ""
	var id: String = u.get("id", "")
	var need: int = int(u.get("need", 1))
	return "(%d/%d)" % [SaveManager.challenge(id), need]

# ---------- Capturas / helpers ----------

func _codex_shot() -> void:
	if OS.has_environment("GM_CODEX_ALL"):
		for e in GameData.enemies:
			SaveManager.discover("enemies", str(e.get("id", "")))
		for a in GameData.artifacts:
			SaveManager.discover("artifacts", str(a.get("id", "")))
		for w in GameData.weapons:
			SaveManager.discover("weapons", str(w.get("id", "")))
		for b in GameData.bosses_list():
			SaveManager.discover("bosses", str(b.get("id", "")))
	_open_collection()
	await get_tree().create_timer(0.5).timeout
	var sc := overlay.find_children("*", "ScrollContainer", true, false)
	if not sc.is_empty():
		var s: ScrollContainer = sc[0]
		var want_max := true
		var target := 0
		if OS.has_environment("GM_CODEX_SCROLL"):
			var raw := OS.get_environment("GM_CODEX_SCROLL")
			want_max = raw == "max"
			target = int(raw)
		for _k in 6:
			await get_tree().process_frame
			var sb := s.get_v_scroll_bar()
			s.scroll_vertical = int(sb.max_value) if want_max else target
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_CODEX"))
	print("SHOT codex saved")
	get_tree().quit()

func _sector_shot() -> void:
	_refresh()
	_open_sectors()
	await get_tree().create_timer(0.5).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SECTORSHOT"))
	print("SHOT sectores saved")
	get_tree().quit()

func _house_shot() -> void:
	await get_tree().create_timer(0.6).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_HOUSESHOT"))
	print("SHOT house saved")
	get_tree().quit()

## GM_LIVINGSHOT (Fase 26): captura el living limpio + cada hotspot resaltado por turno.
## El prefijo sale de GM_SHOT (lo setea capture.ps1) -> <base>_limpio/_0/_1/_2/_3.png.
func _living_shot() -> void:
	var base: String = OS.get_environment("GM_SHOT").trim_suffix(".png") if OS.has_environment("GM_SHOT") else "res://living"
	await get_tree().create_timer(0.6).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_limpio.png" % base)
	print("SHOT living limpio saved")
	# Resalta cada hotspot (fija su glow al máximo) y captura.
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
		print("SHOT living hotspot %d saved" % i)
	# Los dos overlays nuevos (personaje/dificultad y opciones) para verlos rendereados.
	for v in _hotspot_vis:                       # apaga los glows forzados antes de los overlays
		v["target"] = 0.0
		v["glow"].self_modulate.a = 0.0
		v["label"].self_modulate.a = 0.0
	for pair in [["pelear", "_open_pelear"], ["opciones", "_open_options"]]:
		call(str(pair[1]))
		await get_tree().create_timer(0.35).timeout
		for _f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_ovl_%s.png" % [base, str(pair[0])])
		print("SHOT living overlay %s saved" % str(pair[0]))
		_close_overlay()
		await get_tree().create_timer(0.25).timeout
	get_tree().quit()

func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%d %s" % [int(cost[k]), RES_NAME.get(k, k)])
	return ", ".join(parts)

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("living: no existe %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}
