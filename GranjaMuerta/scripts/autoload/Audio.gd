## Audio: motor de SFX del juego (fase 19.G). Implementa el diseno de SONIDOS.md.
##
## NUNCA crea un nodo por disparo: mantiene un POOL fijo de AudioStreamPlayer y los
## reutiliza (con robo del mas viejo). Todos los valores de las reglas anti-caos
## viven en data/audio.json, no aca.
##
## Reglas implementadas (ver secciones ⭐ de SONIDOS.md):
##  - Pool de reproductores + limite de voces por categoria con robo del mas viejo.
##  - Pop de muerte: cooldown global (~60ms), agregacion de multi-kill (5+ = 1 pop
##    "gordo"), escalera de pitch por racha (+2% acumulativo, tope +20%, reset a 1s),
##    pitch por tamano del bicho, elites en variante gorda.
##  - Impacto: solo golpes cerca del jugador, cooldown agresivo.
##  - Armas: cooldown por familia, arma "lider" a volumen pleno y el resto a -6 dB.
##  - Prioridad y atenuacion por distancia al jugador.
##  - Ducking de la musica en rafagas.
##  - Presupuesto de mezcla jerarquico (base_db por categoria).
##  - Fallback silencioso si falta un archivo o una familia no tiene samples.
extends Node

const DATA_PATH := "res://data/audio.json"
const AUDIO_ROOT := "res://assets/audio/"

# ---- datos (de audio.json) ----
var _cfg: Dictionary = {}
var _rules: Dictionary = {}
var _categories: Dictionary = {}
var _events: Dictionary = {}
var _families: Dictionary = {}
var _family_by_behavior: Dictionary = {}

# ---- pool de voces ----
var _pool: Array = []                 # Array[AudioStreamPlayer]
var _voice_cat: Dictionary = {}       # player -> categoria (String)
var _voice_start: Dictionary = {}     # player -> ticks_msec de arranque
var _stream_cache: Dictionary = {}    # ruta -> AudioStream (o null si falta)

# ---- estado de reglas ----
var _last_pop_ms: int = -100000
var _ladder: float = 0.0              # escalera de pitch por racha [0..cap]
var _last_kill_ms: int = -100000
var _kill_buffer: Array = []          # kills acumulados este frame (multi-kill)
var _cd_by_key: Dictionary = {}       # clave de evento/familia -> ultimo ticks

# ---- ducking ----
var _shot_times: Array = []           # ticks de disparos recientes (ventana)
var _duck_until_ms: int = 0
var _music_base_db: float = -6.0
var _music_target_db: float = -6.0

var _enabled: bool = true
var _player_ref: Node = null          # cache del jugador para distancia

# ---------- setup ----------

func _ready() -> void:
	# El audio debe seguir sonando con el arbol PAUSADO (menu de level-up, tienda):
	# si no, cualquier SFX disparado justo cuando se abre el menu se congela a media
	# reproduccion. Por eso el autoload (y su pool, que hereda) va en ALWAYS.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_data()
	_setup_buses()
	_build_pool()
	_connect_signals()
	if OS.has_environment("GM_AUDIOTEST"):
		call_deferred("_run_audiotest")

func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("Audio: no existe " + DATA_PATH + " -> audio deshabilitado")
		_enabled = false
		return
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Audio: JSON invalido en " + DATA_PATH)
		_enabled = false
		return
	_cfg = parsed
	_rules = _cfg.get("rules", {})
	_categories = _cfg.get("categories", {})
	_events = _cfg.get("events", {})
	_families = _cfg.get("families", {})
	_family_by_behavior = _cfg.get("weapon_family_by_behavior", {})

func _setup_buses() -> void:
	var buses: Dictionary = _cfg.get("buses", {})
	_music_base_db = float(buses.get("music_db", -6.0))
	_music_target_db = _music_base_db
	for bus_name in ["SFX", "Music", "Ambient"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), float(buses.get("sfx_db", 0.0)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _music_base_db)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambient"), float(buses.get("ambient_db", -10.0)))
	_setup_sfx_lowpass(float(buses.get("sfx_lowpass_hz", 0.0)))

## Filtro pasa-bajos SUAVE en el bus SFX (22.B-fix): doma la estridencia de TODOS los
## SFX de una (varios sonidos elegidos molestaban por agudos). Cutoff en audio.json
## (buses.sfx_lowpass_hz); 0 o negativo = sin filtro. Idempotente (no duplica el efecto).
func _setup_sfx_lowpass(cutoff_hz: float) -> void:
	var sfx := AudioServer.get_bus_index("SFX")
	if sfx == -1:
		return
	for i in range(AudioServer.get_bus_effect_count(sfx) - 1, -1, -1):
		if AudioServer.get_bus_effect(sfx, i) is AudioEffectLowPassFilter:
			AudioServer.remove_bus_effect(sfx, i)
	if cutoff_hz <= 0.0:
		return
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = cutoff_hz
	lp.db = AudioEffectFilter.FILTER_12DB       # pendiente suave (12 dB/octava)
	AudioServer.add_bus_effect(sfx, lp)

func _build_pool() -> void:
	var n := int(_rules.get("voices_total", 24))
	for i in n:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
		_voice_cat[p] = ""
		_voice_start[p] = 0

func _connect_signals() -> void:
	if not _enabled:
		return
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_up.connect(_on_level_up)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_ended.connect(_on_wave_ended)
	EventBus.tier_activated.connect(_on_tier_activated)

# ---------- loop: flush de multi-kill + release del ducking ----------

func _process(_delta: float) -> void:
	if not _enabled:
		return
	if _kill_buffer.size() > 0:
		_flush_kills()
	_update_duck()

# ---------- API publica ----------

## Un enemigo comun murio. Pool de muerte COMPARTIDO; pitch segun tamano; los
## elites usan la variante "gorda". Se acumula por frame para el multi-kill.
func enemy_died(pos: Vector2, size: float, is_elite: bool) -> void:
	if not _enabled:
		return
	_kill_buffer.append({"pos": pos, "size": size, "elite": is_elite})

## Un arma disparo/golpeo. Resuelve la familia (campo 'sfx'), aplica cooldown por
## familia, volumen de lider vs. resto, y suma al contador de ducking.
func play_weapon(def: Dictionary, pos: Vector2) -> void:
	if not _enabled or def.is_empty():
		return
	var fam := _resolve_family(def)
	if fam == "" or not _families.has(fam):
		return
	var entry: Dictionary = _families[fam]
	var cd := int(entry.get("cooldown_ms", 0))
	if cd > 0 and not _cooldown_ok("fam:" + fam, cd):
		return                                  # descartado (igual hizo dano), silencio
	var lead_db := float(_rules.get("leader_db", 0.0)) if _is_leader(def) else float(_rules.get("nonleader_db", -6.0))
	_register_shot()
	# Las armas son DEL JUGADOR: suenan SIEMPRE a volumen pleno, sin atenuacion por
	# distancia (positional=false). No dependen de donde esta el enemigo (SONIDOS.md /
	# pedido de jugabilidad). La mezcla lider/resto la da lead_db, no la distancia.
	_play_entry(fam, entry, pos, 1.0, lead_db, false)

## Reproduce un evento logico por clave (coin, xp, level_up, etc.).
func play_event(key: String, pos: Vector2 = Vector2.ZERO) -> void:
	if not _enabled or not _events.has(key):
		return
	var entry: Dictionary = _events[key]
	var cd := int(entry.get("cooldown_ms", 0))
	if cd > 0 and not _cooldown_ok("ev:" + key, cd):
		return
	_play_entry(key, entry, pos, 1.0, 0.0, bool(entry.get("positional", true)))

# ---------- multi-kill: flush por frame ----------

func _flush_kills() -> void:
	var n := _kill_buffer.size()
	var now := Time.get_ticks_msec()
	_advance_ladder(n, now)

	# prioridad por distancia: el representante es el kill MAS CERCANO al jugador.
	var rep: Dictionary = _closest_to_player(_kill_buffer)
	var elite_in_batch := false
	var size_sum := 0.0
	for k in _kill_buffer:
		size_sum += float(k["size"])
		if bool(k["elite"]):
			elite_in_batch = true
	var avg_size := size_sum / float(n)
	_kill_buffer.clear()

	# Decide QUE pop suena (o silencio) segun multi-kill + cooldown global.
	var key := _pop_decision(n, now, elite_in_batch)
	if key != "":
		_play_event_pitched(key, rep["pos"], _size_pitch(avg_size) * (1.0 + _ladder))
		_last_pop_ms = now

## Escalera de pitch por racha: sube con la cantidad de kills (+step c/u), tope cap,
## se resetea tras pop_ladder_reset_ms sin matar. Es el gancho adictivo (SONIDOS.md).
func _advance_ladder(n: int, now: int) -> void:
	if now - _last_kill_ms > int(_rules.get("pop_ladder_reset_ms", 1000)):
		_ladder = 0.0
	_last_kill_ms = now
	_ladder = minf(float(_rules.get("pop_ladder_cap", 0.20)),
		_ladder + float(_rules.get("pop_ladder_step", 0.02)) * float(n))

## Decision pura del pop: 5+ a la vez -> "muerte_gorda" (premia matar en masa,
## ignora el cooldown); si no, "muerte" (o gorda si hubo elite) solo si paso el
## cooldown global (~60ms); si no, "" = silencio. Testeable sin audio real.
func _pop_decision(n: int, now: int, elite_in_batch: bool) -> String:
	if n >= int(_rules.get("multikill_threshold", 5)):
		return "muerte_gorda"
	if now - _last_pop_ms >= int(_rules.get("pop_cooldown_ms", 60)):
		return "muerte_gorda" if elite_in_batch else "muerte"
	return ""

# ---------- reproduccion ----------

func _play_event_pitched(key: String, pos: Vector2, pitch_mult: float) -> void:
	if not _events.has(key):
		return
	_play_entry(key, _events[key], pos, pitch_mult, 0.0, bool(_events[key].get("positional", true)))

## Nucleo: elige sample del pool, calcula pitch/volumen y toca en una voz libre
## (o roba la mas vieja de su categoria).
func _play_entry(_id: String, entry: Dictionary, pos: Vector2, pitch_mult: float, extra_db: float, positional: bool) -> void:
	var files: Array = entry.get("files", [])
	if files.is_empty():
		return                                  # familia/evento sin samples -> silencio
	var stream := _stream(str(files[randi() % files.size()]))
	if stream == null:
		return                                  # archivo faltante -> silencio
	var cat := str(entry.get("category", "ui"))
	var player := _acquire(cat)
	if player == null:
		return

	# pitch: jitter base * multiplicadores (tamano/racha)
	var pr: Array = entry.get("pitch", [1.0, 1.0])
	var pitch := randf_range(float(pr[0]), float(pr[1])) * pitch_mult
	player.pitch_scale = clampf(pitch, 0.5, 2.0)

	# volumen: base de categoria (presupuesto de mezcla) + ganancia del evento
	#          + atenuacion por distancia + lider/resto.
	var db := _cat_base_db(cat) + float(entry.get("gain_db", 0.0)) + extra_db
	if positional:
		db += _distance_db(pos)
	player.stream = stream
	player.volume_db = db
	player.play()
	_voice_cat[player] = cat
	_voice_start[player] = Time.get_ticks_msec()

## Consigue una voz para la categoria: libre si hay; si la categoria llego a su
## limite, roba la mas vieja de esa categoria; si todo el pool esta ocupado, roba
## la mas vieja global. (Limite de voces + robo del mas viejo, SONIDOS.md.)
func _acquire(cat: String) -> AudioStreamPlayer:
	var max_voices := int(_cat(cat).get("max_voices", 4))
	var active: Array = []
	var free: AudioStreamPlayer = null
	for p in _pool:
		if p.playing:
			if _voice_cat[p] == cat:
				active.append(p)
		elif free == null:
			free = p
	if active.size() >= max_voices:
		return _oldest(active)                  # robo dentro de la categoria
	if free != null:
		return free
	# pool entero ocupado: roba el mas viejo global
	return _oldest(_pool)

func _oldest(players: Array) -> AudioStreamPlayer:
	var best: AudioStreamPlayer = null
	var best_t := 0x7fffffff
	for p in players:
		var t := int(_voice_start.get(p, 0))
		if t < best_t:
			best_t = t
			best = p
	if best != null:
		best.stop()
	return best

# ---------- señales de gameplay ----------

func _on_damage_dealt(pos: Vector2, _amount: float, _is_crit: bool) -> void:
	# Impacto: audible en TODO el radio visible de la camara (dentro de full_px la
	# atenuacion es 0). Fuera de pantalla se atenua SUAVE via _distance_db, y recien
	# se descarta pasado silent_px (impacto lejano = ruido inutil). + cooldown agresivo.
	var pl := _player()
	if pl == null:
		return
	var gate := float(_rules.get("distance", {}).get("silent_px", 1600.0))
	if pos.distance_to(pl.global_position) > gate:
		return
	play_event("impacto", pos)

func _on_player_damaged(_amount: float, is_dot: bool) -> void:
	if is_dot:
		# tick de Enfermedad/veneno: mas bajo y con su propio cooldown para no spamear.
		if not _cooldown_ok("dot_hurt", 400):
			return
	var key := _hurt_event_key()
	if key == "":
		return   # personaje sin voz (opcion Vaca): daño sin grito
	_play_db_event(key, -6.0 if is_dot else 0.0)

## Voz de daño segun el GENERO del personaje (24.B). Campo 'voice' en characters.json:
## 'female' -> voz femenina (Mujer del granjero, Bruja); 'none' -> sin voz; cualquier
## otro valor o ausente -> masculina. Se resuelve en vivo para poder cambiarlo sin codigo.
func _hurt_event_key() -> String:
	var voice := str(GameData.character_def(GameState.character_id).get("voice", "male"))
	match voice:
		"female":
			return "player_hurt_female" if _events.has("player_hurt_female") else "player_hurt_male"
		"none":
			return ""
		_:
			return "player_hurt_male"

func _on_player_died() -> void:
	play_event("player_death")

func _on_level_up(_lvl: int) -> void:
	play_event("level_up")

func _on_wave_started(_n: int, _t: int) -> void:
	play_event("wave_start")

func _on_wave_ended(wave: int) -> void:
	# Logro sutil de fin de ronda. En la ronda FINAL manda la victoria (no lo pisamos).
	if wave >= GameState.total_waves:
		return
	play_event("wave_complete")

func _on_tier_activated(_text: String) -> void:
	# Escalon de categoria (2/4/6/8/10 de VICIOS, GRANJA, etc.): la build crece.
	# El cooldown del evento (audio.json) evita rafagas si un item cruza varios a la vez.
	play_event("tier_up")

func _play_db_event(key: String, extra_db: float) -> void:
	if not _enabled or not _events.has(key):
		return
	var entry: Dictionary = _events[key]
	var cd := int(entry.get("cooldown_ms", 0))
	if cd > 0 and not _cooldown_ok("ev:" + key, cd):
		return
	_play_entry(key, entry, Vector2.ZERO, 1.0, extra_db, bool(entry.get("positional", true)))

# ---------- ducking de la musica ----------

func _register_shot() -> void:
	var now := Time.get_ticks_msec()
	_shot_times.append(now)
	var window := int(_rules.get("duck", {}).get("window_ms", 350))
	while _shot_times.size() > 0 and now - int(_shot_times[0]) > window:
		_shot_times.pop_front()
	var duck: Dictionary = _rules.get("duck", {})
	if _shot_times.size() >= int(duck.get("trigger_shots", 5)):
		_duck_until_ms = now + int(duck.get("release_ms", 450))
		_music_target_db = _music_base_db + float(duck.get("music_db", -3.0))

func _update_duck() -> void:
	var now := Time.get_ticks_msec()
	if now > _duck_until_ms and _music_target_db != _music_base_db:
		_music_target_db = _music_base_db
	var mi := AudioServer.get_bus_index("Music")
	if mi == -1:
		return
	var cur := AudioServer.get_bus_volume_db(mi)
	if absf(cur - _music_target_db) > 0.05:
		AudioServer.set_bus_volume_db(mi, lerpf(cur, _music_target_db, 0.2))

# ---------- helpers de reglas ----------

func _cooldown_ok(key: String, cd_ms: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_cd_by_key.get(key, -100000)) < cd_ms:
		return false
	_cd_by_key[key] = now
	return true

## Pitch por tamano del bicho: chico = agudo, grande = grave (SONIDOS.md).
func _size_pitch(size: float) -> float:
	return clampf(1.25 - size * 0.018, 0.80, 1.18)

## Atenuacion en dB por distancia al jugador (0 dB cerca -> min_db lejos).
func _distance_db(pos: Vector2) -> float:
	var pl := _player()
	if pl == null:
		return 0.0
	var d: Dictionary = _rules.get("distance", {})
	var full := float(d.get("full_px", 280.0))
	var silent := float(d.get("silent_px", 1150.0))
	var min_db := float(d.get("min_db", -20.0))
	var dist := pos.distance_to(pl.global_position)
	if dist <= full:
		return 0.0
	var t := clampf((dist - full) / maxf(1.0, silent - full), 0.0, 1.0)
	return lerpf(0.0, min_db, t)

func _cat(cat: String) -> Dictionary:
	return _categories.get(cat, {})

func _cat_base_db(cat: String) -> float:
	return float(_cat(cat).get("base_db", -6.0))

## Resuelve la familia de un arma: campo 'sfx' (canonico) o, si falta, por behavior.
func _resolve_family(def: Dictionary) -> String:
	var fam := str(def.get("sfx", ""))
	if fam != "":
		return fam
	return str(_family_by_behavior.get(str(def.get("behavior", "")), ""))

## El arma "lider" (mayor dano base efectivo de la build) suena a volumen pleno.
func _is_leader(def: Dictionary) -> bool:
	var pl := _player()
	if pl == null or not ("weapons" in pl):
		return true
	var my_id := str(def.get("id", ""))
	var best_id := ""
	var best := -1.0
	for w in pl.weapons:
		if not is_instance_valid(w):
			continue
		var wd: Dictionary = w.def
		var dmg := float(wd.get("damage", 0.0)) * GameData.rank_mult(int(w.rank))
		if dmg > best:
			best = dmg
			best_id = str(wd.get("id", ""))
	return best_id == "" or best_id == my_id

func _closest_to_player(buffer: Array) -> Dictionary:
	var pl := _player()
	if pl == null:
		return buffer[0]
	var best: Dictionary = buffer[0]
	var best_d := INF
	for k in buffer:
		var d: float = (k["pos"] as Vector2).distance_squared_to(pl.global_position)
		if d < best_d:
			best_d = d
			best = k
	return best

func _player() -> Node:
	if is_instance_valid(_player_ref):
		return _player_ref
	_player_ref = GameState.player if is_instance_valid(GameState.player) else null
	return _player_ref

# ---------- carga de streams (con fallback silencioso) ----------

func _stream(rel_path: String) -> AudioStream:
	if _stream_cache.has(rel_path):
		return _stream_cache[rel_path]
	var res_path := AUDIO_ROOT + rel_path
	var st: AudioStream = null
	if ResourceLoader.exists(res_path):
		st = ResourceLoader.load(res_path)
	if st == null:
		# Sin depender del sistema de importacion (robusto en headless/checkout limpio).
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(res_path):
			st = AudioStreamOggVorbis.load_from_file(abs_path)
	if st == null:
		push_warning("Audio: falta " + res_path + " (silencio)")
	_stream_cache[rel_path] = st
	return st

# ---------- API opciones (buses) ----------

func set_bus_db(bus_name: String, db: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i != -1:
		AudioServer.set_bus_volume_db(i, db)
		if bus_name == "Music":
			_music_base_db = db
			_music_target_db = db

# ---------- introspeccion para el arnes (GM_AUDIOTEST) ----------

func _test_state() -> Dictionary:
	var active := 0
	var by_cat := {}
	for p in _pool:
		if p.playing:
			active += 1
			var c := str(_voice_cat[p])
			by_cat[c] = int(by_cat.get(c, 0)) + 1
	return {
		"enabled": _enabled,
		"pool": _pool.size(),
		"active": active,
		"by_cat": by_cat,
		"ladder": _ladder,
		"events": _events.size(),
		"families": _families.size(),
		"families_with_files": _count_family_files(),
	}

func _count_family_files() -> int:
	var c := 0
	for k in _families:
		if (_families[k].get("files", []) as Array).size() > 0:
			c += 1
	return c

# ---------- ARNES GM_AUDIOTEST: verifica motor + reglas sin depender de audio real ----------

var _t_fail: int = 0
var _t_ok: int = 0

func _chk(cond: bool, msg: String) -> void:
	if cond:
		_t_ok += 1
	else:
		_t_fail += 1
		print("  FAIL: " + msg)

func _run_audiotest() -> void:
	print("===== GM_AUDIOTEST =====")
	var st := _test_state()
	# 1) Carga de datos y pool.
	_chk(st["enabled"], "audio deshabilitado")
	_chk(st["pool"] == int(_rules.get("voices_total", 24)), "pool != voices_total (%s)" % st["pool"])
	_chk(st["families"] == 14, "familias != 14 (%s)" % st["families"])
	_chk(st["families_with_files"] == 14, "familias con samples != 14 (todas pobladas) (%s)" % st["families_with_files"])
	_chk(st["events"] >= 11, "eventos < 11 (%s)" % st["events"])

	# 2) Todos los .ogg de la Etapa 1 cargan (event pools + 3 familias pobladas).
	var missing := 0
	for key in _events:
		for rel in _events[key].get("files", []):
			if _stream(str(rel)) == null:
				missing += 1
				print("  falta ogg evento: " + str(rel))
	for fam in _families:
		for rel in _families[fam].get("files", []):
			if _stream(str(rel)) == null:
				missing += 1
				print("  falta ogg familia: " + str(rel))
	_chk(missing == 0, "%d oggs no cargaron" % missing)

	# 3) Cooldown genérico: 1ra vez ok, 2da inmediata bloqueada.
	_cd_by_key.clear()
	_chk(_cooldown_ok("t", 100) == true, "cooldown 1ra vez deberia pasar")
	_chk(_cooldown_ok("t", 100) == false, "cooldown inmediato deberia bloquear")

	# 4) Escalera de pitch por racha: sube +2% acumulativo, tope +20%, reset tras 1s.
	_ladder = 0.0
	_last_kill_ms = -100000
	var now := Time.get_ticks_msec()
	_advance_ladder(1, now)
	_chk(absf(_ladder - 0.02) < 1e-4, "ladder tras 1 kill != 0.02 (%.4f)" % _ladder)
	for i in 40:
		_advance_ladder(1, now)
	_chk(absf(_ladder - float(_rules.get("pop_ladder_cap", 0.20))) < 1e-4, "ladder no topeo en cap (%.4f)" % _ladder)
	_advance_ladder(1, now + 5000)   # 5s despues -> reset y +1 paso
	_chk(absf(_ladder - 0.02) < 1e-4, "ladder no reseteo tras 1s sin matar (%.4f)" % _ladder)

	# 5) Decisión de pop: multi-kill, cooldown global, elite.
	_last_pop_ms = -100000
	_chk(_pop_decision(5, 1000, false) == "muerte_gorda", "5 kills deberia ser pop gordo")
	_chk(_pop_decision(8, 1000, false) == "muerte_gorda", "8 kills deberia ser pop gordo")
	_last_pop_ms = 1000
	_chk(_pop_decision(1, 1030, false) == "", "pop dentro del cooldown (30ms) deberia ser silencio")
	_chk(_pop_decision(1, 1080, false) == "muerte", "pop pasado el cooldown (80ms) deberia sonar")
	_chk(_pop_decision(1, 2000, true) == "muerte_gorda", "elite deberia usar variante gorda")

	# 6) Pitch por tamaño: chico = agudo, grande = grave.
	_chk(_size_pitch(7.0) > _size_pitch(13.0), "gallina deberia ser mas aguda que caminante")
	_chk(_size_pitch(13.0) > _size_pitch(20.0), "caminante deberia ser mas aguda que gordo")
	_chk(_size_pitch(30.0) >= 0.80, "pitch grave no deberia bajar del piso 0.80")

	# 7) Atenuación por distancia (con jugador stub en el origen).
	var stub := Node2D.new()
	add_child(stub)
	stub.global_position = Vector2.ZERO
	_player_ref = stub
	# full_px=720 => TODO lo visible (incluida la esquina ~734px) suena a 0 dB.
	_chk(absf(_distance_db(Vector2(100, 0))) < 0.01, "cerca deberia ser 0 dB")
	_chk(absf(_distance_db(Vector2(700, 0))) < 0.01, "dentro del radio visible deberia ser 0 dB")
	_chk(_distance_db(Vector2(2000, 0)) <= float(_rules.get("distance", {}).get("min_db", -20.0)) + 0.5, "lejos (fuera de pantalla) deberia atenuar al piso")
	_chk(_distance_db(Vector2(1100, 0)) < 0.0, "fuera de pantalla deberia atenuar algo (suave)")
	stub.queue_free()
	_player_ref = null

	# 8) Resolución de familia: campo sfx canónico + fallback por behavior.
	_chk(_resolve_family({"sfx": "rifle_semiauto"}) == "rifle_semiauto", "sfx explicito deberia ganar")
	_chk(_resolve_family({"behavior": "shoot_cone"}) == "escopeta", "fallback por behavior fallo")
	_chk(_resolve_family({}) == "", "sin sfx ni behavior deberia dar ''")

	# 9) Familia inexistente -> silenciosa, no crashea (red de seguridad).
	play_weapon({"id": "x", "sfx": "no_existe", "behavior": "?", "damage": 10}, Vector2.ZERO)
	_chk(true, "play_weapon de familia inexistente no deberia crashear")

	# 10) Límite de voces por categoría (best-effort; depende de playing bajo dummy driver).
	var probe: AudioStreamPlayer = _pool[0]
	probe.stream = _stream(str(_events["muerte"]["files"][0]))
	probe.play()
	await get_tree().process_frame
	if probe.playing:
		for i in 12:
			_play_entry("muerte", _events["muerte"], Vector2.ZERO, 1.0, 0.0, false)
		var s2 := _test_state()
		var pops := int(s2["by_cat"].get("zombie_pop", 0))
		_chk(pops <= int(_cat("zombie_pop").get("max_voices", 4)), "voces zombie_pop excedieron el limite (%d)" % pops)
	else:
		print("  (nota: driver dummy no reporta playing; salto assert de voces)")
		_t_ok += 1

	print("AUDIOTEST: %d OK, %d FAIL" % [_t_ok, _t_fail])
	if _t_fail == 0:
		print("AUDIOTEST PASS")
	else:
		print("AUDIOTEST FAIL")
	get_tree().quit(0 if _t_fail == 0 else 1)
