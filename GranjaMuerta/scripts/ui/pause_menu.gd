## PauseMenu: menú de ESC. Pausa real del juego. Continuar / Opciones /
## Reiniciar run / Volver al menú / Cerrar. Las 3 destructivas piden confirmación.
extends CanvasLayer

enum Action { NONE, RESTART, HOUSE, QUIT }

var _pending: int = Action.NONE

@onready var main_panel: VBoxContainer = $Root/Main
@onready var confirm_panel: VBoxContainer = $Root/Confirm
@onready var options_panel: VBoxContainer = $Root/Options
@onready var confirm_label: Label = $Root/Confirm/Label

func _ready() -> void:
	visible = false
	_build_main()
	_build_confirm()
	_build_options()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			if confirm_panel.visible or options_panel.visible:
				_show_only(main_panel)   # ESC vuelve al menú principal
			else:
				_resume()
		elif not get_tree().paused and not GameState.run_over:
			_open()

func _open() -> void:
	get_tree().paused = true
	visible = true
	_show_only(main_panel)

func _resume() -> void:
	visible = false
	get_tree().paused = false

func _show_only(panel: Control) -> void:
	main_panel.visible = panel == main_panel
	confirm_panel.visible = panel == confirm_panel
	options_panel.visible = panel == options_panel

# ---------- Construcción ----------

func _build_main() -> void:
	_add_title(main_panel, "PAUSA")
	_add_button(main_panel, "Continuar", _resume)
	_add_button(main_panel, "Opciones", func(): _show_only(options_panel))
	_add_button(main_panel, "Reiniciar run", func(): _ask(Action.RESTART))
	_add_button(main_panel, "Volver al menú", func(): _ask(Action.HOUSE))
	_add_button(main_panel, "Cerrar el juego", func(): _ask(Action.QUIT))

func _build_confirm() -> void:
	confirm_label.text = ""
	_add_button(confirm_panel, "Sí, estoy seguro", _do_pending)
	_add_button(confirm_panel, "No, volver", func(): _show_only(main_panel))

func _build_options() -> void:
	_add_title(options_panel, "OPCIONES")
	var fs := CheckButton.new()
	fs.text = "Pantalla completa"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	options_panel.add_child(fs)
	var vol_lbl := Label.new()
	vol_lbl.text = "Volumen"
	options_panel.add_child(vol_lbl)
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	vol.custom_minimum_size = Vector2(260, 0)
	vol.value_changed.connect(func(v): AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001))))
	options_panel.add_child(vol)
	_add_button(options_panel, "Volver", func(): _show_only(main_panel))

# ---------- Acciones ----------

func _ask(action: int) -> void:
	_pending = action
	confirm_label.text = "¿Seguro? Vas a perder el progreso de esta run."
	_show_only(confirm_panel)

func _do_pending() -> void:
	get_tree().paused = false
	match _pending:
		Action.RESTART:
			get_tree().reload_current_scene()
		Action.HOUSE:
			get_tree().change_scene_to_file("res://scenes/house/House.tscn")
		Action.QUIT:
			get_tree().quit()

func _add_title(parent: Control, text: String) -> void:
	var l := Label.new()
	Fonts.as_display(l)   # PAUSA / OPCIONES: títulos de menú → display rústica
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)

func _add_button(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280, 44)
	b.pressed.connect(cb)
	parent.add_child(b)
