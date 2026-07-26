## WaveManager: controla las 20 rondas. Spawnea enemigos DESDE LA TIERRA en
## cualquier punto del patio (con anillo de exclusión), desde un pool filtrado por
## dificultad. Escalado por curvas (run_config.json) + dificultad.
extends Node

const ARENA := Vector2(920, 500)         # medio-tamaño del área spawneable (Fase 10: vuelve al tamaño pre-Fase9)
const EXCLUSION := 150.0                  # radio alrededor del jugador sin spawns
const BOSS_SCENE := preload("res://scenes/actors/Boss.tscn")
const TAPER_SECONDS := 7.0               # últimos segundos: la horda afloja
const TAPER_INTERVAL_MULT := 4.0         # cuánto se estira el intervalo al final

var _cfg: Dictionary = {}
var _pool: Array = []                     # enemigos disponibles esta dificultad
var _wave_active: bool = false
var _wave_time: float = 0.0
var _wave_duration: float = 20.0
var _spawn_timer: float = 0.0
var _spawn_interval: float = 0.8
var _to_spawn: int = 0
var _elite_spawned: bool = false
var _elite_time: float = 0.0
var _is_boss_wave: bool = false
var _boss: Node = null
var _cursed_wave: int = 0                 # dif 5+: ronda maldita (doble spawns/drops)
# Instrumentación de densidad (GM_SPAWNLOG): spawns y pico de activos por ronda.
var _spawned_this_wave: int = 0
var _peak_active: int = 0
var _peak_near: int = 0                    # pico de activos CERCA del jugador (rodeo real)
const NEAR_RADIUS := 700.0                 # ~lo que se ve en pantalla alrededor del jugador
# Instrumentación de BALANCE (GM_TTK): daño del jugador, HP de enemigo normal y kills
# por ronda -> DPS y TTK para ver dónde la build supera la curva de HP (Balance pase 3).
var _bal_dmg: float = 0.0                  # daño total que reparte el jugador esta ronda
var _bal_kills: int = 0
var _bal_hp_sum: float = 0.0               # suma de HP efectivo de enemigos NORMALES spawneados
var _bal_hp_n: int = 0

func _ready() -> void:
	_cfg = GameData.run_config
	GameState.total_waves = int(_cfg.get("total_waves", 20))
	EventBus.player_died.connect(_on_player_died)
	EventBus.request_next_wave.connect(_on_request_next)
	EventBus.boss_died.connect(_on_boss_died)
	if OS.has_environment("GM_TTK"):   # Balance pase 3: DPS/TTK por ronda
		EventBus.damage_dealt.connect(func(_p, a, _c): _bal_dmg += a)
		EventBus.enemy_died.connect(func(_p, _x, _g): _bal_kills += 1)
	if OS.has_environment("GM_ENEMYTEST") or OS.has_environment("GM_BOSSTEST") or OS.has_environment("GM_WEAPONTEST") or OS.has_environment("GM_DMGTEST") or OS.has_environment("GM_FPSTEST"):
		return   # el arné de test maneja los spawns
	await get_tree().process_frame
	start_run()

func start_run() -> void:
	GameState.reset_run()
	var start_gold := int(SaveManager.meta_bonus("start_gold"))   # Huerta: colchón con plata
	if start_gold > 0:
		GameState.add_gold(start_gold)
	# Dif 5+: una "ronda maldita" aleatoria por run (doble spawns y drops).
	_cursed_wave = 0
	if GameState.difficulty >= 5:
		_cursed_wave = randi_range(3, GameState.total_waves - 1)
	EventBus.run_started.emit()
	_start_wave(1)

func _start_wave(n: int) -> void:
	GameState.current_wave = n
	_pool = GameData.enemies_for_difficulty(GameState.difficulty)
	_wave_active = true
	_wave_time = 0.0
	_wave_duration = _duration(n)
	if OS.has_environment("GM_FAST"):
		_wave_duration = minf(_wave_duration, 1.5)
	# Fase 8: la horda NO se agota. Spawn continuo toda la ronda; el freno llega
	# por el intervalo (que decae por ronda) y el taper de los últimos segundos.
	_to_spawn = 999999
	_spawn_interval = _interval(n)
	_spawn_timer = 0.0
	_spawned_this_wave = 0
	_peak_active = 0
	_peak_near = 0
	_bal_dmg = 0.0
	_bal_kills = 0
	_bal_hp_sum = 0.0
	_bal_hp_n = 0
	_elite_spawned = false
	_elite_time = _wave_duration * 0.35
	GameState.wave_time_left = _wave_duration
	EventBus.wave_started.emit(n, GameState.total_waves)

	# Ronda de boss (8 / 14 / 20): spawnea el boss y reduce la horda normal.
	# Fase 8: la ronda de boss dura MÁS (hay que darle tiempo a matarlo) y termina
	# por TIEMPO como todas — matar al jefe NO la corta, solo dropea su Reliquia.
	var boss_def := GameData.boss_for_wave(n)
	_is_boss_wave = not boss_def.is_empty()
	if _is_boss_wave:
		_wave_duration = float(_cfg.get("boss_wave_duration", 75.0))
		if OS.has_environment("GM_FAST"):
			_wave_duration = minf(_wave_duration, 1.5)
		GameState.wave_time_left = _wave_duration
		# F16-4: la horda de fondo ya NO se vacía en rondas de jefe (antes ×2.2 casi
		# despoblaba el mapa). El multiplicador vive en datos (boss_horde_interval_mult).
		_spawn_interval = _interval(n) * float(_cfg.get("boss_horde_interval_mult", 1.25))
		var diff_hp: float = 1.0 + (GameState.difficulty - 1) * 0.15
		_boss = BOSS_SCENE.instantiate()
		GameState.world.add_child(_boss)
		_boss.global_position = Vector2(0, -260)
		# Dif 6: el boss viene con un modificador de élite.
		var boss_mods: Array = _pick_modifiers(3) if GameState.difficulty >= 6 else []
		_boss.setup(boss_def, diff_hp, boss_mods)

func _process(delta: float) -> void:
	if not _wave_active:
		return
	_wave_time += delta
	GameState.wave_time_left = maxf(0.0, _wave_duration - _wave_time)

	if _wave_time < _wave_duration:
		# Dif 6: élite garantizado por ronda (desde la 1). En ronda de boss no hay
		# élite aparte: el jefe ya cumple ese rol.
		if not _is_boss_wave:
			var elite_start: int = 1 if GameState.difficulty >= 6 else int(_cfg.get("elite_start_wave", 5))
			if not _elite_spawned and GameState.current_wave >= elite_start and _wave_time >= _elite_time:
				_spawn_elite()
				_elite_spawned = true
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_group()
			_spawn_timer = _current_interval()
		_peak_active = maxi(_peak_active, EnemyPool.active_count())
		if OS.has_environment("GM_SPAWNLOG"):
			_peak_near = maxi(_peak_near, _count_near())
	else:
		_end_wave()

## Activos dentro de NEAR_RADIUS del jugador (métrica de "rodeo", solo instrumentación).
func _count_near() -> int:
	if GameState.player == null:
		return 0
	var pp: Vector2 = GameState.player.global_position
	var r2 := NEAR_RADIUS * NEAR_RADIUS
	var n := 0
	for e in EnemyPool.active_enemies():
		if is_instance_valid(e) and pp.distance_squared_to(e.global_position) <= r2:
			n += 1
	return n

func _end_wave() -> void:
	_wave_active = false
	if OS.has_environment("GM_SPAWNLOG"):
		var t: float = maxf(0.001, _wave_time)
		print("SPAWNLOG wave=%d dur=%.1fs spawned=%d rate=%.0f/min peak_active=%d peak_near=%d rate_mult=%.2f gold_acum=%d xp_lvl=%d" % [
			GameState.current_wave, t, _spawned_this_wave, _spawned_this_wave / t * 60.0,
			_peak_active, _peak_near, float(_cfg.get("spawn_rate_mult", 1.0)), GameState.total_gold_earned, GameState.level])
	if OS.has_environment("GM_TTK"):
		# TTK (foco) = HP_enemigo / DPS_jugador. killpower = DPS / HP = enemigos/seg que
		# el jugador PODRÍA matar. spawn_rate = enemigos/seg que ENTRAN. Si killpower >>
		# spawn_rate en rondas altas, la ronda es trivial: la build supera la curva de HP.
		var t: float = maxf(0.001, _wave_time)
		var ehp: float = _bal_hp_sum / maxf(1.0, float(_bal_hp_n))
		var dps: float = _bal_dmg / t
		var ttk: float = ehp / maxf(1.0, dps)
		var killpower: float = dps / maxf(1.0, ehp)
		var spawn_rate: float = float(_spawned_this_wave) / t
		print("TTK wave=%d boss=%d hp_mult=%.2f enemy_hp=%.1f dps=%.0f ttk=%.2f killpower=%.2f spawn_rate=%.2f kills=%d lvl=%d" % [
			GameState.current_wave, 1 if _is_boss_wave else 0, _hp_mult(GameState.current_wave),
			ehp, dps, ttk, killpower, spawn_rate, _bal_kills, GameState.level])
	# Si la ronda de boss se acabó por tiempo con el jefe VIVO, el jefe se retira
	# (no dropea Reliquia: había que matarlo). Ocultamos su barra.
	if _is_boss_wave and is_instance_valid(_boss):
		_boss.queue_free()
		EventBus.boss_died.emit()
	_is_boss_wave = false
	_boss = null
	EnemyPool.clear_active()
	GameState.apply_harvest()
	EventBus.wave_ended.emit(GameState.current_wave)
	if GameState.current_wave >= GameState.total_waves:
		GameState.run_over = true
		EventBus.run_won.emit()

func _on_request_next() -> void:
	if not GameState.run_over:
		_start_wave(GameState.current_wave + 1)

## El jefe murió: la ronda NO termina (sigue por tiempo). Solo dejamos de tratarla
## como ronda de boss para que la horda/élites normales retomen su ritmo.
func _on_boss_died() -> void:
	_is_boss_wave = false
	_boss = null

func _on_player_died() -> void:
	_wave_active = false
	_is_boss_wave = false
	if is_instance_valid(_boss):
		_boss.queue_free()
	_boss = null
	EnemyPool.clear_active()

# ---------- Spawns ----------

func _spawn_group() -> void:
	var e := _weighted_enemy()
	if e.is_empty():
		_to_spawn -= 1
		return
	var count := 1
	if e.has("group"):
		count = mini(int(e["group"]), maxi(1, _to_spawn))
	_to_spawn -= count
	_spawned_this_wave += count
	var mods := _mods(GameState.current_wave, false)
	if OS.has_environment("GM_TTK"):   # HP efectivo del enemigo normal (curva de HP)
		var eff_hp: float = float(e.get("max_hp", 20)) * float(mods.get("hp", 1.0)) * float(_cfg.get("enemy_hp_mult", 1.0))
		_bal_hp_sum += eff_hp * count
		_bal_hp_n += count
	var behavior := str(e.get("behavior", "walker"))
	var base_pos := _spawn_pos_for(behavior)
	for i in count:
		var pos := base_pos
		if count > 1:
			pos += Vector2(randf_range(-40, 40), randf_range(-40, 40))
		EnemyPool.spawn(e, pos, mods)

func _spawn_elite() -> void:
	var base := _elite_base()
	if base.is_empty():
		return
	EnemyPool.spawn(base, _spawn_pos_for("walker"), _mods(GameState.current_wave, true))
	_spawned_this_wave += 1

func _weighted_enemy() -> Dictionary:
	if _pool.is_empty():
		return {}
	var total := 0.0
	for e in _pool:
		total += float(e.get("weight", 1.0))
	var r := randf() * total
	for e in _pool:
		r -= float(e.get("weight", 1.0))
		if r <= 0.0:
			return e
	return _pool[0]

## Élites: un enemigo base "de persecución" (no escupidor/cuervo/etc.).
func _elite_base() -> Dictionary:
	var candidates: Array = _pool.filter(func(e): return str(e.get("behavior", "")) in ["walker", "fat", "runner"])
	if candidates.is_empty():
		candidates = _pool
	if candidates.is_empty():
		return {}
	return candidates[randi() % candidates.size()]

func _spawn_pos_for(behavior: String) -> Vector2:
	match behavior:
		"burrower":
			# Emerge PEGADO al jugador (ignora el anillo de exclusión).
			var a := randf() * TAU
			return _clamp_arena(GameState.player.global_position + Vector2(cos(a), sin(a)) * randf_range(50.0, 110.0))
		"ghost_bus":
			return _edge_pos()
		_:
			return _random_spawn_pos()

## Punto libre en el patio, fuera del anillo de exclusión y de obstáculos.
func _random_spawn_pos() -> Vector2:
	var pp: Vector2 = GameState.player.global_position
	# Estampida: masa desde un solo lado.
	var side := Events.spawn_side()
	if side >= 0:
		for i in 10:
			var pos := _side_pos(side)
			if pos.distance_to(pp) >= EXCLUSION and not _blocked(pos):
				return pos
	for i in 14:
		var pos := Vector2(randf_range(-ARENA.x, ARENA.x), randf_range(-ARENA.y, ARENA.y))
		if pos.distance_to(pp) >= EXCLUSION and not _blocked(pos):
			return pos
	var a := randf() * TAU
	return _clamp_arena(pp + Vector2(cos(a), sin(a)) * EXCLUSION * 1.4)

func _edge_pos() -> Vector2:
	return _side_pos(randi() % 4)

func _side_pos(side: int) -> Vector2:
	match side:
		0: return Vector2(-ARENA.x, randf_range(-ARENA.y, ARENA.y))
		1: return Vector2(ARENA.x, randf_range(-ARENA.y, ARENA.y))
		2: return Vector2(randf_range(-ARENA.x, ARENA.x), -ARENA.y)
		_: return Vector2(randf_range(-ARENA.x, ARENA.x), ARENA.y)

## True si el punto cae dentro de un obstáculo.
func _blocked(pos: Vector2) -> bool:
	for o in GameState.obstacles:
		if pos.distance_to(o["pos"]) < float(o["radius"]) + 24.0:
			return true
	return false

func _clamp_arena(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, -ARENA.x, ARENA.x), clampf(pos.y, -ARENA.y, ARENA.y))

# ---------- Curvas de escalado ----------

func _duration(w: int) -> float:
	var base: float = float(_cfg.get("duration_base", 20))
	var max_d: float = float(_cfg.get("duration_max", 60))
	var total: int = maxi(GameState.total_waves - 1, 1)
	return lerpf(base, max_d, float(w - 1) / float(total))

func _spawn_count(w: int) -> int:
	var base: int = int(_cfg.get("spawn_base_count", 8))
	var per: int = int(_cfg.get("spawn_per_wave", 5))
	var count: float = base + per * (w - 1)
	if _in_pinch(w):
		count *= 1.0 + float(_cfg.get("count_pinch_bonus", 0.30))
	return int(round(count))

func _interval(w: int) -> float:
	var base: float = float(_cfg.get("spawn_interval_base", 0.90))
	var minimum: float = float(_cfg.get("spawn_interval_min", 0.28))
	var decay: float = float(_cfg.get("spawn_interval_decay", 0.03))
	return maxf(minimum, base - decay * (w - 1))

## Intervalo de spawn efectivo AHORA: base de la ronda, más denso en ronda maldita,
## y estirado gradualmente en los últimos TAPER_SECONDS para no terminar en multitud.
func _current_interval() -> float:
	var iv := _spawn_interval / maxf(0.1, float(_cfg.get("spawn_rate_mult", 1.0)))   # Fase 10: +densidad
	# Fase 23: la CANTIDAD de spawn sube por ronda (spawn_geom^(w-1), def 1.12 = +12%/ronda):
	# el intervalo se acorta geométricamente. Ajustable en vivo (panel muestra "enemigos activos").
	iv /= pow(float(_cfg.get("spawn_geom", 1.12)), maxf(0.0, float(GameState.current_wave - 1)))
	# Balance pase 3: hordas más densas en el late-game (r15+) para que el rodeo no
	# baje aunque la build mate rápido — la HP geométrica sola dejaba el mapa ralo.
	if GameState.current_wave >= int(_cfg.get("late_spawn_from", 15)):
		iv /= maxf(1.0, float(_cfg.get("spawn_late_mult", 1.4)))
	if GameState.current_wave == _cursed_wave:
		iv *= 0.5   # ronda maldita: el doble de densidad
	var time_left := _wave_duration - _wave_time
	if time_left < TAPER_SECONDS:
		var t: float = clampf((TAPER_SECONDS - time_left) / TAPER_SECONDS, 0.0, 1.0)
		iv *= lerpf(1.0, TAPER_INTERVAL_MULT, t)
	return iv

## Curva de HP del enemigo normal por ronda. Balance pase 3: el tramo LATE (post
## pinch_end) pasó de ADITIVO a GEOMÉTRICO. Con aditivo, el mismo +0.10 sobre una
## base ya ~4.0 daba +2%/ronda -> la HP se aplanaba en r15-20 mientras el DPS de la
## build se duplicaba (medido con GM_TTK). Geométrico = % CONSTANTE que no se aplana
## al crecer la base: hp_late_geom^(rondas tras pinch_end). Empinado para que las
## rondas finales exijan build completa (supera apenas el crecimiento de DPS medido).
## 21.B: la curva MID (r8-14) era muy plana — el tramo aditivo +0.30 sobre una base
## ya ~4 daba poco % por ronda mientras la build crecía. Ahora hay UN knee (pinch_start):
## early ADITIVO r2..knee-1, y GEOMÉTRICO (% constante que no se aplana) de knee a r20.
## Empina r10-20 sin explotar el final (validado en balance_audit.py).
## Fase 23: HP del enemigo GEOMÉTRICO desde la ronda 1 (hp_late_geom por ronda, def 1.18).
## Que la ronda 10 se sienta claramente distinta de la 3. Antes había un knee en r8
## (aditivo temprano + geométrico tardío); ahora es geométrico puro desde r1 (decisión de
## Pedro). Ajustable en vivo desde el panel (slider "HP enem. +/ronda").
func _hp_mult(w: int) -> float:
	return pow(float(_cfg.get("hp_late_geom", 1.18)), maxf(0.0, float(w - 1)))

## Fase 23: daño del enemigo geométrico, MÁS SUAVE que el HP (enemy_dmg_geom por ronda,
## def 1.06). Un golpe en r15 duele más que en r3 sin explotar. Antes era aditivo (dmg_slope).
func _dmg_mult(w: int) -> float:
	return pow(float(_cfg.get("enemy_dmg_geom", 1.06)), maxf(0.0, float(w - 1)))

func _spd_mult(w: int) -> float:
	var cap: float = float(_cfg.get("spd_cap", 1.35))
	return minf(cap, 1.0 + float(_cfg.get("spd_slope", 0.012)) * (w - 1))

func _in_pinch(w: int) -> bool:
	return w >= int(_cfg.get("pinch_start", 8)) and w <= int(_cfg.get("pinch_end", 14))

func _mods(w: int, elite: bool) -> Dictionary:
	var diff: int = GameState.difficulty
	var diff_hp: float = (1.0 + (diff - 1) * 0.15) * (1.0 + GameState.apuesta_value("enemy_hp"))
	var diff_dmg: float = (1.0 + (diff - 1) * 0.08) * (1.0 + GameState.apuesta_value("enemy_dmg"))
	var m := {
		"hp": _hp_mult(w) * diff_hp,
		"damage": _dmg_mult(w) * diff_dmg,
		"speed": _spd_mult(w) * Events.enemy_speed_mult(),
		"gold": 1.0,
	}
	if elite:
		m["hp"] = m["hp"] * float(_cfg.get("elite_hp_mult", 6.0)) * GameState.player.elite_hp_mult
		m["gold"] = float(_cfg.get("elite_gold_mult", 3.0))
		m["size"] = float(_cfg.get("elite_size_mult", 1.9))
		m["speed"] = m["speed"] * 0.8
		m["is_elite"] = true
		m["color"] = Color(0.72, 0.32, 0.85)
		m["modifiers"] = _pick_modifiers(diff)
	if GameState.current_wave == _cursed_wave:
		m["gold"] = float(m["gold"]) * 2.0   # ronda maldita: doble drops
	m["gold"] = float(m["gold"]) * Events.gold_mult() * (1.0 + GameState.apuesta_value("gold_mult"))
	return m

## Elige 1-2 modificadores según dificultad, evitando combos prohibidos.
func _pick_modifiers(diff: int) -> Array:
	var n := 1 if diff < 4 else 2
	var pool: Array = GameData.elite_modifiers.duplicate()
	var chosen: Array = []
	while chosen.size() < n and not pool.is_empty():
		var m: Dictionary = pool[randi() % pool.size()]
		pool.erase(m)
		var id: String = m["id"]
		if _banned_combo(chosen, id):
			continue
		chosen.append(id)
	return chosen

func _banned_combo(chosen: Array, id: String) -> bool:
	# Blindado + Sanguijuela puede ser injugable en dif. altas.
	if id == "blindado" and "sanguijuela" in chosen:
		return true
	if id == "sanguijuela" and "blindado" in chosen:
		return true
	return false

# ---------- Panel de ajuste en vivo (Fase 22.A, solo dev) ----------

## Salta directo a la ronda n: limpia la horda y el jefe actual y arranca la ronda.
## El menú/pausa lo maneja main.debug_jump_to_wave (este solo toca la simulación).
func debug_jump_to_wave(n: int) -> void:
	EnemyPool.clear_active()
	if is_instance_valid(_boss):
		_boss.queue_free()
		_boss = null
	_is_boss_wave = false
	GameState.run_over = false
	_start_wave(clampi(n, 1, GameState.total_waves))

## Fuerza un jefe AHORA en la ronda actual (para probar la pelea sin llegar a r8/14/20).
func debug_spawn_boss() -> void:
	if is_instance_valid(_boss):
		return
	var list := GameData.bosses_list()
	if list.is_empty():
		return
	var bd: Dictionary = list[randi() % list.size()]
	var diff_hp: float = 1.0 + (GameState.difficulty - 1) * 0.15
	_boss = BOSS_SCENE.instantiate()
	GameState.world.add_child(_boss)
	_boss.global_position = Vector2(0, -260)
	_boss.setup(bd, diff_hp, [])
	_is_boss_wave = true

## HP efectivo de un enemigo común típico a la ronda actual (para el TTK del panel).
## Replica la fórmula de enemy.setup: base * _hp_mult(w) * diff_hp * enemy_hp_mult.
func debug_common_hp() -> float:
	var pool: Array = _pool if not _pool.is_empty() else GameData.enemies_for_difficulty(GameState.difficulty)
	var sum := 0.0
	var cnt := 0
	for e in pool:
		sum += float(e.get("max_hp", 20))
		cnt += 1
	var base: float = sum / maxf(1.0, float(cnt))
	var diff_hp: float = 1.0 + (GameState.difficulty - 1) * 0.15
	return base * _hp_mult(GameState.current_wave) * diff_hp * float(_cfg.get("enemy_hp_mult", 1.0))
