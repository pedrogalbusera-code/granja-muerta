## DebugPanel (Fase 22.A): panel de AJUSTE EN VIVO del balance. La idea nueva es que
## Pedro calibra los números JUGANDO —en tiempo real, sin reiniciar ni tocar archivos—
## y recién cuando algo se siente bien lo GUARDA a run_config.json. Reemplaza el método
## viejo (modelos/bots que 4 veces dieron un balance que el humano encontró roto igual).
##
## - Se instancia SOLO en build de dev (main._dev_panel_enabled); ausente en release.
## - F1 abre/cierra. Corre en PROCESS_MODE_ALWAYS: funciona también con el juego pausado
##   (tienda / level-up), así se puede tocar un knob y ver el efecto al reanudar.
## - Los sliders mutan GameData.run_config EN MEMORIA (mismo Dictionary que leen los
##   sistemas por referencia) -> los knobs "live" aplican al instante y los de spawn/HP
##   al próximo enemigo. GUARDAR escribe todo run_config.json.
extends CanvasLayer

var main: Node = null                       # lo setea main._spawn_dev_panel

# Knobs: cada fila es un slider que escribe run_config[key] al instante.
# kind: "mult" (x.xx) | "int" (entero). live: hook extra tras cambiar (p.ej. HP jugador).
const KNOBS := [
	{"key": "player_hp_mult",       "label": "HP jugador  ×",        "min": 0.25, "max": 4.0,   "step": 0.05, "kind": "mult", "live": "player_hp"},
	{"key": "weapon_damage_mult",   "label": "Daño armas  ×",        "min": 0.1,  "max": 3.0,   "step": 0.05, "kind": "mult"},
	{"key": "enemy_hp_mult",        "label": "HP enemigos  ×",       "min": 0.1,  "max": 3.0,   "step": 0.05, "kind": "mult", "live": "enemy:hp"},
	{"key": "hp_late_geom",         "label": "HP enem. +/ronda",     "min": 1.0,  "max": 1.40,  "step": 0.01, "kind": "mult"},
	{"key": "enemy_damage_mult",    "label": "Daño enemigos  ×",     "min": 0.1,  "max": 3.0,   "step": 0.05, "kind": "mult", "live": "enemy:damage"},
	{"key": "enemy_dmg_geom",       "label": "Daño enem. +/ronda",   "min": 1.0,  "max": 1.20,  "step": 0.01, "kind": "mult"},
	{"key": "enemy_speed_mult",     "label": "Vel. enemigos  ×",     "min": 0.3,  "max": 3.0,   "step": 0.05, "kind": "mult", "live": "enemy:speed"},
	{"key": "spawn_rate_mult",      "label": "Spawn densidad  ×",    "min": 0.2,  "max": 6.0,   "step": 0.1,  "kind": "mult"},
	{"key": "spawn_geom",           "label": "Spawn +/ronda  ×",     "min": 1.0,  "max": 1.40,  "step": 0.01, "kind": "mult"},
	{"key": "boss_hp_mult",         "label": "HP jefes  ×",          "min": 1.0,  "max": 120.0, "step": 1.0,  "kind": "int"},
	{"key": "crit_softcap_ceiling", "label": "Crit chance techo  %", "min": 0.0,  "max": 100.0, "step": 1.0,  "kind": "int"},
	{"key": "crit_damage_mult",     "label": "Daño crítico  ×",      "min": 0.5,  "max": 4.0,   "step": 0.05, "kind": "mult"},
]

const DPS_WIN_MS := 5000
const KILL_WIN_MS := 5000
const TAKEN_WIN_MS := 10000

var _value_labels: Dictionary = {}          # key -> Label del valor
var _readouts: Dictionary = {}              # id -> Label de lectura
var _wave_spin: SpinBox
var _save_status: Label

# Ventanas rodantes para las lecturas en vivo.
var _dmg_events: Array = []                 # [t_ms, amount] daño repartido por el jugador
var _kill_events: Array = []                # [t_ms]
var _taken_events: Array = []               # [t_ms, amount] daño recibido
var _boss_pct: float = -1.0                 # -1 = no hay jefe
var _tick: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # funciona con el juego pausado
	layer = 128
	visible = OS.has_environment("GM_PANELSHOW")   # capturas de doc arrancan con el panel abierto
	_build_ui()
	# Lecturas en vivo: se alimentan del EventBus (mismo que el resto del juego).
	EventBus.damage_dealt.connect(func(_p, a, _c): _dmg_events.append([Time.get_ticks_msec(), a]))
	EventBus.enemy_died.connect(func(_p, _x, _g): _kill_events.append([Time.get_ticks_msec()]))
	EventBus.player_damaged.connect(func(a, _dot): _taken_events.append([Time.get_ticks_msec(), a]))
	EventBus.boss_spawned.connect(func(_n, _m): _boss_pct = 100.0)
	EventBus.boss_health_changed.connect(func(c, m): _boss_pct = 100.0 * c / maxf(m, 1.0))
	EventBus.boss_died.connect(func(): _boss_pct = -1.0)
	if OS.has_environment("GM_PANELTEST"):
		call_deferred("_run_paneltest")

var _prev_paused: bool = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		visible = not visible
		# Fase 23: F1 PAUSA el juego al abrir y REANUDA al cerrar. Recuerda el estado
		# previo para no des-pausar la tienda/level-up si el panel se abre encima.
		if visible:
			_prev_paused = get_tree().paused
			get_tree().paused = true
			_refresh_all_sliders()   # por si algo cambió los knobs por afuera
		else:
			get_tree().paused = _prev_paused
		get_viewport().set_input_as_handled()

# ---------- construcción de UI ----------

func _build_ui() -> void:
	var root := PanelContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	root.offset_left = 8
	root.offset_top = 8
	root.offset_right = 460
	root.offset_bottom = 712
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.94)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.9, 0.75, 0.25)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	root.add_theme_stylebox_override("panel", sb)
	add_child(root)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.custom_minimum_size = Vector2(420, 0)
	vb.add_theme_constant_override("separation", 5)
	scroll.add_child(vb)

	_add_title(vb, "PANEL DE AJUSTE EN VIVO  ·  F1")
	var hint := _mk_label("Ajustá jugando. GUARDAR fija los valores en run_config.json.", 11, Color(0.7, 0.75, 0.8))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)

	# --- Knobs ---
	_add_section(vb, "KNOBS DE BALANCE")
	for k in KNOBS:
		_add_knob_row(vb, k)

	# --- Lecturas en vivo ---
	_add_section(vb, "LECTURAS EN VIVO")
	for r in [
		["activos", "Enemigos activos"],
		["dps", "DPS jugador (5 s)"],
		["kps", "Kills/s (5 s)"],
		["ttk", "TTK enemigo común ~"],
		["taken", "Daño recibido /min"],
		["boss", "HP jefe %"],
	]:
		_readouts[r[0]] = _add_readout_row(vb, r[1])

	# --- Atajos ---
	_add_section(vb, "ATAJOS")
	var wave_row := HBoxContainer.new()
	wave_row.add_theme_constant_override("separation", 6)
	vb.add_child(wave_row)
	var wl := _mk_label("Ir a ronda:", 13, Color.WHITE)
	wl.custom_minimum_size = Vector2(90, 0)
	wave_row.add_child(wl)
	_wave_spin = SpinBox.new()
	_wave_spin.min_value = 1
	_wave_spin.max_value = 20
	_wave_spin.value = 1
	_wave_spin.custom_minimum_size = Vector2(80, 0)
	wave_row.add_child(_wave_spin)
	var go := Button.new()
	go.text = "Saltar"
	go.pressed.connect(func(): if main: main.debug_jump_to_wave(int(_wave_spin.value)))
	wave_row.add_child(go)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	_add_button(grid, "Matarme", func(): if _player(): _player().die())
	_add_button(grid, "Curarme", func(): if _player(): _player()._heal_direct(_player().max_hp))
	_add_button(grid, "+1000 oro", func(): GameState.add_gold(1000))
	_add_button(grid, "Forzar jefe", func(): if main: main.debug_force_boss())

	# --- Guardar ---
	vb.add_child(HSeparator.new())
	var save := Button.new()
	save.text = "💾  GUARDAR ESTOS VALORES  (run_config.json)"
	save.custom_minimum_size = Vector2(0, 40)
	var save_sb := StyleBoxFlat.new()
	save_sb.bg_color = Color(0.18, 0.42, 0.2)
	save_sb.set_corner_radius_all(5)
	save_sb.set_content_margin_all(6)
	save.add_theme_stylebox_override("normal", save_sb)
	save.pressed.connect(_save_config)
	vb.add_child(save)
	_save_status = _mk_label("", 12, Color(0.6, 1.0, 0.6))
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_save_status)

func _add_title(vb: VBoxContainer, text: String) -> void:
	var l := _mk_label(text, 17, Color(1.0, 0.85, 0.3))
	vb.add_child(l)

func _add_section(vb: VBoxContainer, text: String) -> void:
	vb.add_child(HSeparator.new())
	vb.add_child(_mk_label(text, 13, Color(0.55, 0.8, 1.0)))

func _add_knob_row(vb: VBoxContainer, k: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	var name_l := _mk_label(str(k["label"]), 12, Color.WHITE)
	name_l.custom_minimum_size = Vector2(150, 0)
	row.add_child(name_l)
	var slider := HSlider.new()
	slider.min_value = float(k["min"])
	slider.max_value = float(k["max"])
	slider.step = float(k["step"])
	slider.value = float(GameData.run_config.get(k["key"], k["min"]))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(150, 0)
	row.add_child(slider)
	var val_l := _mk_label(_fmt(k, slider.value), 12, Color(1.0, 0.9, 0.5))
	val_l.custom_minimum_size = Vector2(56, 0)
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_l)
	_value_labels[k["key"]] = val_l
	slider.value_changed.connect(func(v): _on_knob_changed(k, v))

func _on_knob_changed(k: Dictionary, v: float) -> void:
	var key: String = k["key"]
	var old: float = float(GameData.run_config.get(key, v))   # valor previo (para el ratio)
	if str(k.get("kind", "")) == "int":
		v = round(v)
		GameData.run_config[key] = int(v)
	else:
		GameData.run_config[key] = v
	(_value_labels[key] as Label).text = _fmt(k, v)
	# Hooks que RE-APLICAN el cambio a lo ya existente (si no, el slider "no tiene efecto"
	# porque HP/daño/velocidad de enemigo solo se leen al spawnear). Fase 23, punto 6.
	var live := str(k.get("live", ""))
	match live:
		"player_hp":
			if _player():
				_player()._sync_max_hp()
		"enemy:hp", "enemy:damage", "enemy:speed":
			if old > 0.0 and absf(v - old) > 1e-6:
				EnemyPool.debug_scale_active(live.get_slice(":", 1), v / old)

func _add_readout_row(vb: VBoxContainer, label: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	var l := _mk_label(label, 12, Color(0.8, 0.85, 0.9))
	l.custom_minimum_size = Vector2(200, 0)
	row.add_child(l)
	var val := _mk_label("—", 13, Color(0.7, 1.0, 0.8))
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(val)
	return val

func _add_button(parent: Node, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)

func _mk_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _fmt(k: Dictionary, v: float) -> String:
	if str(k.get("kind", "")) == "int":
		return str(int(round(v)))
	return "%.2f" % v

# ---------- lecturas en vivo ----------

func _process(delta: float) -> void:
	if not visible:
		return
	_tick += delta
	if _tick < 0.2:
		return
	_tick = 0.0
	_update_readouts()

func _update_readouts() -> void:
	var now := Time.get_ticks_msec()
	_prune(_dmg_events, now - DPS_WIN_MS)
	_prune(_kill_events, now - KILL_WIN_MS)
	_prune(_taken_events, now - TAKEN_WIN_MS)

	var dps := 0.0
	for e in _dmg_events:
		dps += float(e[1])
	dps /= float(DPS_WIN_MS) / 1000.0

	var kps := float(_kill_events.size()) / (float(KILL_WIN_MS) / 1000.0)

	var taken := 0.0
	for e in _taken_events:
		taken += float(e[1])
	var taken_per_min := taken * (60000.0 / float(TAKEN_WIN_MS))

	_readouts["activos"].text = str(EnemyPool.active_count())
	_readouts["dps"].text = "%.0f" % dps
	_readouts["kps"].text = "%.1f" % kps
	_readouts["taken"].text = "%.0f" % taken_per_min

	# TTK ~ HP común efectivo / DPS (estimación; requiere estar repartiendo daño).
	var wm: Node = main.get_wave_manager() if main != null else null
	if wm != null and dps > 1.0:
		_readouts["ttk"].text = "%.1f s" % (wm.debug_common_hp() / dps)
	else:
		_readouts["ttk"].text = "—"

	_readouts["boss"].text = ("%.0f %%" % _boss_pct) if _boss_pct >= 0.0 else "—"

func _prune(arr: Array, cutoff: int) -> void:
	while arr.size() > 0 and int(arr[0][0]) < cutoff:
		arr.pop_front()

# ---------- guardar ----------

func _save_config() -> void:
	var f := FileAccess.open("res://data/run_config.json", FileAccess.WRITE)
	if f == null:
		_save_status.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
		_save_status.text = "No se pudo escribir run_config.json (¿build de release?)."
		return
	f.store_string(JSON.stringify(GameData.run_config, "\t"))
	f.close()
	_save_status.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	_save_status.text = "Guardado ✓  en data/run_config.json"

# ---------- utilidades ----------

func _refresh_all_sliders() -> void:
	for k in KNOBS:
		if _value_labels.has(k["key"]):
			(_value_labels[k["key"]] as Label).text = _fmt(k, float(GameData.run_config.get(k["key"], k["min"])))

func _player() -> Node:
	return GameState.player if is_instance_valid(GameState.player) else null

# ---------- auto-test headless (GM_PANELTEST): ejerce las rutas de riesgo ----------

func _run_paneltest() -> void:
	print("===== GM_PANELTEST =====")
	# Esperar a que arranque la run (jugador + wave_manager) antes de medir.
	for _i in 180:
		if _player() != null and main != null and main.get_wave_manager() != null:
			break
		await get_tree().process_frame
	var ok := 0
	var fail := 0
	# 1) Toggle + lecturas en vivo (con y sin datos) no deben crashear.
	visible = true
	_taken_events.append([Time.get_ticks_msec(), 12.0])
	_dmg_events.append([Time.get_ticks_msec(), 500.0])
	_kill_events.append([Time.get_ticks_msec()])
	_update_readouts()
	if _readouts["dps"].text != "—":
		ok += 1
	else:
		fail += 1; print("  FAIL: DPS no se calculó")
	# 2) Cada knob escribe run_config con el tipo correcto y actualiza su label.
	for k in KNOBS:
		var mid: float = (float(k["min"]) + float(k["max"])) * 0.5
		_on_knob_changed(k, mid)
		var stored = GameData.run_config.get(k["key"])
		var want_int: bool = str(k.get("kind", "")) == "int"
		var type_ok: bool = (typeof(stored) == TYPE_INT) if want_int else (typeof(stored) == TYPE_FLOAT)
		if type_ok:
			ok += 1
		else:
			fail += 1; print("  FAIL: knob %s tipo incorrecto (%s)" % [k["key"], typeof(stored)])
	# 3) HP del jugador se re-aplica en vivo al mover su knob.
	if _player() != null:
		GameData.run_config["player_hp_mult"] = 2.0
		var base_hp: float = _player().stats.get_stat("max_hp")
		_player()._sync_max_hp()
		if absf(_player().max_hp - base_hp * 2.0) < 0.5:
			ok += 1
		else:
			fail += 1; print("  FAIL: player_hp_mult no se aplicó (%.1f vs %.1f)" % [_player().max_hp, base_hp * 2.0])
	# 4) El guardado produce JSON válido y re-parseable (a un temp, sin pisar el real).
	var txt := JSON.stringify(GameData.run_config, "\t")
	var reparsed = JSON.parse_string(txt)
	if typeof(reparsed) == TYPE_DICTIONARY and reparsed.has("weapon_damage_mult"):
		var tf := FileAccess.open("user://paneltest_run_config.json", FileAccess.WRITE)
		if tf != null:
			tf.store_string(txt); tf.close()
			ok += 1
		else:
			fail += 1; print("  FAIL: no se pudo escribir el temp")
	else:
		fail += 1; print("  FAIL: JSON de guardado inválido")
	# 5) Métodos debug del wave_manager existen y responden.
	var wm: Node = main.get_wave_manager() if main != null else null
	if wm != null and wm.debug_common_hp() > 0.0:
		ok += 1
	else:
		fail += 1; print("  FAIL: wave_manager.debug_common_hp no responde")
	print("PANELTEST: %d OK, %d FAIL" % [ok, fail])
	print("PANELTEST PASS" if fail == 0 else "PANELTEST FAIL")
	get_tree().quit(0 if fail == 0 else 1)
