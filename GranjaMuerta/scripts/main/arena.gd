## Arena: la granja. Registra el contenedor de mundo, inicializa el pool y
## traduce eventos (muerte de enemigo / daño) en pickups y números flotantes.
extends Node2D

const PICKUP_SCENE := preload("res://scenes/pickups/Pickup.tscn")
const DAMAGE_NUMBER_SCENE := preload("res://scenes/ui/DamageNumber.tscn")
const CLOTHING_DROP_SCENE := preload("res://scenes/pickups/ClothingDrop.tscn")
const OBSTACLE_SCENE := preload("res://scenes/map/Obstacle.tscn")

# Prob. de drop de vestimenta al morir un élite (escala con Suerte).
const ELITE_DROP_BASE := 0.30
const ELITE_DROP_LUCK := 0.006

## Iluminación por dificultad (Fase 9): tinte del CanvasModulate del mundo.
## Mediodía (dif 1) → noche pura (dif 6). Solo tiñe la capa del mundo; la UI queda
## en otras CanvasLayers, siempre nítida. (Ver tabla de MAPA.md.)
const LIGHTING := {
	1: Color(1.00, 1.00, 0.98),   # mediodía: pleno sol
	2: Color(1.00, 0.94, 0.82),   # media tarde: cálido
	3: Color(1.00, 0.80, 0.58),   # atardecer: dorado/naranja
	4: Color(0.74, 0.76, 0.92),   # crepúsculo: azulado
	5: Color(0.52, 0.56, 0.82),   # anochecer: luna alta
	6: Color(0.34, 0.38, 0.62),   # noche pura: oscuro (drops/fuego resaltan por brillo propio)
}

const VISIBLE_WIDTH := 1200.0   # ancho de mundo visible alrededor del jugador (Fase 10: cámara que sigue)

@onready var spawns: Node2D = $Spawns
@onready var lighting: CanvasModulate = $Lighting

func _ready() -> void:
	GameState.world = spawns
	GameState.obstacles.clear()   # Fase 9: patio limpio (sin obstáculos), como pide MAPA.md
	EnemyPool.setup(spawns)
	_apply_lighting()
	_fit_camera()
	EventBus.enemy_died.connect(_on_enemy_died)

## La cámara vive en el Player (Fase 10: sigue al personaje con suavizado). Acá solo
## fijamos el zoom para que muestre ~VISIBLE_WIDTH de mundo, compensando el SubViewport
## de pixelación (que reduce la resolución interna por pixel_shrink).
func _fit_camera() -> void:
	if GameState.player == null:
		return
	var cam := GameState.player.get_node_or_null("Camera2D")
	if cam == null:
		return
	var shrink: float = maxf(1.0, float(GameData.run_config.get("pixel_shrink", 2)))
	var internal_w := 1280.0 / shrink
	var z: float = internal_w / VISIBLE_WIDTH
	cam.zoom = Vector2(z, z)
	EventBus.elite_died.connect(_on_elite_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_healed.connect(_on_player_healed)
	EventBus.wave_ended.connect(_on_wave_ended)
	if OS.has_environment("GM_ENEMYTEST"):
		call_deferred("_run_enemy_test")
	if OS.has_environment("GM_BOSSTEST"):
		call_deferred("_run_boss_test")
	if OS.has_environment("GM_WEAPONTEST"):
		call_deferred("_run_weapon_test")
	if OS.has_environment("GM_DMGTEST"):
		call_deferred("_run_dmg_test")

const WEAPON_SCENE_TEST := preload("res://scenes/weapons/Weapon.tscn")

## Watchdog del arnés (17.3): ningún test puede colgarse. Si un test no llegó a su
## get_tree().quit() en TEST_TIMEOUT_SEC, imprime FALLO con el estado del pool y aborta
## con código != 0. El timer ignora pausa y time_scale, así que corre pase lo que pase
## (mientras el hilo principal no esté 100% bloqueado; para eso está el kill externo del
## runner tools/run_test.ps1). Devuelve false para poder cortar el test si ya expiró.
var _test_timed_out: bool = false
const TEST_TIMEOUT_SEC := 600.0   # 10 min duros por test de arena (override: GM_TEST_TIMEOUT segundos)

func _arm_test_watchdog(tname: String) -> void:
	_test_timed_out = false
	var secs := TEST_TIMEOUT_SEC
	if OS.has_environment("GM_TEST_TIMEOUT"):
		secs = maxf(1.0, float(OS.get_environment("GM_TEST_TIMEOUT")))
	var wd := get_tree().create_timer(secs, true, false, true)
	wd.timeout.connect(func() -> void:
		_test_timed_out = true
		push_error("%s TIMEOUT tras %ds — el test se colgó (no llegó a quit)" % [tname, int(secs)])
		print("%s TIMEOUT active=%d avail=%d total=%d" % [tname, EnemyPool.active_count(), EnemyPool.available_count(), EnemyPool.total_count()])
		print("%s FALLO" % tname)
		get_tree().quit(1))

## Equipa cada arma, dispara sus hooks (ataque, per_round, per_rank) y verifica
## que no rompe nada ni deja el pool sucio.
func _run_weapon_test() -> void:
	_arm_test_watchdog("WEAPONTEST")
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := true
	for wdef in GameData.weapons:
		var w := WEAPON_SCENE_TEST.instantiate()
		w.setup(wdef, 3)            # setup ANTES de add_child (como en el juego)
		spawns.add_child(w)
		w.global_position = Vector2.ZERO
		for i in 18:
			EnemyPool.spawn(GameData.enemy_def("caminante"), Vector2(randf_range(-140, 140), randf_range(-140, 140)), {})
		await _wait(0.7)           # emerge
		await _wait(1.4)           # deja atacar (dispara on_hit / on_kill / explode)
		EventBus.wave_started.emit(2, 20)   # dispara per_round_stats
		await _wait(0.2)
		w.set_rank(4)              # dispara per_rank_random_stat
		await _wait(0.2)
		for e in EnemyPool.active_enemies().duplicate():
			if is_instance_valid(e):
				e.take_damage(999999.0)
		await _wait(0.5)
		print("WPN %-16s active=%d total=%d" % [wdef.get("id", "?"), EnemyPool.active_count(), EnemyPool.total_count()])
		if EnemyPool.active_count() != 0:
			ok = false
		w.queue_free()
		await _wait(0.1)
	print("WEAPONTEST %s" % ("OK" if ok else "FALLO"))
	get_tree().quit()

## GM_DMGTEST (Fase 24.A): equipa CADA arma y confirma que inflige daño > 0 a enemigos
## de prueba. Aisla el arma (descarta las del personaje) y cuenta el daño real vía la
## señal damage_dealt. Enemigos ESTÁTICOS (stun renovado) en varios anillos para que
## todo arquetipo alcance su zona: melee (r cerca), orbital (anillo), aura/explosivo
## (cúmulo), tiro (línea). Excluye las armas sin daño por diseño (Petaca / Orbe curadora).
var _dmg_accum: float = 0.0
const DMGTEST_SKIP := ["petaca", "orbe_cura"]   # none / heal_orb: no dañan a propósito

func _on_dmgtest_damage(_pos: Vector2, amount: float, _crit: bool) -> void:
	_dmg_accum += amount

func _run_dmg_test() -> void:
	_arm_test_watchdog("DMGTEST")
	await get_tree().process_frame
	await get_tree().process_frame
	EventBus.damage_dealt.connect(_on_dmgtest_damage)
	var center: Vector2 = GameState.player.global_position
	var ok := true
	var broken: Array = []
	# GM_DMGTEST=<weapon_id> testea SOLO ese arma (validación rápida); "1" = todas.
	var only := OS.get_environment("GM_DMGTEST")
	if only == "1":
		only = ""
	for wdef in GameData.weapons:
		var wid := str(wdef.get("id", "?"))
		if only != "" and wid != only:
			continue
		# Aisla: sacá las armas del personaje para que solo cuente ESTE arma.
		for w in GameState.player.weapons.duplicate():
			if is_instance_valid(w):
				w.queue_free()
		GameState.player.weapons.clear()
		await get_tree().process_frame
		# Anillos estáticos de enemigos alrededor del jugador (r=55/95/135).
		_dmgtest_spawn_ring(center, 55.0, 12)
		_dmgtest_spawn_ring(center, 95.0, 16)
		_dmgtest_spawn_ring(center, 135.0, 16)
		await _wait(0.6)                      # que emerjan (EMERGING bloquea daño)
		_dmgtest_restun()
		# El arma se crea DESPUÉS de emerger: así su PRIMER disparo (incluso las de
		# cooldown largo: francotiradores 1.6-1.8s, explosivos hasta 3.2s) cae sobre
		# enemigos VIVOS y cuenta — sin desperdiciarse contra los que aún emergen.
		var w := WEAPON_SCENE_TEST.instantiate()
		w.setup(wdef, 3)
		spawns.add_child(w)
		w.global_position = center
		GameState.player.weapons.append(w)   # algunos rasgos leen player.weapons
		_dmg_accum = 0.0
		# Ventana de ataque (re-stuneando para que no se muevan del anillo).
		for i in 3:
			await _wait(0.35)
			_dmgtest_restun()
		var dealt := _dmg_accum
		var pass_w := dealt > 0.0 or wid in DMGTEST_SKIP
		if not pass_w:
			ok = false
			broken.append(wid)
		print("DMG %-18s dealt=%8.1f %s" % [wid, dealt, "OK" if pass_w else "FALLO (0 daño)"])
		# Limpieza: matar todo y liberar el arma.
		w.queue_free()
		GameState.player.weapons.clear()
		for e in EnemyPool.active_enemies().duplicate():
			if is_instance_valid(e):
				e.take_damage(999999.0)
		await _wait(0.2)
	if broken.is_empty():
		print("DMGTEST armas rotas: NINGUNA")
	else:
		print("DMGTEST armas rotas: %s" % str(broken))
	print("DMGTEST %s" % ("OK" if ok else "FALLO"))
	get_tree().quit(0 if ok else 1)

func _dmgtest_spawn_ring(center: Vector2, radius: float, n: int) -> void:
	for i in n:
		var a := TAU * float(i) / float(n)
		var pos := center + Vector2(cos(a), sin(a)) * radius
		EnemyPool.spawn(GameData.enemy_def("caminante"), pos, { "hp": 400.0 })

func _dmgtest_restun() -> void:
	for e in EnemyPool.active_enemies():
		if is_instance_valid(e) and e.has_method("apply_stun"):
			e.apply_stun(3.0)

const BOSS_SCENE_TEST := preload("res://scenes/actors/Boss.tscn")

func _run_boss_test() -> void:
	_arm_test_watchdog("BOSSTEST")
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := true
	var mod_sets := [[], ["furioso"], ["fertil"]]   # base + 2 modificadores riesgosos
	for wave in [8, 14, 20]:
		for bdef in GameData.bosses[str(wave)]:
			for mods in mod_sets:
				var boss := BOSS_SCENE_TEST.instantiate()
				spawns.add_child(boss)
				boss.global_position = Vector2(0, -220)
				boss.setup(bdef, 0.2, mods)   # hp bajo para matarlo rápido
				await _wait(1.3)              # corre patrones + efectos del modificador
				var guard := 0
				while is_instance_valid(boss) and boss.hp > 0.0 and guard < 400:
					boss.take_damage(999999.0)
					guard += 1
					await get_tree().process_frame
				# Limpia los enemigos que pudo spawnear (Fértil / summon).
				for pass_i in 3:
					for e in EnemyPool.active_enemies().duplicate():
						if is_instance_valid(e):
							e.take_damage(999999.0)
					await _wait(0.3)
				var freed := not is_instance_valid(boss)
				if not freed or EnemyPool.extra_count() != 0 or EnemyPool.active_count() != 0:
					ok = false
				print("BOSS %-18s + %-10s freed=%s active=%d extra=%d" % [bdef.get("id", "?"), str(mods), str(freed), EnemyPool.active_count(), EnemyPool.extra_count()])
	print("BOSSTEST %s" % ("OK" if ok else "FALLO"))
	get_tree().quit()

## Test de calidad: spawnea cada tipo, los mata y verifica que el pool no crece
## (sin leaks). Corré con GM_ENEMYTEST=1 --headless --fixed-fps 60.
func _run_enemy_test() -> void:
	_arm_test_watchdog("ENEMYTEST")
	await get_tree().process_frame
	await get_tree().process_frame
	var base_total := EnemyPool.total_count()
	print("BASELINE pool total=%d" % base_total)
	var ok := true
	for edef in GameData.enemies:
		for i in 25:
			EnemyPool.spawn(edef, _test_pos(), {})
		await _wait(0.6)
		for e in EnemyPool.active_enemies().duplicate():
			if is_instance_valid(e):
				e.take_damage(999999.0)
		await _wait(0.5)
		var act := EnemyPool.active_count()
		print("BEH %-10s active=%d avail=%d total=%d" % [edef.get("behavior", "?"), act, EnemyPool.available_count(), EnemyPool.total_count()])
		if act != 0:
			ok = false
	# Modificadores de élite (incluye Fértil+Maldito → verificar no-loop).
	var base := GameData.enemy_def("caminante")
	var mod_sets := [["furioso"], ["blindado"], ["toxico"], ["magnetico"], ["fertil"], ["maldito"], ["sanguijuela"], ["fertil", "maldito"], ["blindado", "toxico"]]
	for ms in mod_sets:
		for i in 10:
			EnemyPool.spawn(base, _test_pos(), { "is_elite": true, "hp": 0.5, "modifiers": ms })
		await _wait(0.7)
		# Dos pasadas de kill: la 2da limpia los spawns de Fértil.
		for pass_i in 3:
			for e in EnemyPool.active_enemies().duplicate():
				if is_instance_valid(e):
					e.take_damage(999999.0)
			await _wait(0.4)
		print("ELITE %-18s active=%d total=%d" % [str(ms), EnemyPool.active_count(), EnemyPool.total_count()])
		if EnemyPool.active_count() != 0:
			ok = false

	# Estrés: 260 mezclados
	for i in 260:
		EnemyPool.spawn(GameData.enemies[i % GameData.enemies.size()], _test_pos(), {})
	print("STRESS spawned, active=%d total=%d" % [EnemyPool.active_count(), EnemyPool.total_count()])
	await _wait(1.0)
	for e in EnemyPool.active_enemies().duplicate():
		if is_instance_valid(e):
			e.take_damage(999999.0)
	await _wait(0.8)
	print("STRESS cleared: active=%d total=%d" % [EnemyPool.active_count(), EnemyPool.total_count()])
	print("ENEMYTEST %s" % ("OK" if ok and EnemyPool.active_count() == 0 else "FALLO"))
	get_tree().quit()

func _test_pos() -> Vector2:
	return Vector2(randf_range(-400, 400), randf_range(-300, 300))

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

## Al terminar la ronda, recoge las gemas/oro sueltos (evita acumulación).
func _on_wave_ended(_wave: int) -> void:
	for p in get_tree().get_nodes_in_group("pickup"):
		if is_instance_valid(p):
			p.force_collect()

## Aplica el tinte de iluminación de la dificultad actual.
func _apply_lighting() -> void:
	if lighting == null:
		return
	lighting.color = LIGHTING.get(GameState.difficulty, Color(1, 1, 1))

func _on_elite_died(pos: Vector2, _by_crit: bool) -> void:
	if GameData.clothing.is_empty():
		return
	var luck: float = GameState.player.stats.get_stat("luck")
	var drop_bonus := SaveManager.meta_bonus("clothing_drop") / 100.0   # Ropero: naftalina
	drop_bonus += GameState.player.elite_loot_bonus   # Silbato del Capataz
	if randf() < ELITE_DROP_BASE + luck * ELITE_DROP_LUCK + drop_bonus:
		var def: Dictionary = GameData.clothing.pick_random()
		var rank := GameData.roll_rank(GameState.level, luck)
		var drop := CLOTHING_DROP_SCENE.instantiate()
		spawns.add_child(drop)
		drop.global_position = pos
		drop.setup(def["id"], rank)

var _xp_carry: float = 0.0     # acarreo fraccional del nerf de XP (spawn continuo)
var _gold_carry: float = 0.0   # acarreo fraccional del nerf de oro

func _on_enemy_died(pos: Vector2, xp_value: int, gold_value: int) -> void:
	# Fase 8: con spawn continuo hay muchos más enemigos, así que la ganancia por
	# enemigo se escala por xp_mult/gold_mult (run_config), con acarreo fraccional
	# para que valores chicos (1) no se pierdan al truncar.
	var xp_mult: float = float(GameData.run_config.get("xp_mult", 1.0))
	var gold_mult: float = float(GameData.run_config.get("gold_mult", 1.0))
	_xp_carry += xp_value * xp_mult
	var xp_drop := int(_xp_carry)
	_xp_carry -= xp_drop
	if xp_drop > 0:
		var gem := PICKUP_SCENE.instantiate()
		spawns.add_child(gem)
		gem.global_position = pos
		gem.setup(0, xp_drop, _rand_scatter())          # 0 = Kind.XP
	_gold_carry += gold_value * gold_mult
	var gold_drop := int(_gold_carry)
	_gold_carry -= gold_drop
	if gold_drop > 0:
		var coin := PICKUP_SCENE.instantiate()
		spawns.add_child(coin)
		coin.global_position = pos
		coin.setup(1, gold_drop, _rand_scatter())       # 1 = Kind.GOLD

func _on_damage_dealt(pos: Vector2, amount: float, is_crit: bool) -> void:
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	spawns.add_child(dn)
	dn.global_position = pos + Vector2(randf_range(-8, 8), -12)
	dn.setup(amount, is_crit)

const PLAYER_DMG_NUMBER_CAP := 6   # tope de números de daño recibido a la vez (legibilidad)

## Número rojo flotante sobre el jugador por cada golpe/tick recibido.
func _on_player_damaged(amount: float, is_dot: bool) -> void:
	if GameState.player == null:
		return
	var live := get_tree().get_nodes_in_group("player_dmg_number")
	if live.size() >= PLAYER_DMG_NUMBER_CAP:
		if is_instance_valid(live[0]):
			live[0].queue_free()   # descarta el más viejo
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	dn.add_to_group("player_dmg_number")
	spawns.add_child(dn)
	dn.global_position = GameState.player.global_position + Vector2(randf_range(-10, 10), -30)
	dn.setup_player(amount, is_dot)

## Número VERDE flotante sobre el jugador por cada tick de curación (mismo tope).
func _on_player_healed(amount: float) -> void:
	if GameState.player == null:
		return
	var live := get_tree().get_nodes_in_group("player_dmg_number")
	if live.size() >= PLAYER_DMG_NUMBER_CAP:
		if is_instance_valid(live[0]):
			live[0].queue_free()
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	dn.add_to_group("player_dmg_number")
	spawns.add_child(dn)
	dn.global_position = GameState.player.global_position + Vector2(randf_range(-10, 10), -30)
	dn.setup_player_heal(amount)

func _rand_scatter() -> Vector2:
	var a := randf() * TAU
	return Vector2(cos(a), sin(a)) * randf_range(60.0, 130.0)
