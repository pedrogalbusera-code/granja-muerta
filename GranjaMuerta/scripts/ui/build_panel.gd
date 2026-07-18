## BuildPanel: panel de build (tecla Tab). Muestra armas, artefactos, vestimenta,
## categorías activas con escalones y stats totales. Pausa el juego mientras está abierto.
extends CanvasLayer

const SLOT_NAME := { "head": "Cabeza", "torso": "Torso", "legs": "Piernas" }
const THUMB_PX := 26     # ancho de la miniatura de cada item (el alto sale del aspecto)

# Stats a mostrar siempre (orden curado). El resto se muestra si != 0.
const KEY_STATS := ["max_hp", "damage_percent", "melee_damage", "ranged_damage",
	"elemental_damage", "attack_speed", "crit_chance", "crit_damage", "attack_range",
	"armor", "dodge", "move_speed", "luck", "harvest", "health_regen", "life_steal",
	"knockback", "pickup_range", "xp_bonus", "illness"]

@onready var text: RichTextLabel = $Root/Panel/VBox/Text

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_build"):
		if visible:
			_close()
		elif not get_tree().paused and not GameState.run_over:
			_open()

func _open() -> void:
	get_tree().paused = true
	visible = true
	_refresh()

func _close() -> void:
	visible = false
	get_tree().paused = false

## Envuelve un texto en un tooltip de hover. Sanitiza el tip (sin ']' ni saltos
## que rompan el BBCode; el tooltip se muestra en una línea legible).
func _h(visible_text: String, tip: String) -> String:
	var clean := tip.replace("]", ")").replace("[", "(").replace("\n", "  ·  ")
	return "[hint=%s]%s[/hint]" % [clean, visible_text]

## Miniatura del item al lado del nombre (Fase 11). `[img=N]` respeta el aspecto,
## así un fusil queda ancho y bajo en vez de deformado.
## Sin arte (vestimenta) -> cuadrito gris, para que la fila no se desalinee.
func _thumb(id: String, kind: String) -> String:
	var tex: Texture2D = GameData.item_icon(id, kind)
	if tex == null:
		return "[color=#555555]▢[/color] "
	return "[img=%d]%s[/img] " % [THUMB_PX, tex.resource_path]

func _refresh() -> void:
	var p := GameState.player
	if p == null:
		return
	var bb := "[i]Pasá el mouse por encima de cualquier cosa para ver qué hace.[/i]\n\n"

	bb += "[b]— ARMAS (%d/%d) —[/b]\n" % [p.weapons.size(), p.MAX_WEAPONS]
	for w in p.weapons:
		var col: String = GameData.rank_color(w.rank).to_html(false)
		var tip := "%s  ·  Rango %s.  %s" % [w.def.get("name", "?"), GameData.rank_name(w.rank), GameData.item_desc("weapons", w.id())]
		var line := _thumb(w.id(), "weapon") + "[color=#%s]%s — %s[/color]" % [col, w.def.get("name", "?"), GameData.rank_name(w.rank)]
		bb += _h(line, tip) + "\n"

	bb += "\n[b]— ARTEFACTOS (%d) —[/b]\n" % Artifacts.owned.size()
	if Artifacts.owned.is_empty():
		bb += "[color=#888888](ninguno)[/color]\n"
	for a in Artifacts.owned:
		var tip := "%s  ·  %s  ·  %s" % [a.get("name", "?"), GameData.describe_artifact(a), GameData.item_desc("artifacts", str(a.get("id", "")))]
		bb += _h(_thumb(str(a.get("id", "")), "artifact") + str(a.get("name", "?")), tip) + "\n"

	bb += "\n[b]— VESTIMENTA —[/b]\n"
	for slot in ["head", "torso", "legs"]:
		var piece = p.clothing_slots.get(slot, null)
		if piece != null:
			var d := GameData.clothing_def(piece["id"])
			var col: String = GameData.rank_color(piece["rank"]).to_html(false)
			var tip := "%s  ·  Rango %s.  %s  ·  %s" % [d.get("name", "?"), GameData.rank_name(piece["rank"]), GameData.describe_stats(d.get("stats", {})), GameData.item_desc("clothing", str(piece["id"]))]
			var line := "%s: %s[color=#%s]%s (%s)[/color]" % [SLOT_NAME[slot], _thumb(str(piece["id"]), "clothing"), col, d.get("name", "?"), GameData.rank_name(piece["rank"])]
			bb += _h(line, tip) + "\n"
		else:
			bb += "%s: [color=#888888]—[/color]\n" % SLOT_NAME[slot]
	var set_id: String = p.equipped_set()
	if set_id != "":
		var sdef: Dictionary = GameData.clothing_sets.get(set_id, {})
		var line := "[color=#f0d040]★ Set %s: %s[/color]" % [sdef.get("name", set_id), sdef.get("bonus_desc", "")]
		bb += _h(line, "Set completo %s: %s" % [sdef.get("name", set_id), sdef.get("bonus_desc", "")]) + "\n"

	bb += "\n[b]— CATEGORÍAS —[/b]\n"
	var counts: Dictionary = p.get_category_counts()
	var any_cat := false
	for cat in GameData.categories:
		var cid: String = cat["id"]
		var n: int = int(counts.get(cid, 0))
		if n <= 0:
			continue
		any_cat = true
		var next_c := GameData.category_next_count(cid, n)
		var col: String = Color(cat["color"]).to_html(false)
		var progress := "%d/%d" % [n, next_c] if next_c > 0 else "%d MAX" % n
		var line := "[color=#%s]%s %s[/color]" % [col, cat["name"], progress]
		bb += _h(line, GameData.category_tooltip(cid, n)) + "\n"
		# F16-5: listá QUÉ aporta la categoría, no solo el conteo.
		var srcs := _category_sources(p, cid)
		if not srcs.is_empty():
			bb += "[color=#999999]    ↳ %s[/color]\n" % "  ·  ".join(srcs)
	if not any_cat:
		bb += "[color=#888888](ninguna)[/color]\n"

	bb += "\n[b]— STATS —[/b]\n"
	bb += _h("HP: %d / %d" % [ceili(p.current_hp), int(p.max_hp)], GameData.stat_desc("max_hp")) + "\n"
	bb += _h("Velocidad: %d px/s" % int(p.stats.move_speed_px()), GameData.stat_desc("move_speed")) + "\n"
	var totals: Dictionary = p.stats.all_totals()
	for stat in KEY_STATS:
		if stat == "max_hp":
			continue
		var v: float = float(totals.get(stat, 0.0))
		if absf(v) < 0.001:
			continue
		var info: Dictionary = GameData.STAT_INFO.get(stat, { "name": stat, "pct": false })
		var num := str(v) if v != roundf(v) else str(int(v))
		var pct := "%" if info["pct"] else ""
		bb += _h("%s: %s%s" % [info["name"], num, pct], GameData.stat_desc(stat)) + "\n"

	text.text = bb

## F16-5: items/armas/vestimenta concretos que APORTAN una categoría (para no
## mostrar solo "1 item equipado"). Las mejoras de stats no guardan nombre propio
## (owned_item_categories es una lista de categorías) -> se agregan como conteo.
func _category_sources(p, cid: String) -> Array:
	var out: Array = []
	for w in p.weapons:
		if cid in w.categories():
			out.append(str(w.def.get("name", "?")))
	# Los artefactos meten su categoría en owned_item_categories -> los nombramos y
	# después los descontamos para no contarlos dos veces como "mejora de stats".
	var artifact_hits := 0
	for a in Artifacts.owned:
		if cid in a.get("categories", []):
			out.append(str(a.get("name", "?")))
			artifact_hits += 1
	for slot in ["head", "torso", "legs"]:
		var piece = p.clothing_slots.get(slot, null)
		if piece != null and cid in GameData.clothing_def(piece["id"]).get("categories", []):
			out.append(str(GameData.clothing_def(piece["id"]).get("name", "?")))
	var stat_items: int = p.owned_item_categories.count(cid) - artifact_hits
	if stat_items > 0:
		out.append("%d mejora%s de stats" % [stat_items, "s" if stat_items != 1 else ""])
	return out

func _ready() -> void:
	visible = false
