## HUD: muestra HP, oro, ronda, nivel/XP y timer. Se alimenta 100% del EventBus.
extends CanvasLayer

const XP_BAR_WIDTH := 300.0
const MSG_DURATION := 1.6

@onready var hp_label: Label = $Root/TopBar/HPLabel
@onready var wave_label: Label = $Root/TopBar/WaveLabel
@onready var gold_label: Label = $Root/TopBar/GoldLabel
@onready var level_label: Label = $Root/TopBar/LevelLabel
@onready var timer_label: Label = $Root/TimerLabel
@onready var xp_fill: ColorRect = $Root/XPBarBG/XPFill
@onready var message: Label = $Root/Message
@onready var boss_name: Label = $Root/BossName
@onready var boss_bar_bg: ColorRect = $Root/BossBarBG
@onready var boss_fill: ColorRect = $Root/BossBarBG/BossFill
@onready var fps_label: Label = $Root/FpsLabel

const BOSS_BAR_WIDTH := 560.0
const FPS_LOG_PATH := "user://fps_log.txt"

var _fps_min: float = 9999.0
var _fps_sum: float = 0.0
var _fps_frames: int = 0

var _msg_timer: float = 0.0

func _ready() -> void:
	EventBus.player_health_changed.connect(_on_hp)
	EventBus.gold_changed.connect(_on_gold)
	EventBus.xp_changed.connect(_on_xp)
	EventBus.level_up.connect(func(l): level_label.text = "Nivel %d" % l)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_health_changed.connect(_on_boss_health)
	EventBus.boss_died.connect(_on_boss_died)
	EventBus.event_started.connect(func(n): _show_message("¡%s!" % n, Color(0.7, 0.85, 1.0), false))
# La reliquia de jefe usa la tarjeta rica de pickup_notice (imagen + qué hace +
# costo + humor), igual que los drops de élite. Ya no duplicamos con mensaje central.
	EventBus.tier_activated.connect(func(t):
		if OS.has_environment("GM_SHOT"): return   # en capturas el banner se congela (pausa)
		_show_message(t, Color(0.7, 1.0, 0.5), false, 2.0))
	EventBus.pickup_notice.connect(_on_pickup_notice)
	_build_pickup_popup()
	EventBus.wave_started.connect(func(_n, _t): _reset_fps())
	EventBus.wave_ended.connect(_log_fps)
	EventBus.wave_ended.connect(_on_wave_ended_banner)
	# Títulos sobre el mundo (nombre de jefe + banner central) → display rústica, con
	# contorno de tinta para leerse sobre la arena. El banner reusa un solo Label para
	# RONDA/tier/eventos: la fuente se decide por llamada en _show_message.
	Fonts.as_display(boss_name)
	Fonts.ink_outline(boss_name, 4)
	Fonts.ink_outline(message, 5)
	message.visible = false
	boss_name.visible = false
	boss_bar_bg.visible = false
	gold_label.text = "Oro  0"
	level_label.text = "Nivel 1"
	_set_xp_fill(0, 5)

func _process(delta: float) -> void:
	timer_label.text = "%0.1f" % GameState.wave_time_left
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0 and not GameState.run_over:
			message.visible = false

	# Muestreo de FPS (mín/prom por ronda).
	var fps := Engine.get_frames_per_second()
	_fps_frames += 1
	_fps_sum += fps
	if fps < _fps_min:
		_fps_min = fps
	if fps_label.visible:
		fps_label.text = "FPS: %d (min %d)" % [fps, int(_fps_min)]

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fps"):
		fps_label.visible = not fps_label.visible

func _reset_fps() -> void:
	_fps_min = 9999.0
	_fps_sum = 0.0
	_fps_frames = 0

## Cartel de fin de ronda (2s). En la ronda FINAL manda la pantalla de victoria; en
## capturas el banner se congela por la pausa (igual que el popup de tier).
func _on_wave_ended_banner(wave: int) -> void:
	if wave >= GameState.total_waves or OS.has_environment("GM_SHOT"):
		return
	_show_message("RONDA COMPLETADA", Color(1.0, 0.86, 0.4), false, 2.0, Fonts.display)

func _log_fps(wave: int) -> void:
	if _fps_frames <= 0:
		return
	var avg := _fps_sum / float(_fps_frames)
	var line := "Ronda %d (dif %d): FPS min=%d prom=%d\n" % [wave, GameState.difficulty, int(_fps_min), int(avg)]
	var f := FileAccess.open(FPS_LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(FPS_LOG_PATH) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_string(line)
		f.close()

func _on_hp(current: float, max_hp: float) -> void:
	hp_label.text = "HP  %d / %d" % [ceili(maxf(current, 0.0)), int(max_hp)]

func _on_gold(amount: int) -> void:
	gold_label.text = "Oro  %d" % amount

func _on_xp(current: int, needed: int, level: int) -> void:
	level_label.text = "Nivel %d" % level
	_set_xp_fill(current, needed)

func _set_xp_fill(current: int, needed: int) -> void:
	var ratio: float = clampf(float(current) / float(maxi(needed, 1)), 0.0, 1.0)
	xp_fill.size.x = XP_BAR_WIDTH * ratio

func _on_boss_spawned(bname: String, _max_hp: float) -> void:
	boss_name.text = bname
	boss_name.visible = true
	boss_bar_bg.visible = true
	boss_fill.size.x = BOSS_BAR_WIDTH

func _on_boss_health(current: float, max_hp: float) -> void:
	boss_fill.size.x = BOSS_BAR_WIDTH * clampf(current / maxf(max_hp, 1.0), 0.0, 1.0)

func _on_boss_died() -> void:
	boss_name.visible = false
	boss_bar_bg.visible = false

func _on_wave_started(index: int, total: int) -> void:
	wave_label.text = "Ronda  %d / %d" % [index, total]
	# "RONDA X" es un TÍTULO → display rústica. El tier/evento siguen en Sans (más texto).
	_show_message("RONDA %d" % index, Color.WHITE, false, MSG_DURATION, Fonts.display)

const PICKUP_W := 360.0            # ancho fijo: el texto envuelve, no se estira ni tapa el centro
const PICKUP_EMBLEM := 128.0       # ícono/emblema grande (cuadro FIJO, ver _pickup_icon)

var _pickup_popup: PanelContainer
var _pickup_style: StyleBoxFlat
var _pickup_name: Label
var _pickup_icon: TextureRect
var _pickup_emblem: Panel          # placeholder cuando el item no tiene arte todavía
var _pickup_emblem_glyph: Label
var _pickup_effect: Label
var _pickup_cost: Label
var _pickup_flavor: Label

## Tarjeta de pickup (F19): imagen grande + nombre + qué hace + costo + humor.
## Se alimenta de un Dictionary {title, icon, effect, cost, flavor, accent}.
func _build_pickup_popup() -> void:
	_pickup_popup = PanelContainer.new()
	_pickup_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_pickup_popup.offset_top = 56      # bien arriba: la tarjeta no debe llegar al jugador (centro)
	_pickup_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pickup_popup.visible = false
	_pickup_style = StyleBoxFlat.new()
	_pickup_style.bg_color = Color(0.08, 0.1, 0.14, 0.92)
	_pickup_style.set_border_width_all(2)
	_pickup_style.border_color = Color(0.6, 0.85, 1.0)
	_pickup_style.set_corner_radius_all(8)
	_pickup_style.set_content_margin_all(12)
	_pickup_popup.add_theme_stylebox_override("panel", _pickup_style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_pickup_popup.add_child(vb)

	# Nombre (color de rareza/rango, con contorno para despegarlo del combate).
	_pickup_name = _mk_label(19, Color.WHITE)
	Fonts.as_smallcaps(_pickup_name)   # versalitas: mismo rol que el nombre en la carta
	_pickup_name.add_theme_constant_override("outline_size", 4)
	_pickup_name.add_theme_color_override("font_outline_color", Fonts.INK_OUTLINE)
	vb.add_child(_pickup_name)

	# Imagen grande: ícono real si existe; si no, un emblema tintado (rombo, como el drop).
	var iconbox := CenterContainer.new()
	iconbox.custom_minimum_size = Vector2(PICKUP_W, PICKUP_EMBLEM)
	vb.add_child(iconbox)
	_pickup_icon = TextureRect.new()
	_pickup_icon.custom_minimum_size = Vector2(PICKUP_EMBLEM, PICKUP_EMBLEM)
	_pickup_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# EXPAND_IGNORE_SIZE: sin esto el TextureRect pide el tamaño NATIVO del PNG
	# (los íconos son ~400px) y la tarjeta crece hasta tapar el combate. Así el
	# cuadro queda fijo en PICKUP_EMBLEM y el arte se encoge dentro conservando aspecto.
	_pickup_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pickup_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pickup_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	iconbox.add_child(_pickup_icon)
	_pickup_emblem = Panel.new()
	_pickup_emblem.custom_minimum_size = Vector2(PICKUP_EMBLEM, PICKUP_EMBLEM)
	iconbox.add_child(_pickup_emblem)
	_pickup_emblem_glyph = Label.new()
	_pickup_emblem_glyph.text = "◆"
	_pickup_emblem_glyph.add_theme_font_size_override("font_size", int(PICKUP_EMBLEM * 0.45))
	_pickup_emblem_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_emblem_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pickup_emblem_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pickup_emblem.add_child(_pickup_emblem_glyph)

	# Línea 1: qué hace (clara, brillante). Línea 2: costo (rojo suave). Línea 3: humor (tenue).
	_pickup_effect = _mk_label(15, Color(0.82, 0.95, 0.85))
	vb.add_child(_pickup_effect)
	_pickup_cost = _mk_label(14, Color(1.0, 0.62, 0.55))
	vb.add_child(_pickup_cost)
	_pickup_flavor = _mk_label(12, Color(0.66, 0.7, 0.8))
	Fonts.as_body_italic(_pickup_flavor)   # humor/flavor: itálica del serif de lectura
	vb.add_child(_pickup_flavor)

	$Root.add_child(_pickup_popup)

## Label centrado que envuelve dentro del ancho fijo de la tarjeta.
func _mk_label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(PICKUP_W, 0)
	return l

## Primera oración del humor, acotada para que la tarjeta no crezca de más.
func _short_flavor(text: String) -> String:
	if text == "":
		return ""
	var t := text.strip_edges()
	var dot := t.find(". ")
	if dot > 0 and dot < 96:
		t = t.substr(0, dot + 1)
	if t.length() > 104:
		t = t.substr(0, 101).strip_edges() + "…"
	return t

func _on_pickup_notice(card: Dictionary) -> void:
	if _pickup_popup == null:
		return
	var accent: Color = card.get("accent", Color(0.6, 0.85, 1.0))
	var icon: Texture2D = card.get("icon", null)
	_pickup_name.text = str(card.get("title", "?"))
	_pickup_name.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.35))
	_pickup_style.border_color = accent
	# Imagen: real si hay arte; si no, emblema tintado.
	_pickup_icon.texture = icon
	_pickup_icon.visible = icon != null
	_pickup_emblem.visible = icon == null
	if icon == null:
		var emb := StyleBoxFlat.new()
		emb.bg_color = accent.darkened(0.35)
		emb.set_border_width_all(2)
		emb.border_color = accent
		emb.set_corner_radius_all(10)
		_pickup_emblem.add_theme_stylebox_override("panel", emb)
		_pickup_emblem_glyph.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.5))
	_pickup_effect.text = str(card.get("effect", ""))
	var cost := str(card.get("cost", ""))
	_pickup_cost.text = "Costo: " + cost
	_pickup_cost.visible = cost != ""
	var flavor := _short_flavor(str(card.get("flavor", "")))
	_pickup_flavor.text = flavor
	_pickup_flavor.visible = flavor != ""
	_pickup_popup.visible = true
	_pickup_popup.modulate = Color(1, 1, 1, 1)
	var tw := _pickup_popup.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(_pickup_popup, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): _pickup_popup.visible = false)

func _show_message(text: String, color: Color, persistent: bool, duration: float = MSG_DURATION, font: Font = null) -> void:
	# La fuente se decide por llamada: los títulos (RONDA) pasan Fonts.display; el resto
	# (tier/evento, más largos) van en la default Sans. Reseteamos si no se pide una.
	if font != null:
		message.add_theme_font_override("font", font)
	else:
		message.remove_theme_font_override("font")
	message.text = text
	message.modulate = color
	message.visible = true
	_msg_timer = 0.0 if persistent else duration
