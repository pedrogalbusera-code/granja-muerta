## LevelUpMenu: al subir de nivel pausa el juego y ofrece 4 mejoras aleatorias
## (ponderadas, desde data/level_upgrades.json). Elegís una y sigue.
extends CanvasLayer

signal upgrade_chosen(values: Dictionary)

const OPTION_COUNT := 4

@onready var options_box: VBoxContainer = $Root/Panel/VBox/Options

var auto_test: bool = false   # headless: elige la primera opción sola

func open() -> void:
	visible = true
	_populate()
	if auto_test:
		call_deferred("_auto_choose")

func _auto_choose() -> void:
	if options_box.get_child_count() > 0:
		options_box.get_child(0).pressed.emit()

func close() -> void:
	visible = false

func _populate() -> void:
	for c in options_box.get_children():
		c.queue_free()
	for opt in _pick_options(OPTION_COUNT):
		options_box.add_child(_make_button(opt))

func _make_button(opt: Dictionary) -> Button:
	var b := Button.new()
	var stats: Dictionary = opt.get("stats", {})
	b.text = "%s\n%s" % [opt.get("name", "?"), GameData.describe_stats(stats)]
	b.custom_minimum_size = Vector2(360, 64)
	b.add_theme_font_size_override("font_size", 18)
	var col := Color(opt.get("color", "#ffffff"))
	b.add_theme_color_override("font_color", col)
	b.pressed.connect(func(): upgrade_chosen.emit(stats))
	return b

## Selección ponderada sin repetición.
func _pick_options(n: int) -> Array:
	var pool: Array = GameData.level_upgrades.duplicate()
	var picked: Array = []
	while picked.size() < n and not pool.is_empty():
		var total := 0.0
		for it in pool:
			total += float(it.get("weight", 1.0))
		var r := randf() * total
		var idx := 0
		for i in pool.size():
			r -= float(pool[i].get("weight", 1.0))
			if r <= 0.0:
				idx = i
				break
		picked.append(pool[idx])
		pool.remove_at(idx)
	return picked
