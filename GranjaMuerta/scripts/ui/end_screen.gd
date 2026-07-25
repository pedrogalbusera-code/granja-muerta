## EndScreen: victoria/derrota con resumen de la run + recursos meta ganados.
extends CanvasLayer

@onready var title_label: Label = $Root/Panel/VBox/Title
@onready var summary_label: Label = $Root/Panel/VBox/Summary
@onready var resources_label: Label = $Root/Panel/VBox/Resources
@onready var restart_button: Button = $Root/Panel/VBox/Buttons/RestartButton
@onready var house_button: Button = $Root/Panel/VBox/Buttons/HouseButton

func _ready() -> void:
	Fonts.as_display(title_label)   # ¡VICTORIA! / MORISTE → display rústica
	Fonts.ink_outline(title_label, 5)
	restart_button.pressed.connect(_restart)
	house_button.pressed.connect(_to_house)
	visible = false

func show_summary(victory: bool) -> void:
	get_tree().paused = true
	visible = true
	if victory:
		title_label.text = "¡VICTORIA!"
		title_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.55))
	else:
		title_label.text = "MORISTE"
		title_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	summary_label.text = "Ronda alcanzada:  %d / %d\nKills:  %d\nOro total:  %d\nNivel:  %d" % [
		GameState.current_wave, GameState.total_waves,
		GameState.kills, GameState.total_gold_earned, GameState.level]

	var g: Dictionary = Meta.run_gained
	var res := "Ganaste:  +%d Materiales   +%d Semillas   +%d Reliquias" % [
		int(g.get("materiales", 0)), int(g.get("semillas", 0)), int(g.get("reliquias", 0))]
	if not Meta.newly_unlocked.is_empty():
		var names: Array[String] = []
		for id in Meta.newly_unlocked:
			names.append(GameData.character_def(id).get("name", id))
		res += "\n★ ¡Desbloqueaste: %s!" % ", ".join(names)
	resources_label.text = res

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_restart()

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _to_house() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/house/House.tscn")
