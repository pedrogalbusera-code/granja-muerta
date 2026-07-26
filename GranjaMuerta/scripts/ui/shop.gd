## Shop: tienda entre rondas. Vende ARMAS (con rango de una rueda que mejora con
## nivel+suerte) y mejoras de stats. Favorece las categorías ya equipadas.
## Fase 8: tooltips por slot y por categoría, resaltado de escalón al hover,
## panel de VENDER/COMBINAR armas, slot extra y reroll gratis del Reloj del Patrón.
extends CanvasLayer

signal continue_pressed

const BASE_SLOTS := 4
const MAX_SLOTS := 5                 # 4 + 1 del Reloj del Patrón

# --- Naipe (Fase 11) ---
const CARD_W := 176
const CARD_H := 260     # alto de naipe (~2:3, como el naipe español real)
const CARD_TEX: Texture2D = preload("res://assets/ui/carta_naipe.png")
# F16-1: placeholder digno para armas/artefactos sin arte todavía (los 17 items
# argentinos que esperan fotos de Lau + cuernos/fusil_asalto). Mejor que el hueco.
const ICON_PLACEHOLDER: Texture2D = preload("res://assets/ui/icono_placeholder.png")
const INK := Color(0.16, 0.12, 0.09)          # tinta sobre papel crema
const INK_SOFT := Color(0.34, 0.27, 0.20)
const REROLL_BASE := 3
const REROLL_GROWTH := 2
const WEAPON_CHANCE := 0.45          # prob. de que un slot ofrezca arma
const WEAPON_CHANCE_FULL := 0.15     # si ya tenés 6 armas
const ARTIFACT_WINDOW := 0.32        # ventana para artefactos (después de armas)
const CATEGORY_FAVOR := 0.6          # cuánto favorece cada item de tu categoría

const RARITY_COLOR := {
	"common": Color(0.82, 0.82, 0.82),
	"rare": Color(0.35, 0.62, 1.0),
	"epic": Color(0.78, 0.42, 0.96),
	"legendary": Color(1.0, 0.6, 0.15),
	"boss_relic": Color(1.0, 0.82, 0.3),
}
const RARITY_NAME := { "common": "Común", "rare": "Raro", "epic": "Épico", "legendary": "Legendario", "boss_relic": "Reliquia de jefe" }

var _slots: Array = [null, null, null, null, null]
var _locked: Array = [false, false, false, false, false]
var _reroll_count: int = 0
var _free_reroll_used: bool = false
var auto_test: bool = false

var _slot_panels: Array = []
var _name_labels: Array = []
var _sub_labels: Array = []
var _desc_labels: Array = []
var _buy_buttons: Array = []
var _lock_buttons: Array = []
var _icons: Array = []          # TextureRect del ícono del item por slot
var _illness_marks: Array = []  # Label ☠ por slot (marca de Enfermedad)
var _rank_labels: Array = []    # [emblema] esquina: número de rango / pip de rareza
var _papers: Array = []         # TextureRect del MARCO de arte (Fase 18) por slot
var _type_badges: Array = []    # Label del tipo (arma/artefacto/item) por slot
var _body_boxes: Array = []     # VBox de contenido (stats/botones) por slot

# --- Marcos de arte de carta (Fase 18): reemplazan el filete/adornos dibujados ---
const RANK_KEY := ["tierra", "cobre", "plata", "oro", "esmeralda", "rubi"]   # rango 1..6 -> plantilla
const BTN_H := 42.0             # alto reservado abajo del body para Comprar + Lock
var _marcos: Dictionary = {}    # key (rareza/rango) -> Texture2D del marco
var _layouts: Dictionary = {}   # key -> { name/icon/body: rect en fracciones del naipe }
var _show_corner_rank := false  # número de rango en esquina: OFF por defecto (el MARCO ya
                                # comunica rango/rareza y el número pisa las gemas/adornos).
                                # GM_RANKCORNER lo re-enciende para comparar.

var _detail: RichTextLabel      # panel de detalle (hover, funciona en pausa)

var _active_synergies: Array = []          # última lista de categorías activas
var _synergy_labels: Dictionary = {}       # cid -> Label (para resaltar)
var _hover_highlight: Array = []           # cids resaltados por el slot bajo el mouse

@onready var slots_box: HBoxContainer = $Root/Panel/VBox/SlotsBox
@onready var gold_label: Label = $Root/Panel/VBox/TopBar/GoldLabel
@onready var title_label: Label = $Root/Panel/VBox/TopBar/TitleLabel
@onready var synergy_box: HBoxContainer = $Root/Panel/VBox/SynergyBox
@onready var reroll_button: Button = $Root/Panel/VBox/BottomBar/RerollButton
@onready var continue_button: Button = $Root/Panel/VBox/BottomBar/ContinueButton
@onready var vbox: VBoxContainer = $Root/Panel/VBox

var _weapons_title: Label
var _weapons_box: VBoxContainer

var _tier_popup: Label

func _ready() -> void:
	_load_frames()
	_build_slots()
	_build_detail()
	_build_weapons_panel()
	_build_tier_popup()
	reroll_button.pressed.connect(_on_reroll)
	continue_button.pressed.connect(func(): continue_pressed.emit())
	EventBus.gold_changed.connect(func(_g): if visible: _refresh())
	EventBus.synergies_changed.connect(func(active): if visible: _refresh_synergies(active))
	EventBus.tier_activated.connect(_on_tier_popup)
	visible = false

func _build_tier_popup() -> void:
	_tier_popup = Label.new()
	_tier_popup.add_theme_font_size_override("font_size", 18)
	_tier_popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tier_popup.offset_top = 12
	_tier_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tier_popup.visible = false
	$Root.add_child(_tier_popup)

## Mini-popup didáctico de 2 seg cuando se activa un escalón (visible en la tienda).
func _on_tier_popup(text: String) -> void:
	if _tier_popup == null or OS.has_environment("GM_SHOT"):
		return   # en capturas el popup se congela (árbol pausado) y ensucia la foto
	_tier_popup.text = text
	_tier_popup.modulate = Color(0.7, 1.0, 0.5, 1.0)
	_tier_popup.visible = true
	var tw := _tier_popup.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_tier_popup, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): _tier_popup.visible = false)

func _slot_count() -> int:
	var extra := 0
	if GameState.player != null:
		extra = clampi(GameState.player.shop_extra_slots, 0, MAX_SLOTS - BASE_SLOTS)
	return BASE_SLOTS + extra

func open() -> void:
	visible = true
	_reroll_count = 0
	_free_reroll_used = false
	title_label.text = "TIENDA — Fin de ronda %d" % GameState.current_wave
	var count := _slot_count()
	for i in MAX_SLOTS:
		if i < count:
			if not _locked[i]:
				_slots[i] = _roll_slot()
		else:
			_slots[i] = null
			_locked[i] = false
	# Turro: item gratis "que se cayó de un camión" (rango Tierra/Cobre).
	if _is_street() and not _locked[0]:
		var pool := _shop_weapon_pool()
		if not pool.is_empty():
			var w: Dictionary = pool[randi() % pool.size()]
			_slots[0] = { "type": "weapon", "id": w["id"], "rank": randi_range(1, 2), "def": w, "free": true }
	_refresh()
	GameState.player.refresh_synergies()   # dispara synergies_changed -> panel
	if auto_test:
		call_deferred("_auto_run")

## Fuerza slots concretos y abre la tienda (solo para capturas del arnés):
## permite ver los 6 rangos / las 4 rarezas de un vistazo sin depender del azar.
func force_open(specs: Array) -> void:
	visible = true
	_reroll_count = 0
	_free_reroll_used = false
	title_label.text = "TIENDA — muestra de rangos y rarezas"
	for i in MAX_SLOTS:
		_locked[i] = false
		_slots[i] = specs[i] if i < specs.size() else null
		_slot_panels[i].visible = i < specs.size()
		if i < specs.size():
			_refresh_slot(i)
	gold_label.text = "Oro: %d" % GameState.gold
	GameState.player.refresh_synergies()

func _is_street() -> bool:
	return str(GameData.character_def(GameState.character_id).get("passive", {}).get("type", "")) == "street"

func _auto_run() -> void:
	for i in _slot_count():
		if _can_buy(i) and GameState.gold >= _price(_slots[i]):
			_on_buy(i)
	continue_pressed.emit()

func close() -> void:
	visible = false

# ---------- Generación ----------

func _roll_slot() -> Dictionary:
	var weapon_share := 0.0
	if not GameData.weapons.is_empty():
		weapon_share = WEAPON_CHANCE if GameState.player.weapons.size() < GameState.player.MAX_WEAPONS else WEAPON_CHANCE_FULL
	var art_pool := _available_artifacts()
	var roll := randf()
	if roll < weapon_share:
		return _roll_weapon()
	if not art_pool.is_empty() and roll < weapon_share + ARTIFACT_WINDOW:
		return _roll_artifact(art_pool)
	return _roll_item()

## Artefactos no comprados aún (son únicos).
func _available_artifacts() -> Array:
	return GameData.artifacts.filter(func(a): return not Artifacts.owns(a["id"]))

func _roll_artifact(pool: Array) -> Dictionary:
	var luck: float = GameState.player.stats.get_stat("luck")
	var rarity := _roll_artifact_rarity(luck)
	var subset: Array = pool.filter(func(a): return a.get("rarity", "common") == rarity)
	if subset.is_empty():
		subset = pool
	var chosen: Dictionary = subset[randi() % subset.size()]
	if chosen.get("rarity", "") == "legendary":
		GameState.legendary_offered = true
	return { "type": "artifact", "def": chosen }

## Progreso de la run 0..1 (ronda 1 -> ~0, última -> 1). Driver de la curva de rarezas.
func _wave_prog() -> float:
	var total := maxf(2.0, float(GameData.run_config.get("total_waves", 20)))
	return clampf((GameState.current_wave - 1) / (total - 1.0), 0.0, 1.0)

## chance% de una rareza según la curva en datos (rarity_curve.<tabla>).
func _rarity_chance(cfg: Dictionary, prefix: String, luck: float, prog: float) -> float:
	var ws := float(cfg.get(prefix + "_wave_start", 0.0))
	var slope := float(cfg.get(prefix + "_wave_slope", 0.0))
	var base := float(cfg.get(prefix + "_base", 0.0))
	var lk := float(cfg.get(prefix + "_luck", 0.0))
	return maxf(0.0, prog - ws) * slope + base + luck * lk

func _rarity_cfg(table: String) -> Dictionary:
	return (GameData.run_config.get("rarity_curve", {}) as Dictionary).get(table, {})

func _roll_artifact_rarity(luck: float) -> String:
	var cfg := _rarity_cfg("artifact")
	var prog := _wave_prog()
	# Legendario: 0 si ya se ofreció uno esta run (máx 1/run). Casi 0 hasta ~ronda 12.
	var leg: float = 0.0 if GameState.legendary_offered else _rarity_chance(cfg, "leg", luck, prog)
	var epic := _rarity_chance(cfg, "epic", luck, prog) + SaveManager.meta_bonus("epic_prob")   # Altarcito
	var rare := _rarity_chance(cfg, "rare", luck, prog)
	var r := randf() * 100.0
	if r < leg:
		return "legendary"
	if r < leg + epic:
		return "epic"
	if r < leg + epic + rare:
		return "rare"
	return "common"

## Pool de armas de tienda: excluye las de personaje y las que el personaje no puede usar.
func _shop_weapon_pool() -> Array:
	return GameData.weapons.filter(func(w):
		return not bool(w.get("character_weapon", false)) and GameState.player.can_use_weapon(w))

func _roll_weapon() -> Dictionary:
	var pool := _shop_weapon_pool()
	if pool.is_empty():
		return _roll_item()
	var rank := GameData.roll_rank(GameState.level, GameState.player.stats.get_stat("luck"))
	var counts: Dictionary = GameState.player.get_category_counts()
	var total := 0.0
	var weights: Array[float] = []
	for w in pool:
		var favor := 1.0
		for c in w.get("categories", []):
			favor += CATEGORY_FAVOR * float(counts.get(c, 0))
		favor *= float(w.get("shop_weight", 1.0))   # SIG P320 aparece más
		weights.append(favor)
		total += favor
	var r := randf() * total
	var chosen: Dictionary = pool[0]
	for i in pool.size():
		r -= weights[i]
		if r <= 0.0:
			chosen = pool[i]
			break
	return { "type": "weapon", "id": chosen["id"], "rank": rank, "def": chosen }

func _roll_item() -> Dictionary:
	var luck: float = GameState.player.stats.get_stat("luck")
	var rarity := _roll_rarity(luck)
	var pool: Array = GameData.shop_items.filter(func(it): return it.get("rarity", "common") == rarity)
	if pool.is_empty():
		pool = GameData.shop_items
	if pool.is_empty():
		return { "type": "item", "item": {} }
	return { "type": "item", "item": (_weighted_pick(pool) as Dictionary).duplicate(true) }

func _roll_rarity(luck: float) -> String:
	# Items de stats: sin tier legendario, misma escala por ronda que los artefactos.
	var cfg := _rarity_cfg("item")
	var prog := _wave_prog()
	var epic_chance := _rarity_chance(cfg, "epic", luck, prog)
	var rare_chance := _rarity_chance(cfg, "rare", luck, prog)
	var r := randf() * 100.0
	if r < epic_chance:
		return "epic"
	elif r < epic_chance + rare_chance:
		return "rare"
	return "common"

func _weighted_pick(pool: Array) -> Dictionary:
	var total := 0.0
	for it in pool:
		total += float(it.get("weight", 1.0))
	var r := randf() * total
	for it in pool:
		r -= float(it.get("weight", 1.0))
		if r <= 0.0:
			return it
	return pool[0]

# ---------- Compra ----------

func _can_buy(i: int) -> bool:
	var slot = _slots[i]
	if slot == null:
		return false
	if slot["type"] == "weapon":
		return GameState.player.can_accept_weapon(slot["id"], slot["rank"])
	return true

func _on_buy(i: int) -> void:
	var slot = _slots[i]
	if slot == null or not _can_buy(i):
		return
	var price := _price(slot)
	# 24.B: comprar sin oro suficiente -> error corto + shake del botón + parpadeo del oro,
	# EN SINCRONÍA con el sonido. (El botón ya no se deshabilita por falta de oro: se puede
	# clickear para recibir el feedback.) No compra, no cambia estado -> sin relayout.
	if GameState.gold < price or not GameState.spend_gold(price):
		Audio.play_event("no_alcanza")
		_shake_button(i)
		_flash_gold_red()
		return
	Audio.play_event("shop_buy")
	var bought_cats: Array = _slot_categories(slot).duplicate()   # para el feedback (antes de nullear)
	match slot["type"]:
		"weapon":
			GameState.player.add_weapon(slot["id"], slot["rank"])
		"artifact":
			Artifacts.add(slot["def"])
		_:
			var item: Dictionary = slot["item"]
			GameState.player.grant_stats(item.get("stats", {}))
			GameState.player.add_item_categories(item.get("categories", []))
	_slots[i] = null
	_locked[i] = false
	GameState.player.refresh_synergies()   # deja la barra al día antes del feedback
	_refresh()
	_flash_categories(bought_cats)         # F12-5: la categoría que subió parpadea en verde + "+1"

func _on_reroll() -> void:
	var cost := _reroll_cost()
	var free := _reroll_is_free()
	if free or GameState.spend_gold(cost):
		if free:
			_free_reroll_used = true
		_reroll_count += 1
		for i in _slot_count():
			if not _locked[i]:
				_slots[i] = _roll_slot()
		Audio.play_event("reroll")   # 24.B: barajado, en sincronía con el reparto
		_refresh()
		_deal_in_cards()             # 24.B: las cartas nuevas entran escalonadas
	elif not free:
		# Sin oro para rerolear: mismo feedback de error que el resto de la tienda.
		Audio.play_event("no_alcanza")
		_flash_gold_red()

## Reloj del Patrón: el primer reroll de cada ronda es gratis.
func _reroll_is_free() -> bool:
	return GameState.player != null and GameState.player.shop_free_reroll and not _free_reroll_used

func _on_lock(i: int) -> void:
	if _slots[i] == null:
		_lock_buttons[i].button_pressed = false
		_locked[i] = false
		return
	_locked[i] = _lock_buttons[i].button_pressed
	Audio.play_event("lock")   # 24.B: trabar/destrabar
	_pulse_card(i)             # 24.B: pulso de escala corto junto al clic

func _reroll_cost() -> int:
	return REROLL_BASE + GameState.current_wave + _reroll_count * REROLL_GROWTH

func _price(slot) -> int:
	if slot == null:
		return 0
	if slot.get("free", false):
		return 0
	var discount: float = GameState.player.stats.get_stat("shop_discount")
	var base: float
	match slot["type"]:
		"weapon":
			base = float(slot["def"].get("price", 20)) * GameData.rank_price_mult(slot["rank"])
		"artifact":
			# F16-7: escala fuerte con la RAREZA (antes precio plano -> legendarios baratos).
			base = float(slot["def"].get("price", 20)) * _rarity_price_mult(slot["def"].get("rarity", "common"))
		_:
			base = float(slot["item"].get("price", 10)) * _rarity_price_mult(slot["item"].get("rarity", "common"))
	return maxi(1, int(round(base * (1.0 - discount / 100.0))))

## F16-7: multiplicador de precio por rareza (en datos: rarity_price_mult).
func _rarity_price_mult(rarity: String) -> float:
	var m: Dictionary = GameData.run_config.get("rarity_price_mult", {})
	return float(m.get(rarity, 1.0))

# ---------- UI: slots ----------

## Número de rango de esquina: el indicador PRINCIPAL de calidad (ESTILO.md).
func _make_rank_label() -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_outline_color", Color(0.98, 0.95, 0.86))
	l.add_theme_constant_override("outline_size", 3)   # despega el número del papel manchado
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.pivot_offset = Vector2.ZERO
	return l

## Cada slot es un NAIPE (Fase 11): papel crema de Lau (`assets/ui/carta_naipe.png`,
## recorte del boceto "boceto de carta para la tienda 1.jpg") como fondo, filete
## del color del rango encima, el ícono del item de figura central y el número de
## rango en las esquinas (arriba-izq y abajo-der invertido, como un naipe real).
func _build_slots() -> void:
	for i in MAX_SLOTS:
		var panel := Control.new()      # Control (no PanelContainer): numeros y franja
		panel.custom_minimum_size = Vector2(CARD_W, CARD_H)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var idx := i
		panel.mouse_entered.connect(func(): _on_slot_hover(idx))
		panel.mouse_exited.connect(func(): _on_slot_hover(-1))

		# MARCO de arte (Fase 18): fondo de la carta. La textura y la posición del
		# contenido se fijan por rareza/rango en _apply_frame (_refresh_slot).
		var frame := TextureRect.new()
		frame.texture = _marcos.get("common")
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(frame)

		# NOMBRE: va sobre el banner del marco (sin fondo propio: el banner ya está
		# dibujado). Tinta oscura + halo claro para leerse sobre el pergamino.
		var name_l := Label.new()
		Fonts.as_smallcaps(name_l)   # versalitas Alegreya SC: compactas, ayudan al desborde
		name_l.add_theme_font_size_override("font_size", 11)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# SIN clip_text: recortaba el nombre en vez de dejarlo envolver. Entra por
		# auto-reducción de fuente (_set_card_name).
		name_l.add_theme_color_override("font_color", INK)
		name_l.add_theme_color_override("font_outline_color", Color(0.96, 0.93, 0.84, 0.85))
		# Contorno 2 (era 3): Vollkorn SC Bold es un toque más alta que Alegreya SC y los
		# nombres larguísimos ("Pistola de laboratorio láser") envolvían a 2 líneas que
		# rebasaban el ribbon por 1px. El área útil descuenta 2·outline; con 2 recuperan
		# el alto justo para entrar a 6px (piso legible). El halo sigue despegando del papel.
		name_l.add_theme_constant_override("outline_size", 2)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(name_l)

		# ÍCONO del item, grande, centrado en la zona central del marco.
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)

		# BODY: tipo/rareza + stats + botones, en la banda de contenido del pergamino.
		# Va dentro de un contenedor con RECORTE: si algún texto excepcional pasa del
		# alto disponible, se corta ADENTRO de la carta en vez de derramarse sobre los
		# adornos del marco o fuera del naipe.
		var body_clip := Control.new()
		body_clip.clip_contents = true
		body_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(body_clip)

		# Texto arriba (se recorta si sobra) y BOTONES anclados abajo: así el botón
		# de comprar NUNCA queda fuera del recorte, pase lo que pase con el texto.
		# La zona de texto tiene su PROPIO recorte: si una descripción excepcional
		# no entra ni con la fuente mínima, se corta ahí y jamás invade los botones.
		var text_clip := Control.new()
		text_clip.clip_contents = true
		text_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text_clip.offset_bottom = -BTN_H
		body_clip.add_child(text_clip)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text_clip.add_child(v)

		var btn_box := VBoxContainer.new()
		btn_box.add_theme_constant_override("separation", 2)
		btn_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		btn_box.offset_top = -BTN_H
		btn_box.offset_bottom = 0
		body_clip.add_child(btn_box)

		var sub_l := Label.new()
		sub_l.add_theme_font_size_override("font_size", 11)
		sub_l.add_theme_color_override("font_color", INK_SOFT)
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # idem: no empujar el ancho
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sub_l)

		var desc_l := Label.new()
		Fonts.as_body(desc_l)   # descripción/stats: serif Alegreya de lectura
		desc_l.add_theme_font_size_override("font_size", 10)
		desc_l.add_theme_color_override("font_color", INK_SOFT)
		desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(desc_l)

		# Botones: LLENAN el ancho del body y recortan el texto. Con un ancho mínimo
		# propio empujaban el VBox y se salían del pergamino en los marcos ornados.
		var buy_b := Button.new()
		buy_b.add_theme_font_size_override("font_size", 10)
		buy_b.custom_minimum_size = Vector2(0, 20)
		buy_b.clip_text = true
		buy_b.size_flags_horizontal = Control.SIZE_FILL
		buy_b.pressed.connect(func(): _on_buy(idx))
		btn_box.add_child(buy_b)

		var lock_b := Button.new()
		lock_b.toggle_mode = true
		lock_b.text = "Lock"
		lock_b.add_theme_font_size_override("font_size", 10)
		lock_b.custom_minimum_size = Vector2(0, 18)
		lock_b.clip_text = true
		lock_b.size_flags_horizontal = Control.SIZE_FILL
		lock_b.pressed.connect(func(): _on_lock(idx))
		btn_box.add_child(lock_b)

		# Badge de TIPO (arma/artefacto/item) arriba-izq, ENCIMA del marco.
		var type_badge := Label.new()
		type_badge.add_theme_font_size_override("font_size", 14)
		type_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		type_badge.add_theme_constant_override("outline_size", 3)
		type_badge.position = Vector2(7, 6)
		type_badge.z_index = 3
		type_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(type_badge)
		_type_badges.append(type_badge)

		# Indicador de ENFERMEDAD: badge ☠ arriba-derecha, ENCIMA del marco (antes
		# se comía un renglón del body y apretaba las stats en los marcos ornados).
		var ill_l := Label.new()
		ill_l.add_theme_font_size_override("font_size", 14)
		ill_l.add_theme_color_override("font_color", Color(0.45, 0.72, 0.2))
		ill_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		ill_l.add_theme_constant_override("outline_size", 3)
		ill_l.text = "☠"
		ill_l.tooltip_text = "Suma Enfermedad"
		ill_l.position = Vector2(CARD_W - 24, 5)
		ill_l.z_index = 3
		ill_l.visible = false
		ill_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(ill_l)

		# Emblema de rango (número) / rareza (pip) en la esquina sup-der (opcional).
		var rank_l := _make_rank_label()
		rank_l.add_theme_font_size_override("font_size", 16)
		rank_l.z_index = 3
		rank_l.position = Vector2(CARD_W - 26, 6)
		panel.add_child(rank_l)
		_rank_labels.append([rank_l])

		slots_box.add_child(panel)
		_slot_panels.append(panel)
		_papers.append(frame)
		_name_labels.append(name_l)
		_sub_labels.append(sub_l)
		_desc_labels.append(desc_l)
		_buy_buttons.append(buy_b)
		_lock_buttons.append(lock_b)
		_icons.append(icon)
		_illness_marks.append(ill_l)
		_body_boxes.append(body_clip)

## Carga los 10 marcos de arte y el layout por plantilla (Fase 18).
func _load_frames() -> void:
	_show_corner_rank = OS.has_environment("GM_RANKCORNER")
	for k in ["common", "rare", "epic", "legendary", "tierra", "cobre", "plata", "oro", "esmeralda", "rubi"]:
		var tex := load("res://assets/ui/marco_%s.png" % k)
		if tex != null:
			_marcos[k] = tex
	var f := FileAccess.open("res://data/card_layouts.json", FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			_layouts = parsed

## Coloca un nodo en un rect fraccional (del naipe) del layout de la plantilla.
func _place(node: Control, r) -> void:
	if typeof(r) != TYPE_ARRAY or (r as Array).size() < 4:
		return
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.position = Vector2(float(r[0]) * CARD_W, float(r[1]) * CARD_H)
	node.size = Vector2(float(r[2]) * CARD_W, float(r[3]) * CARD_H)
	node.custom_minimum_size = Vector2(float(r[2]) * CARD_W, 0.0)

## Nombre de la carta con AUTO-REDUCCIÓN de fuente: baja el tamaño hasta que el
## texto (envuelto al ancho del banner) entra en la franja. Así los nombres largos
## ("Cuchillo afilado en la vereda") nunca se salen del pergamino ni se recortan.
const NAME_SIZES := [12, 11, 10, 9, 8, 7, 6]

func _set_card_name(i: int, text: String) -> bool:
	var l: Label = _name_labels[i]
	l.text = text
	var box := l.size
	if box.x <= 1.0 or box.y <= 1.0:
		return false
	var f := _label_font(l)
	if f == null:
		return false
	# El área ÚTIL descuenta el contorno (outline_size): la tinta del contorno se
	# extiende hacia afuera del glifo, así que si medimos a ras del rect el nombre
	# entra "en el rect" pero el halo se derrama sobre el marco. Envolvemos y medimos
	# contra (rect - contorno) para que glifo+contorno queden DENTRO del ribbon.
	var pad := 2.0 * float(l.get_theme_constant("outline_size"))
	var uw: float = maxf(4.0, box.x - pad)
	var uh: float = maxf(4.0, box.y - pad)
	for s in NAME_SIZES:
		var m := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, uw, s)
		if m.y <= uh and m.x <= uw + 0.5:
			l.add_theme_font_size_override("font_size", s)
			return true
	l.add_theme_font_size_override("font_size", NAME_SIZES[NAME_SIZES.size() - 1])
	return false

## Fuente efectiva de un Label (con fallback del tema por si no hay override).
func _label_font(l: Label) -> Font:
	var f := l.get_theme_font("font")
	return f if f != null else ThemeDB.fallback_font

# --- GM_CARDTEST (Fase 20-c): verificación de que TODOS los nombres entran en su
# banner. Usa el MISMO camino de render que la tienda real (_apply_frame + _set_card_name),
# no una maqueta: armas en los 6 marcos de rango (el rango se rolea, el nombre debe
# entrar en cualquiera), artefactos en su marco de rareza, reliquias en boss_relic. ---
func debug_name_jobs() -> Array:
	var jobs: Array = []
	for w in GameData.weapons:
		var nm := str(w.get("name", "?"))
		for key in RANK_KEY:
			jobs.append({ "name": nm, "key": str(key), "kind": "weapon" })
	for a in GameData.artifacts:
		jobs.append({ "name": str(a.get("name", "?")), "key": str(a.get("rarity", "common")), "kind": "artifact" })
	for rk in GameData.boss_relics:
		var rd = GameData.boss_relics[rk]
		if typeof(rd) == TYPE_DICTIONARY:
			jobs.append({ "name": str(rd.get("name", "?")), "key": "boss_relic", "kind": "relic" })
	return jobs

## Aplica marco+nombre REAL en el slot 0 y mide si el nombre cae dentro de su rect.
func debug_check_name(key: String, name: String) -> Dictionary:
	_apply_frame(0, key)
	var fit := _set_card_name(0, name)
	var l: Label = _name_labels[0]
	var f := _label_font(l)
	var s: int = l.get_theme_font_size("font_size")
	var m := f.get_multiline_string_size(name, HORIZONTAL_ALIGNMENT_CENTER, l.size.x, s)
	return { "fit": fit, "size": s, "rw": l.size.x, "rh": l.size.y, "mw": m.x, "mh": m.y }

## Renderiza hasta MAX_SLOTS cartas (marco+nombre+cuerpo dummy) para la captura de fallas.
func debug_render_page(page: Array) -> void:
	for i in MAX_SLOTS:
		var panel: Control = _slot_panels[i]
		if i < page.size():
			panel.visible = true
			var job = page[i]
			_papers[i].modulate = Color.WHITE
			_apply_frame(i, str(job["key"]))
			_style_card(i, str(job.get("kind", "artifact")), Color.WHITE, 0)
			_set_card_name(i, str(job["name"]))
			_icons[i].texture = ICON_PLACEHOLDER
			_sub_labels[i].text = str(job["key"])
			_sub_labels[i].visible = true
			_desc_labels[i].text = ""
			_desc_labels[i].visible = false
			_buy_buttons[i].text = "Comprar"
			_buy_buttons[i].disabled = false
			_lock_buttons[i].button_pressed = false
			_illness_marks[i].visible = false
			_set_rank_corners(i, 0)
		else:
			panel.visible = false
	visible = true

## GM_SHOPICONTEST (Fase 21.A): audita el ícono de cada slot VISIBLE tal como quedó
## tras _refresh(). Reporta por slot: tipo, id, si el TextureRect tiene textura, si es
## el placeholder, y si el arte REAL de ese item existe en disco (para distinguir
## "no hay arte" (ok) de "hay arte pero no salió" (el bug)).
func debug_icon_audit() -> Array:
	var out: Array = []
	for i in _slot_count():
		var slot = _slots[i]
		if slot == null:
			continue
		var icon: TextureRect = _icons[i]
		var kind: String = slot["type"]
		var id := ""
		var art_exists := false
		match kind:
			"weapon":
				id = str(slot["def"].get("id", ""))
				art_exists = GameData.weapon_icon(id) != null
			"artifact":
				id = str(slot["def"].get("id", ""))
				art_exists = GameData.artifact_icon(id) != null
			_:
				id = str(slot["item"].get("id", slot["item"].get("name", "?")))
				art_exists = false   # los items de stats no tienen ícono propio
		out.append({
			"slot": i, "type": kind, "id": id,
			"has_tex": icon.texture != null,
			"is_placeholder": icon.texture == ICON_PLACEHOLDER,
			"art_exists": art_exists,
		})
	return out

## Auto-reducción de la línea de stats para que entre en lo que queda del body
## (alto del body menos los botones y las líneas fijas). Evita el derrame en los
## marcos ornados, donde el pergamino es angosto y el texto envuelve en más líneas.
const DESC_SIZES := [10, 9, 8, 7]

func _fit_desc(i: int) -> void:
	var l: Label = _desc_labels[i]
	var box: Control = _body_boxes[i]
	# Un Label VACÍO igual ocupa un renglón en el VBox y empuja las stats fuera del
	# recorte: si no hay texto, se oculta (un Control oculto no ocupa lugar).
	_sub_labels[i].visible = _sub_labels[i].text != ""
	l.visible = l.text != ""
	if l.text == "" or box.size.x <= 1.0:
		return
	var f := _label_font(l)
	# Presupuesto = alto del body - botones - lo que REALMENTE ocupa la línea de
	# tipo/daño (medida, no estimada) - margen. Antes se asumían 13px fijos y en los
	# marcos ornados, donde esa línea envuelve, la última línea quedaba cortada.
	var budget := box.size.y - BTN_H - 4.0
	var sub: Label = _sub_labels[i]
	if sub.visible and sub.text != "" and f != null:
		var sub_size: int = sub.get_theme_font_size("font_size")
		budget -= f.get_multiline_string_size(sub.text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, sub_size).y + 2.0
	if f == null or budget <= 6.0:
		return
	for s in DESC_SIZES:
		if f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, s).y <= budget:
			l.add_theme_font_size_override("font_size", s)
			return
	l.add_theme_font_size_override("font_size", DESC_SIZES[DESC_SIZES.size() - 1])

## Fija el marco (textura) y reubica nombre/ícono/body según la plantilla `key`.
func _apply_frame(i: int, key: String) -> void:
	var frame: TextureRect = _papers[i]
	frame.texture = _marcos.get(key, _marcos.get("common"))
	var lay: Dictionary = _layouts.get(key, _layouts.get("_default", {}))
	_place(_name_labels[i], lay.get("name"))
	_place(_icons[i], lay.get("icon"))
	_place(_body_boxes[i], lay.get("body"))

## Estilo por calidad (Fase 18): el marco ya trae borde/adornos/color; acá solo
## el badge de tipo y el color del nombre. `level` queda sin uso (lo da el arte).
func _style_card(i: int, kind: String, _color: Color, _level: int) -> void:
	_name_labels[i].add_theme_color_override("font_color", INK)
	var badge: Label = _type_badges[i]
	badge.text = _type_badge_glyph(kind)
	badge.add_theme_color_override("font_color", _type_badge_color(kind))

func _type_badge_glyph(kind: String) -> String:
	match kind:
		"weapon": return "⚔"
		"artifact": return "✦"
		_: return "◈"

## Color de acento por tipo (F16-3): comprar un arma se siente distinto a un item.
func _type_badge_color(kind: String) -> Color:
	match kind:
		"weapon": return Color(0.95, 0.55, 0.40)
		"artifact": return Color(0.70, 0.60, 1.0)
		_: return Color(0.72, 0.85, 0.45)

func _weapon_level(rank: int) -> int:
	if rank >= 6: return 3
	if rank == 5: return 2
	if rank >= 3: return 1
	return 0

func _rarity_level(rarity: String) -> int:
	match rarity:
		"legendary", "boss_relic": return 3
		"epic": return 2
		"rare": return 1
		_: return 0

## Panel de detalle: se llena al pasar el mouse (event-driven, funciona con el
## juego pausado, a diferencia de los tooltips nativos que usan un timer).
func _build_detail() -> void:
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.fit_content = false
	_detail.scroll_active = false
	_detail.custom_minimum_size = Vector2(0, 96)
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_theme_constant_override("line_separation", 1)
	vbox.add_child(_detail)
	vbox.move_child(_detail, 3)   # justo debajo de la barra de categorías (SynergyBox)
	_clear_detail()

func _clear_detail() -> void:
	if _detail:
		_detail.text = "[i]Pasá el mouse por una carta o una categoría para ver todos los detalles.[/i]"

func _refresh() -> void:
	gold_label.text = "Oro: %d" % GameState.gold
	if _reroll_is_free():
		reroll_button.text = "Reroll (GRATIS)"
		reroll_button.disabled = false
	else:
		reroll_button.text = "Reroll (%d)" % _reroll_cost()
		reroll_button.disabled = GameState.gold < _reroll_cost()
	continue_button.text = "Siguiente ronda ▶"
	var count := _slot_count()
	for i in MAX_SLOTS:
		_slot_panels[i].visible = i < count
		if i < count:
			_refresh_slot(i)
	_refresh_weapons_panel()

func _refresh_slot(i: int) -> void:
	var slot = _slots[i]
	var lock_b: Button = _lock_buttons[i]
	var icon: TextureRect = _icons[i]
	var ill_l: Label = _illness_marks[i]
	if slot == null:
		_apply_frame(i, "common")
		_set_card_name(i, "— Vendido —")
		_sub_labels[i].text = ""
		_desc_labels[i].text = ""
		_buy_buttons[i].text = "—"
		_buy_buttons[i].disabled = true
		lock_b.disabled = true
		lock_b.button_pressed = false
		_style_card(i, "", Color(0.4, 0.4, 0.4), 0)
		_type_badges[i].text = ""
		icon.texture = null
		ill_l.visible = false
		_set_rank_corners(i, 0)
		_papers[i].modulate = Color(0.55, 0.53, 0.50)   # carta vendida: marco apagado
		return

	lock_b.disabled = false
	lock_b.button_pressed = _locked[i]
	var price := _price(slot)
	icon.texture = null
	ill_l.visible = false
	_papers[i].modulate = Color.WHITE

	if slot["type"] == "weapon":
		var def: Dictionary = slot["def"]
		var rank: int = slot["rank"]
		var col := _card_color(GameData.rank_color(rank))
		_apply_frame(i, RANK_KEY[clampi(rank - 1, 0, 5)])     # MARCO por RANGO (Tierra->Rubí)
		_style_card(i, "weapon", col, _weapon_level(rank))
		_set_card_name(i, str(def.get("name", "?")))
		_set_rank_corners(i, rank)
		# F10-6: tipo de arma + atributo principal (NO el rango: ya lo da el color).
		var dmg := int(round(float(def.get("damage", 0)) * GameData.rank_mult(rank) * float(GameData.run_config.get("weapon_damage_mult", 1.0))))
		_sub_labels[i].text = "%s · Daño %d" % [GameData.weapon_type_text(def), dmg]
		_sub_labels[i].add_theme_color_override("font_color", INK_SOFT)
		icon.texture = GameData.weapon_icon(str(def.get("id", "")))
		if icon.texture == null:
			icon.texture = ICON_PLACEHOLDER          # F16-1: arte pendiente
		# F18-c: en ARMAS las categorías vuelven, en su propio renglón chico (auto-reduce
		# con _fit_desc). En artefactos siguen fuera: ahí el marco ya carga la lectura.
		_desc_labels[i].text = ", ".join(def.get("categories", []))
		_desc_labels[i].add_theme_color_override("font_color", INK_SOFT)
		ill_l.visible = GameData.weapon_illness(def) > 0.0
		if not GameState.player.can_accept_weapon(slot["id"], rank):
			_buy_buttons[i].text = "Slots llenos"
		else:
			_buy_buttons[i].text = "Comprar (%d)" % price
		_buy_buttons[i].disabled = not _can_buy(i)   # 24.B: sin oro NO se deshabilita (click -> no_alcanza)
		_fit_desc(i)
	elif slot["type"] == "artifact":
		var adef: Dictionary = slot["def"]
		var rarity: String = adef.get("rarity", "common")
		var col: Color = _card_color(RARITY_COLOR.get(rarity, Color.WHITE))
		_apply_frame(i, rarity)                                  # MARCO por RAREZA
		_style_card(i, "artifact", col, _rarity_level(rarity))
		_set_card_name(i, str(adef.get("name", "?")))
		# Artefactos: RAREZA, no rango -> pip de color en la esquina en vez de numero.
		_set_corner_emblem(i, _rarity_emblem(rarity), col.lightened(0.4))
		_sub_labels[i].text = ""   # F18-b: el marco ya dice la rareza y el badge ✦ el tipo
		_sub_labels[i].add_theme_color_override("font_color", col)
		icon.texture = GameData.artifact_icon(str(adef.get("id", "")))   # Fase 11
		if icon.texture == null:
			icon.texture = ICON_PLACEHOLDER          # F16-1: arte pendiente
		# F18: en la carta, efecto COMPACTO (las categorías viven en la barra de
		# sinergias y el panel de hover; acá no entran sin desbordar el marco).
		_desc_labels[i].text = GameData.describe_artifact(adef).replace("\n", " · ")
		ill_l.visible = GameData.artifact_illness(adef) > 0.0
		_buy_buttons[i].text = "Comprar (%d)" % price
		_buy_buttons[i].disabled = false   # 24.B: sin oro NO se deshabilita (click -> no_alcanza)
		_fit_desc(i)
	else:
		var item: Dictionary = slot["item"]
		var rarity: String = item.get("rarity", "common")
		var col: Color = _card_color(RARITY_COLOR.get(rarity, Color.WHITE))
		_apply_frame(i, rarity)                                  # MARCO por RAREZA (mejora de stats)
		_style_card(i, "item", col, _rarity_level(rarity))
		_set_card_name(i, str(item.get("name", "?")))
		_set_corner_emblem(i, _rarity_emblem(rarity), col.lightened(0.4))
		# F21.A (bug de "tienda sin imágenes"): esta rama NUNCA asignaba icon.texture
		# —quedaba en el null del arranque de _refresh_slot— así que TODA mejora de stats
		# salía como carta en blanco. Como su magnitud es aleatoria por slot, una tienda
		# que roleaba varias mejoras se veía "entera sin imágenes". Las mejoras no tienen
		# arte propio (no hay item_*.png), así que muestran el placeholder digno, igual que
		# las armas/artefactos sin arte. Ahora ninguna carta queda sin textura.
		icon.texture = ICON_PLACEHOLDER
		_sub_labels[i].text = ""   # F18-b: idem, la rareza la comunica el marco
		_sub_labels[i].add_theme_color_override("font_color", col)
		_desc_labels[i].text = GameData.describe_stats(item.get("stats", {})).replace("\n", " · ")
		ill_l.visible = float((item.get("stats", {}) as Dictionary).get("illness", 0.0)) > 0.0
		_buy_buttons[i].text = "Comprar (%d)" % price
		_buy_buttons[i].disabled = false   # 24.B: sin oro NO se deshabilita (click -> no_alcanza)
		_fit_desc(i)

# ---------- Panel de detalle (hover) ----------

## Categoría en simple (Fase 12): "Suma PRECISO (escalones 2/4/6/8/10)" por cada una.
## Se sacó el detalle de escalón/nivel — confunde; se entiende jugando.
## Los escalones salen de los tiers en datos (F-nueva: se ampliaron a 5: 2/4/6/8/10).
func _category_lines(cats: Array) -> String:
	if cats.is_empty():
		return ""
	var out := ""
	for c in cats:
		var cid := str(c)
		var cat: Dictionary = GameData.categories_by_id.get(cid, {})
		var counts: Array = []
		for t in cat.get("tiers", []):
			counts.append(str(int(t.get("count", 0))))
		var col := Color(cat.get("color", "#cccccc")).to_html(false)
		out += "Suma [color=#%s]%s[/color] (escalones %s)\n" % [col, cid, "/".join(counts)]
	return out

func _detail_for_slot(slot) -> String:
	if slot == null:
		return ""
	if slot["type"] == "weapon":
		var def: Dictionary = slot["def"]
		var rank: int = slot["rank"]
		var col := GameData.rank_color(rank).to_html(false)
		var dmg := int(round(float(def.get("damage", 0)) * GameData.rank_mult(rank) * float(GameData.run_config.get("weapon_damage_mult", 1.0))))
		var s := "[b][color=#%s]%s[/color][/b]  ·  %s · %s · [color=#%s]%s[/color]\n" % [
			col, def.get("name", "?"), GameData.weapon_type_text(def), _behavior_name(str(def.get("behavior", ""))), col, GameData.rank_name(rank)]
		s += "Rasgo: %s\n" % GameData.weapon_trait_text(def)
		s += "Daño %d · Alcance %d · Recarga %.2fs\n" % [dmg, int(def.get("range", 0)), float(def.get("cooldown", 0.8))]
		var ill := GameData.weapon_illness(def)
		if ill > 0.0:
			s += "[color=#8ccc55]☠ Da +%s de Enfermedad (te drena vida de a poco)[/color]\n" % _numstr(ill)
		s += _category_lines(def.get("categories", []))
		s += "[i]%s[/i]" % GameData.item_desc("weapons", str(def.get("id", "")))
		return s
	elif slot["type"] == "artifact":
		var adef: Dictionary = slot["def"]
		var col: Color = RARITY_COLOR.get(adef.get("rarity", "common"), Color.WHITE)
		var s := "[b][color=#%s]%s[/color][/b]  ·  Artefacto %s\n" % [col.to_html(false), adef.get("name", "?"), RARITY_NAME.get(adef.get("rarity", "common"), "")]
		s += GameData.describe_artifact(adef).replace("\n", " · ") + "\n"
		var ill := GameData.artifact_illness(adef)
		if ill > 0.0:
			s += "[color=#8ccc55]☠ Da +%s de Enfermedad[/color]\n" % _numstr(ill)
		s += _category_lines(adef.get("categories", []))
		s += "[i]%s[/i]" % GameData.item_desc("artifacts", str(adef.get("id", "")))
		return s
	else:
		var item: Dictionary = slot["item"]
		var col: Color = RARITY_COLOR.get(item.get("rarity", "common"), Color.WHITE)
		var s := "[b][color=#%s]%s[/color][/b]  ·  %s\n" % [col.to_html(false), item.get("name", "?"), RARITY_NAME.get(item.get("rarity", "common"), "")]
		s += GameData.describe_stats(item.get("stats", {})).replace("\n", " · ") + "\n"
		var ill: float = float((item.get("stats", {}) as Dictionary).get("illness", 0.0))
		if ill > 0.0:
			s += "[color=#8ccc55]☠ Da +%s de Enfermedad[/color]\n" % _numstr(ill)
		s += _category_lines(item.get("categories", []))
		return s

func _numstr(v: float) -> String:
	return str(v) if v != roundf(v) else str(int(v))

# ---------- UI: barra de categorías (con tooltip + resaltado) ----------

func _refresh_synergies(active: Array) -> void:
	_active_synergies = active
	_render_synergies()

func _render_synergies() -> void:
	for c in synergy_box.get_children():
		synergy_box.remove_child(c)
		c.free()
	_synergy_labels.clear()
	if _active_synergies.is_empty():
		var l := Label.new()
		l.text = "Sin categorías todavía"
		l.add_theme_font_size_override("font_size", 13)
		l.modulate = Color(0.7, 0.7, 0.7)
		synergy_box.add_child(l)
		return
	for cat in _active_synergies:
		var cid: String = cat["id"]
		var count: int = cat["count"]
		var next := GameData.category_next_count(cid, count)
		var l := Label.new()
		var suffix := "%d/%d" % [count, next] if next > 0 else "%d MAX" % count
		l.text = "%s %s" % [cat["name"], suffix]
		l.add_theme_font_size_override("font_size", 14)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		var cid_copy := cid
		l.mouse_entered.connect(func(): _on_category_hover(cid_copy, true))
		l.mouse_exited.connect(func(): _on_category_hover(cid_copy, false))
		var col := Color(cat["color"])
		var tier = GameData.category_tiers(cid, count)["active"]
		if cid in _hover_highlight:
			# El item bajo el mouse activaría este escalón: resaltá (brillo + marca).
			l.text = "▲ " + l.text
			l.add_theme_color_override("font_color", Color(1, 1, 1))
			l.add_theme_font_size_override("font_size", 15)
		elif tier != null:
			l.add_theme_color_override("font_color", col)
		else:
			l.add_theme_color_override("font_color", col.darkened(0.35))
		synergy_box.add_child(l)
		_synergy_labels[cid] = l

## Feedback de compra (F12-5): las categorías que subieron parpadean en VERDE en
## la barra y sueltan un "+1" flotante. Sin necesidad de hover — que comprar se sienta.
func _flash_categories(cats: Array) -> void:
	var green := Color(0.35, 1.0, 0.3)
	var flashed: Array = []
	for c in cats:
		var cid := str(c)
		if not _synergy_labels.has(cid):
			continue
		var l: Label = _synergy_labels[cid]
		if not is_instance_valid(l):
			continue
		l.add_theme_color_override("font_color", green)
		flashed.append(l)
	if flashed.is_empty():
		return
	# El "+1" flotante necesita el layout ya resuelto (la barra recién se rearmó),
	# así que se posiciona un frame después; el verde ya se ve desde ya.
	await get_tree().process_frame
	for l in flashed:
		if is_instance_valid(l):
			l.pivot_offset = l.size * 0.5
			var tw := create_tween()
			tw.tween_property(l, "scale", Vector2(1.28, 1.28), 0.12).from(Vector2.ONE)
			tw.tween_property(l, "scale", Vector2.ONE, 0.5)
			tw.tween_callback(_render_synergies)   # restaura color/tamaño correctos
			_spawn_plus_one(l)

func _spawn_plus_one(anchor: Control) -> void:
	var f := Label.new()
	f.text = "+1"
	f.add_theme_font_size_override("font_size", 20)
	f.add_theme_color_override("font_color", Color(0.5, 1.0, 0.4))
	f.add_theme_color_override("font_outline_color", Color(0.0, 0.18, 0.0, 0.9))
	f.add_theme_constant_override("outline_size", 4)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(f)
	f.global_position = anchor.global_position + Vector2(anchor.size.x * 0.5 - 8, -8)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(f, "global_position:y", f.global_position.y - 30, 0.7)
	tw.tween_property(f, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tw.chain().tween_callback(f.queue_free)

## Categorías que el item de un slot aportaría (para el resaltado).
func _slot_categories(slot) -> Array:
	if slot == null:
		return []
	match slot["type"]:
		"weapon", "artifact":
			return slot["def"].get("categories", [])
		_:
			return slot["item"].get("categories", [])

func _on_slot_hover(i: int) -> void:
	var new_highlight: Array = []
	if i >= 0 and i < MAX_SLOTS and _slots[i] != null:
		var counts: Dictionary = GameState.player.get_category_counts()
		for c in _slot_categories(_slots[i]):
			var cid := str(c)
			if GameData.category_activates_at(cid, int(counts.get(cid, 0))):
				new_highlight.append(cid)
		if _detail:
			_detail.text = _detail_for_slot(_slots[i])   # panel de detalle completo
	else:
		_clear_detail()
	if new_highlight != _hover_highlight:
		_hover_highlight = new_highlight
		_render_synergies()

## Detalle de una categoría al pasar el mouse por su chip en la barra.
func _on_category_hover(cid: String, entered: bool) -> void:
	if not _detail:
		return
	if entered:
		var counts: Dictionary = GameState.player.get_category_counts()
		_detail.text = "[b]Categoría[/b]\n" + GameData.category_tooltip(cid, int(counts.get(cid, 0)))
	else:
		_clear_detail()

# ---------- UI: panel de VENDER / COMBINAR armas ----------

func _build_weapons_panel() -> void:
	_weapons_title = Label.new()
	_weapons_title.add_theme_font_size_override("font_size", 15)
	_weapons_title.text = "— TUS ARMAS (vender / combinar) —"
	_weapons_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_weapons_title)
	vbox.move_child(_weapons_title, vbox.get_child_count() - 2)   # antes de BottomBar

	# F16-0 BLOQUEANTE: con 6 armas la lista crecía y EMPUJABA fuera del panel a la
	# barra Reroll/Siguiente (panel de alto fijo, VBox sin scroll). Fix: la lista va
	# dentro de un ScrollContainer que se lleva el espacio SOBRANTE (EXPAND_FILL) y
	# scrollea internamente; BottomBar queda como último hijo FIJO -> siempre visible
	# y clickeable sin importar cuántas armas/items tengas.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_FILL
	scroll.custom_minimum_size = Vector2(0, 40)   # nunca colapsa del todo
	vbox.add_child(scroll)
	vbox.move_child(scroll, vbox.get_child_count() - 2)          # antes de BottomBar

	_weapons_box = VBoxContainer.new()
	_weapons_box.add_theme_constant_override("separation", 3)
	_weapons_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_weapons_box)

func _refresh_weapons_panel() -> void:
	for c in _weapons_box.get_children():
		c.queue_free()
	var p := GameState.player
	if p == null:
		return
	if p.no_weapons:
		_weapons_title.visible = false
		return
	_weapons_title.visible = true
	if p.weapons.is_empty():
		var l := Label.new()
		l.text = "(no tenés armas equipadas)"
		l.add_theme_font_size_override("font_size", 12)
		l.modulate = Color(0.7, 0.7, 0.7)
		_weapons_box.add_child(l)
		return
	for i in range(p.weapons.size()):
		var w = p.weapons[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER

		var name_l := Label.new()
		name_l.custom_minimum_size = Vector2(280, 0)
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.text = "● %s — %s" % [w.def.get("name", "?"), GameData.rank_name(w.rank)]
		name_l.add_theme_color_override("font_color", GameData.rank_color(w.rank))
		name_l.mouse_filter = Control.MOUSE_FILTER_STOP
		var wdef: Dictionary = w.def
		var wr: int = w.rank
		name_l.mouse_entered.connect(func(): if _detail: _detail.text = _detail_for_slot({"type": "weapon", "def": wdef, "rank": wr}))
		name_l.mouse_exited.connect(func(): _clear_detail())
		row.add_child(name_l)

		var sell_b := Button.new()
		var refund: int = _sell_preview(w)
		sell_b.text = "Vender (%d)" % refund
		sell_b.custom_minimum_size = Vector2(120, 30)
		var idx := i
		sell_b.pressed.connect(func(): _on_sell(idx))
		row.add_child(sell_b)

		var comb_b := Button.new()
		var can_comb: bool = p.can_combine(w.id(), w.rank)
		comb_b.text = "Combinar ▲" if can_comb else "Combinar"
		comb_b.disabled = not can_comb
		comb_b.custom_minimum_size = Vector2(120, 30)
		if can_comb:
			comb_b.tooltip_text = "2 %s → 1 %s" % [GameData.rank_name(w.rank), GameData.rank_name(w.rank + 1)]
		var wid: String = w.id()
		var wrank: int = w.rank
		comb_b.pressed.connect(func(): _on_combine(wid, wrank))
		row.add_child(comb_b)

		_weapons_box.add_child(row)

func _sell_preview(w) -> int:
	var base_price: float = float(w.def.get("price", 20)) * GameData.rank_price_mult(w.rank)
	var frac: float = float(GameData.run_config.get("weapon_sell_frac", 0.5))
	return maxi(1, int(round(base_price * frac)))

func _on_sell(index: int) -> void:
	GameState.player.sell_weapon_at(index)
	Audio.play_event("vender")   # 24.B
	_refresh()

func _on_combine(id: String, rank: int) -> void:
	if GameState.player.combine_weapon(id, rank):
		Audio.play_event("combinar")   # 24.B: fusión = mejora
		_refresh()

# ---------- Animaciones de UI (24.B) — cortas, sutiles, NO bloquean el input ----------
# La tienda se usa ~20 veces por run: nada largo. Se animan solo propiedades que el
# HBoxContainer NO administra (scale/modulate con pivot centrado, y position del botón
# de compra en un momento sin relayout), así el layout no las pisa a mitad del tween.

## Shake horizontal del botón Comprar del slot i (≈0.25s, amplitud chica), en sincronía
## con no_alcanza. Un fallo de compra no cambia oro/slots -> no hay relayout que lo pise.
func _shake_button(i: int) -> void:
	if i < 0 or i >= _buy_buttons.size():
		return
	var b: Button = _buy_buttons[i]
	if not is_instance_valid(b):
		return
	var base_x := b.position.x
	var tw := create_tween()
	for off in [7.0, -6.0, 5.0, -4.0, 2.0]:
		tw.tween_property(b, "position:x", base_x + off, 0.045)
	tw.tween_property(b, "position:x", base_x, 0.03)

## El contador de oro parpadea en rojo un instante (feedback opcional del no_alcanza).
func _flash_gold_red() -> void:
	if not is_instance_valid(gold_label):
		return
	gold_label.modulate = Color(1.0, 0.35, 0.3)
	var tw := create_tween()
	tw.tween_property(gold_label, "modulate", Color.WHITE, 0.35)

## Pulso de escala corto de la carta i (crece ~4% y vuelve, ~0.15s) al trabar/destrabar.
func _pulse_card(i: int) -> void:
	if i < 0 or i >= _slot_panels.size():
		return
	var p: Control = _slot_panels[i]
	if not is_instance_valid(p):
		return
	p.pivot_offset = p.custom_minimum_size * 0.5
	p.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(p, "scale", Vector2(1.04, 1.04), 0.07).set_trans(Tween.TRANS_SINE)
	tw.tween_property(p, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_SINE)

## "Reparto" de la tienda tras un reroll: las cartas nuevas (no trabadas) entran
## escalonadas (~0.05s entre carta) con un pop de escala + fundido, ~0.4s total. Es el
## primer paso hacia la mesa de truco animada. Las trabadas se quedan quietas.
func _deal_in_cards() -> void:
	var count := _slot_count()
	var step := 0
	for i in count:
		var p: Control = _slot_panels[i]
		if not is_instance_valid(p) or not p.visible or _locked[i]:
			continue
		p.pivot_offset = p.custom_minimum_size * 0.5
		p.scale = Vector2(0.85, 0.85)
		p.modulate.a = 0.0
		var delay := float(step) * 0.05
		var tw := create_tween().set_parallel(true)
		tw.tween_property(p, "scale", Vector2.ONE, 0.2).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 1.0, 0.16).set_delay(delay)
		step += 1

func _behavior_name(b: String) -> String:
	match b:
		"shoot_single": return "Disparo"
		"shoot_burst": return "Ráfaga"
		"shoot_cone": return "Escopeta"
		"shoot_pierce": return "Perforante"
		"melee_arc": return "Arco melee"
		"melee_thrust": return "Estocada"
		"melee_orbital": return "Orbital"
		"explosive": return "Explosivo"
		"flame_dot": return "Quemadura"
		"aura": return "Aura"
		"heal_orb": return "Orbe cura"
		"boomerang": return "Boomerang"
		"tesla_chain": return "Tesla"
		_: return b


## Emblema de esquina del naipe: número para el RANGO (armas), pip "●" para la
## RAREZA (artefactos/items). Vacío = sin emblema. Este es el indicador de
## calidad más legible; el filete y el nombre lo acompañan con el mismo color.
func _set_corner_emblem(i: int, text: String, color: Color) -> void:
	var pair: Array = _rank_labels[i]
	var show := text != "" and _show_corner_rank
	for l in pair:
		l.visible = show
		if show:
			l.text = text
			l.add_theme_color_override("font_color", color)

## Compat: el rango de un arma va como número de esquina.
func _set_rank_corners(i: int, rank: int) -> void:
	if rank > 0:
		_set_corner_emblem(i, str(rank), _card_color(GameData.rank_color(rank)).lightened(0.4))
	else:
		_set_corner_emblem(i, "", Color.WHITE)

## Color de rango/rareza AJUSTADO para leerse sobre el papel crema SIN perder el
## tono: los claros (Plata, Común, Oro, Legendario) se apagaban en el crema.
## Preserva el matiz (baja el brillo, sube la saturación); los neutros (plata,
## común gris) van a un gris oscuro legible en vez de a un color inventado.
func _card_color(c: Color) -> Color:
	if c.s < 0.15:
		return Color.from_hsv(c.h, c.s, minf(c.v, 0.46), 1.0)
	return Color.from_hsv(c.h, maxf(c.s, 0.62), minf(c.v, 0.58), 1.0)

## Pip de rareza para artefactos/items (★ el legendario, ● el resto).
func _rarity_emblem(rarity: String) -> String:
	return "★" if rarity == "legendary" else "●"
