## House: el hub de meta-progresión. Selección de personaje/dificultad, acceso a
## sectores (mejoras) y desafíos, y los personajes desbloqueados poblando la casa.
extends Control

const RES_NAME := { "materiales": "Materiales", "semillas": "Semillas", "reliquias": "Reliquias" }
const CHAR_COLOR := {
	"granjero": Color(0.25, 0.55, 0.95), "policia": Color(0.3, 0.4, 0.8),
	"hijo": Color(0.4, 0.8, 0.9), "vaca": Color(0.9, 0.9, 0.85),
}

var selected_char: String = "granjero"
var selected_diff: int = 1

@onready var resources_label: Label = $Resources
@onready var char_box: VBoxContainer = $CharPanel/CharBox
@onready var info_label: Label = $Info
@onready var diff_box: HBoxContainer = $Bottom/DiffBox
@onready var diff_label: Label = $Bottom/DiffLabel
@onready var play_button: Button = $Bottom/PlayButton
@onready var sectors_button: Button = $Bottom/SectorsButton
@onready var challenges_button: Button = $Bottom/ChallengesButton
@onready var collection_button: Button = $Bottom/CollectionButton
@onready var spots: Control = $Spots
@onready var overlay: Control = $Overlay

func _ready() -> void:
	# Título del juego en la pantalla de inicio → Smokum (western), su ÚNICO uso.
	$Title.text = "LA GRANJA MUERTA"
	Fonts.as_game_title($Title)
	selected_char = str(SaveManager.data.get("selected_character", "granjero"))
	selected_diff = int(SaveManager.data.get("selected_difficulty", 1))
	if not SaveManager.is_character_unlocked(selected_char):
		selected_char = "granjero"
	# GM_CHAR (Fase 25): fuerza el personaje para las capturas, sin importar el unlock.
	if OS.has_environment("GM_CHAR"):
		selected_char = OS.get_environment("GM_CHAR")
	if not SaveManager.is_sector_built("sotano"):
		GameState.apuestas.clear()
	play_button.pressed.connect(_on_play)
	sectors_button.pressed.connect(_open_sectors)
	challenges_button.pressed.connect(_open_challenges)
	collection_button.pressed.connect(_open_collection)
	_build_char_buttons()
	_refresh()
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
	elif OS.has_environment("GM_ENEMYTEST") or OS.has_environment("GM_BOSSTEST") or OS.has_environment("GM_WEAPONTEST") or OS.has_environment("GM_DMGTEST") or OS.has_environment("GM_FPSTEST") or OS.has_environment("GM_CARDTEST") or OS.has_environment("GM_SHOPICONTEST") or OS.has_environment("GM_SHOT"):
		# GM_CARDTEST y los captures GM_SHOT (arena/tienda/build/fin) corren DENTRO de Main
		# (main.gd), igual que los tests de arena: la casa navega sola a Main con una run ya
		# inicializada (GameState.player válido). Bootear Main.tscn suelto deja la run a medio
		# armar y _screenshot_run se cuelga esperando al jugador.
		overlay.visible = false
		call_deferred("_on_play")
	# GM_CODEX (Fase 11): abre la COLECCIÓN y guarda una captura de las fichas.
	# GM_CODEX_ALL=1 descubre todo primero (si no, solo se ven las fichas "?").
	if OS.has_environment("GM_CODEX"):
		call_deferred("_codex_shot")
	# GM_HOUSESHOT (Fase 16-8): captura la pantalla de la casa (selección de dificultad
	# con estados bloqueada/desbloqueada + requisitos).
	if OS.has_environment("GM_HOUSESHOT"):
		call_deferred("_house_shot")
	# GM_SECTORSHOT (Fase 18): abre el panel de SECTORES con algo de recursos para
	# ver los costos nuevos (curva geométrica) y qué se puede pagar.
	if OS.has_environment("GM_SECTORSHOT"):
		SaveManager.add_resource("materiales", 37)
		SaveManager.add_resource("semillas", 3)
		SaveManager.add_resource("reliquias", 2)
		call_deferred("_sector_shot")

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
	# Scrollear a la posición pedida. Con GM_CODEX_SCROLL="max" (o un número muy grande)
	# baja hasta el fondo (sección JEFES, la última). El layout con imágenes tarda en
	# asentarse, así que fijamos el scroll VARIAS veces contra el max_value real.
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
	_refresh()          # que el contador de recursos de arriba muestre lo agregado
	_open_sectors()
	await get_tree().create_timer(0.5).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SECTORSHOT"))
	print("SHOT sectores saved")
	get_tree().quit()

func _house_shot() -> void:
	await get_tree().create_timer(0.5).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_HOUSESHOT"))
	print("SHOT house saved (max_dif granjero=%d)" % SaveManager.max_difficulty("granjero"))
	get_tree().quit()

func _refresh() -> void:
	var r: Dictionary = SaveManager.resources()
	resources_label.text = "Materiales %d    Semillas %d    Reliquias %d" % [
		int(r.get("materiales", 0)), int(r.get("semillas", 0)), int(r.get("reliquias", 0))]
	var cdef := GameData.character_def(selected_char)
	info_label.text = "%s\n%s" % [cdef.get("name", "?"), cdef.get("passive_desc", "")]
	_refresh_char_buttons()
	_build_diff_buttons()
	_build_spots()

# ---------- Personajes ----------

func _build_char_buttons() -> void:
	for c in char_box.get_children():
		c.queue_free()
	for cdef in GameData.characters:
		var id: String = cdef["id"]
		var b := Button.new()
		b.custom_minimum_size = Vector2(260, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if SaveManager.is_character_unlocked(id):
			b.text = cdef.get("name", id)
			b.pressed.connect(func(): _select_char(id))
		else:
			b.text = "🔒 %s — %s" % [cdef.get("name", id), cdef.get("unlock_desc", "")]
			b.disabled = true
		char_box.add_child(b)

func _refresh_char_buttons() -> void:
	var i := 0
	for cdef in GameData.characters:
		var b: Button = char_box.get_child(i)
		var id: String = cdef["id"]
		if SaveManager.is_character_unlocked(id):
			b.modulate = Color(1, 1, 0.6) if id == selected_char else Color.WHITE
		i += 1

func _select_char(id: String) -> void:
	selected_char = id
	selected_diff = mini(selected_diff, SaveManager.max_difficulty(id))
	_refresh()

# ---------- Dificultad ----------

func _build_diff_buttons() -> void:
	for c in diff_box.get_children():
		c.queue_free()
	var max_d := SaveManager.max_difficulty(selected_char)
	var char_name: String = str(GameData.character_def(selected_char).get("name", selected_char))
	for d in range(1, 7):
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		if d <= max_d:
			# DESBLOQUEADA: clickeable; la seleccionada resalta en amarillo.
			b.text = str(d)
			b.modulate = Color(1, 1, 0.6) if d == selected_diff else Color.WHITE
			b.tooltip_text = "Dificultad %d — desbloqueada" % d
			var dd := d
			b.pressed.connect(func(): _select_diff(dd))
		else:
			# BLOQUEADA: candado + gris + CÓMO se consigue (tooltip por hover).
			b.text = "🔒\n%d" % d
			b.add_theme_font_size_override("font_size", 12)
			b.disabled = true
			b.modulate = Color(0.55, 0.55, 0.6)
			if d == max_d + 1:
				b.tooltip_text = "Ganá la dificultad %d con %s para desbloquear la %d." % [max_d, char_name, d]
			else:
				b.tooltip_text = "Primero desbloqueá la dificultad %d (ganá la %d)." % [d - 1, d - 2]
		diff_box.add_child(b)
	# Requisito SIEMPRE visible (no solo en hover) de la próxima dificultad a abrir.
	if max_d >= 6:
		diff_label.text = "Dificultad ✓ (todas desbloqueadas con %s)" % char_name
	else:
		diff_label.text = "Dificultad — 🔒 Dif %d: ganá la Dif %d con %s" % [max_d + 1, max_d, char_name]

func _select_diff(d: int) -> void:
	selected_diff = d
	_build_diff_buttons()

# ---------- Personajes en la casa ----------

func _build_spots() -> void:
	for c in spots.get_children():
		c.queue_free()
	var idx := 0
	for cdef in GameData.characters:
		var id: String = cdef["id"]
		# El seleccionado no aparece (se está "preparando").
		if id == selected_char or not SaveManager.is_character_unlocked(id):
			continue
		var fig := ColorRect.new()
		fig.color = CHAR_COLOR.get(id, Color.GRAY)
		fig.custom_minimum_size = Vector2(30, 44)
		fig.size = Vector2(30, 44)
		fig.position = Vector2(760 + idx * 90, 300)
		var lbl := Label.new()
		lbl.text = cdef.get("name", id)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.position = Vector2(760 + idx * 90 - 10, 348)
		spots.add_child(fig)
		spots.add_child(lbl)
		idx += 1

# ---------- Jugar ----------

func _on_play() -> void:
	SaveManager.data["selected_character"] = selected_char
	SaveManager.data["selected_difficulty"] = selected_diff
	SaveManager.save_game()
	GameState.character_id = selected_char
	GameState.difficulty = selected_diff
	# Capturas: GM_DIFF manda sobre la dificultad seleccionada, así los shots que
	# arrancan por la casa (jefes, oleadas) toman la iluminación pedida (ej. noche dif 6).
	if OS.has_environment("GM_DIFF"):
		GameState.difficulty = clampi(int(OS.get_environment("GM_DIFF")), 1, 6)
	get_tree().change_scene_to_file("res://scenes/main/Main.tscn")

# ---------- Overlay: Sectores ----------

func _open_sectors() -> void:
	_build_overlay("SECTORES — Reconstruí la granja", _build_sectors_content)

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
			# Sótano: las 4 Apuestas apilables.
			if sdef.has("apuestas"):
				_build_apuestas(vbox, sdef["apuestas"])
		var sep := HSeparator.new()
		vbox.add_child(sep)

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

# ---------- Overlay: Desafíos ----------

func _open_challenges() -> void:
	_build_overlay("DESAFÍOS Y COLECCIÓN", _build_challenges_content)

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
	_collection_section(vbox, "Jefes", "bosses", GameData.bosses_list())   # Fase JEFES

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

	# Espacio reservado para la imagen (placeholder).
	var img := Panel.new()
	img.custom_minimum_size = Vector2(0, 74)
	img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img_style := StyleBoxFlat.new()
	img_style.bg_color = Color(0.08, 0.08, 0.1) if found else Color(0.06, 0.06, 0.07)
	img_style.set_corner_radius_all(4)
	img.add_theme_stylebox_override("panel", img_style)
	# Ícono/sprite del item si ya tiene arte (armas Fase 10; artefactos y enemigos
	# Fase 11). La vestimenta sigue sin arte -> placeholder.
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
	Fonts.as_smallcaps(name_l)   # nombre de la ficha de colección → versalitas (compactas)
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

# ---------- Overlay genérico ----------

func _build_overlay(title: String, content_fn: Callable) -> void:
	for c in overlay.get_children():
		c.queue_free()
	overlay.visible = true

	var dim := ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0, 0, 0, 0.75)
	overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -380
	panel.offset_top = -280
	panel.offset_right = 380
	panel.offset_bottom = 280
	overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header := Label.new()
	header.add_theme_font_size_override("font_size", 24)
	header.text = title
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 440)
	vbox.add_child(scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	content_fn.call(content)

	var close := Button.new()
	close.text = "Cerrar"
	close.custom_minimum_size = Vector2(140, 40)
	close.pressed.connect(func(): overlay.visible = false)
	vbox.add_child(close)

# ---------- Helpers ----------

func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%d %s" % [int(cost[k]), RES_NAME.get(k, k)])
	return ", ".join(parts)
