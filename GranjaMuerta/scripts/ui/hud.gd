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
# La reliquia de jefe ahora usa el popup rico de pickup_notice (foto + qué suma),
# igual que los drops de élite. Ya no duplicamos con un mensaje central.
	EventBus.tier_activated.connect(func(t):
		if OS.has_environment("GM_SHOT"): return   # en capturas el banner se congela (pausa)
		_show_message(t, Color(0.7, 1.0, 0.5), false, 2.0))
	EventBus.pickup_notice.connect(_on_pickup_notice)
	_build_pickup_popup()
	EventBus.wave_started.connect(func(_n, _t): _reset_fps())
	EventBus.wave_ended.connect(_log_fps)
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
	_show_message("RONDA %d" % index, Color.WHITE, false)

var _pickup_popup: PanelContainer
var _pickup_icon: TextureRect
var _pickup_label: Label
var _pickup_detail: Label

## Mini-popup "¡Agarraste: X!" con ícono (F10-9), 2 seg.
func _build_pickup_popup() -> void:
	_pickup_popup = PanelContainer.new()
	_pickup_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_pickup_popup.offset_top = 96
	_pickup_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pickup_popup.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.16, 0.9)
	style.set_border_width_all(2)
	style.border_color = Color(0.6, 0.85, 1.0)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	_pickup_popup.add_theme_stylebox_override("panel", style)
	# Título arriba ("¡Agarraste: X!"), y debajo foto + qué suma (stats/categorías).
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_pickup_popup.add_child(vb)
	_pickup_label = Label.new()
	_pickup_label.add_theme_font_size_override("font_size", 17)
	_pickup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_pickup_label)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	_pickup_icon = TextureRect.new()
	_pickup_icon.custom_minimum_size = Vector2(48, 48)
	_pickup_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(_pickup_icon)
	_pickup_detail = Label.new()
	_pickup_detail.add_theme_font_size_override("font_size", 13)
	_pickup_detail.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	_pickup_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(_pickup_detail)
	$Root.add_child(_pickup_popup)

func _on_pickup_notice(name: String, icon: Texture2D, detail: String = "") -> void:
	if _pickup_popup == null:
		return
	_pickup_label.text = "¡Agarraste: %s!" % name
	_pickup_icon.texture = icon
	_pickup_icon.visible = icon != null   # sin foto (vestimenta sin arte): centra el texto
	_pickup_detail.text = detail
	_pickup_detail.visible = detail != ""
	_pickup_popup.visible = true
	_pickup_popup.modulate = Color(1, 1, 1, 1)
	var tw := _pickup_popup.create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(_pickup_popup, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): _pickup_popup.visible = false)

func _show_message(text: String, color: Color, persistent: bool, duration: float = MSG_DURATION) -> void:
	message.text = text
	message.modulate = color
	message.visible = true
	_msg_timer = 0.0 if persistent else duration
