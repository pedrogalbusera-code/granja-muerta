## Main: orquesta el flujo de la run. Muestra level-up (pausando), la tienda
## entre rondas y la pantalla final. La lógica de juego vive en Arena/sistemas.
extends Node

@onready var level_up_menu: CanvasLayer = $LevelUpMenu
@onready var shop: CanvasLayer = $Shop
@onready var end_screen: CanvasLayer = $EndScreen
@onready var world: SubViewportContainer = $World

var _pending_levelups: int = 0
var _menu_open: bool = false
var _after_levelups: String = ""   # "shop" | "next_wave" | "" — qué hacer al cerrar el menú

func _ready() -> void:
	# Pixelación HD-2D (Fase 9): el mundo se renderiza a resolución interna reducida.
	world.stretch_shrink = maxi(1, int(GameData.run_config.get("pixel_shrink", 2)))
	EventBus.level_up.connect(_on_level_up)
	EventBus.wave_ended.connect(_on_wave_ended)
	EventBus.run_won.connect(_on_run_won)
	EventBus.player_died.connect(_on_player_died)
	level_up_menu.upgrade_chosen.connect(_on_upgrade_chosen)
	shop.continue_pressed.connect(_on_shop_continue)
	if OS.has_environment("GM_AUTOTEST") or OS.has_environment("GM_ARCHTEST"):
		level_up_menu.auto_test = true
		shop.auto_test = true
		EventBus.wave_started.connect(func(_n, _t): GameState.add_gold(180))
		_arm_autotest_watchdog()
	if OS.has_environment("GM_SHOT"):
		call_deferred("_screenshot_run")
	if OS.has_environment("GM_CARDTEST"):
		call_deferred("_run_card_test")
	if OS.has_environment("GM_SHOPICONTEST"):
		call_deferred("_run_shop_icon_test")
	# Panel de ajuste en vivo (F1) — SOLO en dev; ausente en la build final (22.A).
	if _dev_panel_enabled():
		call_deferred("_spawn_dev_panel")

## GM_CARDTEST (Fase 20-c): renderiza TODAS las cartas (armas x6 marcos de rango,
## artefactos en su rareza, reliquias) por el camino REAL de la tienda y verifica que
## cada nombre entre en su rect. Falla -> capturas de grilla (GM_CARDSHOT) + exit≠0.
const CARDTEST_PAGE := 5
func _run_card_test() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	world.visible = false
	var jobs: Array = shop.debug_name_jobs()
	var fails: Array = []
	for job in jobs:
		var r: Dictionary = shop.debug_check_name(str(job["key"]), str(job["name"]))
		if not r["fit"]:
			job["r"] = r
			fails.append(job)
	print("CARDTEST checked=%d fails=%d" % [jobs.size(), fails.size()])
	# dedup por (name,key) y ordena por lo APRETADO que quedó (mh/rh) para el log/captura.
	var uniq := {}
	for job in jobs:
		var r: Dictionary = shop.debug_check_name(str(job["key"]), str(job["name"]))
		var sig := str(job["name"]) + "|" + str(job["key"])
		if not uniq.has(sig):
			job["r"] = r
			job["tight"] = (r["mh"] / maxf(1.0, r["rh"]))
			uniq[sig] = job
	var ranked: Array = uniq.values()
	ranked.sort_custom(func(a, b): return a["tight"] > b["tight"])
	print("--- top 15 más apretadas (mh/rh) ---")
	for j in ranked.slice(0, 15):
		var r = j["r"]
		print("  [%-10s] fit=%s size=%d rect=%dx%d meas=%dx%d tight=%.2f  \"%s\"" % [
			j["key"], str(r["fit"]), int(r["size"]), int(r["rw"]), int(r["rh"]), int(r["mw"]), int(r["mh"]), j["tight"], j["name"]])
	# Captura: las fallas si las hay, si no el PEOR CASO (nombre más largo) POR MARCO,
	# así se ve un representante de cada plantilla sobre su ribbon.
	var worst_per_key := {}
	for j in uniq.values():
		var k := str(j["key"])
		if not worst_per_key.has(k) or str(j["name"]).length() > str(worst_per_key[k]["name"]).length():
			worst_per_key[k] = j
	var cap: Array = fails if fails.size() > 0 else worst_per_key.values()
	if OS.has_environment("GM_CARDSHOT"):
		var base: String = OS.get_environment("GM_CARDSHOT")
		var page := 0
		var idx := 0
		while idx < cap.size():
			shop.debug_render_page(cap.slice(idx, mini(idx + CARDTEST_PAGE, cap.size())))
			for _f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [base, page])
			idx += CARDTEST_PAGE
			page += 1
		print("CARDTEST wrote %d pages" % page)
	print("CARDTEST %s" % ("OK" if fails.size() == 0 else "FALLO"))
	get_tree().quit(0 if fails.size() == 0 else 1)

## GM_SHOPICONTEST (Fase 21.A): abre 50 tiendas seguidas (con rerolls) y verifica que
## TODAS las cartas muestren su textura. Falla si algún arma/artefacto CON arte en disco
## aparece con el placeholder (o sin textura) — el bug intermitente de "tienda sin
## imágenes". Corre en el entorno REAL (todos los autoloads, audio, etc.) para cazar la
## intermitencia de carga/caché/timing, no en un SceneTree pelado.
const SHOPICON_OPENS := 50
func _run_shop_icon_test() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	world.visible = false
	# Jugador con algunas armas equipadas (así la tienda también ofrece combinar/vender)
	# y oro infinito para no bloquear nada. La run ya viene inicializada por _on_play.
	GameState.add_gold(9_000_000)
	var checked := 0
	var blank := 0            # icon.texture == null (jamás debería pasar)
	var placeholder_bug := 0  # placeholder PESE a existir arte real -> el bug
	var offenders := {}       # id -> veces que salió mal
	for open_i in SHOPICON_OPENS:
		shop.open()
		# Un par de rerolls por apertura para muestrear más pool por tienda.
		for _r in 3:
			shop._on_reroll()
		await get_tree().process_frame   # deja que _refresh() asiente el layout/íconos
		var audit: Array = shop.debug_icon_audit()
		for e in audit:
			checked += 1
			if not e["has_tex"]:
				blank += 1
				offenders[e["id"]] = int(offenders.get(e["id"], 0)) + 1
			elif e["art_exists"] and e["is_placeholder"]:
				placeholder_bug += 1
				offenders[e["id"]] = int(offenders.get(e["id"], 0)) + 1
		shop.close()
	print("SHOPICONTEST opens=%d cards_checked=%d blank=%d placeholder_on_real_art=%d" % [
		SHOPICON_OPENS, checked, blank, placeholder_bug])
	if not offenders.is_empty():
		print("--- ofensores (id -> veces) ---")
		var keys: Array = offenders.keys()
		keys.sort()
		for k in keys:
			print("  %s -> %d" % [k, offenders[k]])
	var fails := blank + placeholder_bug
	print("SHOPICONTEST %s" % ("OK" if fails == 0 else "FALLO"))
	get_tree().quit(0 if fails == 0 else 1)

## Watchdog del AUTOTEST (17.3): una run automática que no termina (jugador inmortal
## que nunca llega a ganar, o un cuelgue) mataba el proceso 2 horas. Tope duro: si en
## AUTOTEST_TIMEOUT_SEC no salió VICTORY/DIED, imprime FALLO con el estado y aborta.
## Ignora pausa/time_scale (la tienda y el fin de ronda pausan el árbol).
const AUTOTEST_TIMEOUT_SEC := 1200.0   # 20 min duros para una run completa headless
func _arm_autotest_watchdog() -> void:
	# 21.B: tope de tiempo de JUEGO configurable (GM_TEST_TIMEOUT). Para el ARCHTEST
	# se usa un tope corto: la corrida se auto-cierra imprimiendo la ronda alcanzada
	# (Godot bufferea stdout hasta salir, así que sin cierre limpio no habría salida).
	var limit: float = AUTOTEST_TIMEOUT_SEC
	if OS.has_environment("GM_TEST_TIMEOUT"):
		limit = maxf(10.0, float(OS.get_environment("GM_TEST_TIMEOUT")))
	var wd := get_tree().create_timer(limit, true, false, true)
	wd.timeout.connect(func() -> void:
		push_error("%s TIMEOUT tras %ds — la run no terminó" % [_autotest_tag(), int(limit)])
		print("%s TIMEOUT wave=%d kills=%d gold=%d level=%d" % [
			_autotest_tag(), GameState.current_wave, GameState.kills, GameState.total_gold_earned, GameState.level])
		get_tree().quit(0 if OS.has_environment("GM_ARCHTEST") else 1))

## Captura de arena para las fotos de fase (dif por GM_DIFF, salida por GM_SHOT).
## Deja spawnear la horda, tira unos drops para el "resplandor" y guarda un PNG.
func _screenshot_run() -> void:
	await get_tree().create_timer(2.0).timeout
	# GM_CHARSHOT (Fase 25): captura al personaje jugado en 3 poses (quieto/caminando/
	# recibiendo daño). GM_SHOT es el prefijo -> <base>_idle/_walk/_hurt.png.
	if OS.has_environment("GM_CHARSHOT") and GameState.player != null:
		var base: String = OS.get_environment("GM_SHOT").trim_suffix(".png")
		for e in EnemyPool.active_enemies().duplicate():   # arena limpia: solo el personaje
			EnemyPool.despawn(e)
		for kind in ["idle", "walk", "hurt"]:
			GameState.player.debug_show_pose(kind)
			for _f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [base, kind])
			print("SHOT char %s saved" % kind)
		# Escala vs un caminante común (que no se vea ni gigante ni enano). HP alto
		# para que el arma inicial no lo mate antes de la foto.
		GameState.player.debug_show_pose("idle")
		EnemyPool.spawn(GameData.enemy_def("caminante"),
			GameState.player.global_position + Vector2(86, 0), {"hp": 500.0})
		await get_tree().create_timer(0.6).timeout          # deja que el zombie termine de emerger
		for _f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_scale.png" % base)
		print("SHOT char scale saved")
		get_tree().quit()
		return
	# GM_ENDSHOT (mini-fase tipografía): captura la pantalla de fin con la display nueva.
	# GM_ENDSHOT=dead -> derrota (MORISTE); cualquier otro valor -> VICTORIA.
	if OS.has_environment("GM_ENDSHOT"):
		GameState.current_wave = GameState.total_waves
		GameState.kills = 8500
		GameState.total_gold_earned = 10200
		GameState.level = 17
		end_screen.show_summary(OS.get_environment("GM_ENDSHOT") != "dead")
		await get_tree().create_timer(0.4).timeout
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT endscreen saved")
		get_tree().quit()
		return
	# GM_BOSSSHOT (Fase 20-d): spawnea un jefe cerca del jugador y captura el sprite.
	# GM_BOSSSHOT = id del jefe (chancho por defecto).
	if OS.has_environment("GM_BOSSSHOT") and GameState.player != null and GameState.world != null:
		var bid := OS.get_environment("GM_BOSSSHOT")
		if bid == "1" or bid == "":
			bid = "chancho"
		var bdef: Dictionary = {}
		for wv in GameData.bosses:
			if wv == "_comment":
				continue
			for d in GameData.bosses[wv]:
				if str(d.get("id", "")) == bid:
					bdef = d
		if not bdef.is_empty():
			var boss := preload("res://scenes/actors/Boss.tscn").instantiate()
			GameState.world.add_child(boss)
			# En pantalla (arriba, fuera del alcance del arma melee inicial para que no
			# parpadee en BLANCO por el auto-ataque). Al lado, un caminante COMÚN como
			# referencia de escala: el jefe tiene que verse como una mole a su lado.
			boss.global_position = GameState.player.global_position + Vector2(0, -185)
			boss.setup(bdef, 1.0, [])
			EnemyPool.spawn(GameData.enemy_def("caminante"),
				GameState.player.global_position + Vector2(165, -150), {})
			await get_tree().create_timer(0.6).timeout
			# GM_BOSSTELE: congela un aviso de ataque para verificar que se lee sobre el arte.
			if OS.has_environment("GM_BOSSTELE"):
				boss.debug_freeze_telegraph(OS.get_environment("GM_BOSSTELE"))
				await get_tree().process_frame
		for _i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT boss saved")
		get_tree().quit()
		return
	# GM_BUILD (Fase 11): abre el panel Tab con un build cargado para capturar
	# las miniaturas de armas/artefactos/vestimenta.
	if OS.has_environment("GM_BUILD") and GameState.player != null:
		for wid in ["m4a1", "guadana", "molotov", "espada_laser"]:
			GameState.player.add_weapon(wid, 3)
		for aid in ["mate", "trebol", "yunque", "drone_apoyo", "gato_negro"]:
			var adef := GameData.artifact_def(aid)
			if not adef.is_empty():
				Artifacts.add(adef)
		GameState.player.refresh_synergies()
		$BuildPanel._open()
		await get_tree().create_timer(0.4).timeout
		# GM_BUILD_SCROLL: fracción 0..1 del scroll (para ver CATEGORÍAS, F16-5).
		if OS.has_environment("GM_BUILD_SCROLL"):
			var rt: RichTextLabel = $BuildPanel.text
			var sb := rt.get_v_scroll_bar()
			sb.value = (sb.max_value - sb.page) * clampf(float(OS.get_environment("GM_BUILD_SCROLL")), 0.0, 1.0)
			await get_tree().process_frame
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT build saved")
		get_tree().quit()
		return
	# GM_PICKUP (Fase 12/19): dispara la tarjeta de pickup para capturarla.
	# GM_PICKUP=relic -> reliquia de jefe; cualquier otro valor -> vestimenta de élite.
	if OS.has_environment("GM_PICKUP") and GameState.player != null:
		if OS.get_environment("GM_PICKUP") == "relic":
			var r := GameData.boss_relics.get("capataz", {}) as Dictionary
			var rid := str(r.get("id", ""))
			var rl := GameData.pickup_lines(r)
			EventBus.pickup_notice.emit({
				"title": "★ " + str(r.get("name", "Reliquia")),
				"icon": GameData.artifact_icon(rid),
				"effect": rl["effect"], "cost": rl["cost"],
				"flavor": GameData.item_desc("artifacts", rid),
				"accent": Color(1.0, 0.82, 0.3),
			})
		else:
			var d := GameData.clothing_def("granjero_overol")
			var lines := GameData.pickup_lines(d)
			EventBus.pickup_notice.emit({
				"title": "%s (%s)" % [d.get("name", "?"), GameData.rank_name(3)],
				"icon": GameData.item_icon("granjero_overol", "clothing"),
				"effect": lines["effect"], "cost": lines["cost"],
				"flavor": GameData.item_desc("clothing", "granjero_overol"),
				"accent": GameData.rank_color(3),
			})
		await get_tree().create_timer(0.5).timeout
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT pickup saved")
		get_tree().quit()
		return
	# GM_SHOPMIX (Fase 12): tienda forzada con rangos y rarezas variados para
	# verificar que las cartas SÍ cambian de color (no todo azul).
	if OS.has_environment("GM_SHOPMIX") and GameState.player != null:
		GameState.add_gold(9999)
		# PAUSA antes de forzar los slots: si el juego sigue corriendo, cualquier
		# cambio de oro/daño dispara _refresh() y ese reclampa a _slot_count() (4),
		# escondiendo el 5º slot -> la captura salía con una carta de menos.
		get_tree().paused = true
		var w := func(id, rank): return { "type": "weapon", "id": id, "rank": rank, "def": GameData.weapon_def(id) }
		var a := func(id): return { "type": "artifact", "def": GameData.artifact_def(id) }
		# F18: mezcla de marcos de arte -> arma Cobre(2) + arma Rubí(6) + artefacto
		# común + raro + legendario. Cubre el mínimo pedido (común/raro/Cobre/Rubí).
		var mix := [
			w.call("m4a1", 2), w.call("mg42", 6),
			a.call("gallina_ponedora"), a.call("perro_ovejero"), a.call("cerebro_frasco"),
		]
		# GM_SHOPLONG (F18-b): caso PEOR -> los 5 nombres más largos del juego sobre
		# los marcos ORNADOS (legendario/épico/rubí/esmeralda/oro), para verificar
		# que el nombre auto-reduce y que stats/precio no se cortan a la derecha.
		if OS.has_environment("GM_SHOPLONG"):
			mix = [
				a.call("amuleto_gauchito"),       # legendario · "Amuleto del Gauchito Gil"
				a.call("licor_casero"),           # épico      · "Licor casero del granjero"
				w.call("cuchillo_turro", 6),      # rubí       · "Cuchillo afilado en la vereda"
				w.call("pistola_laser", 5),       # esmeralda  · "Pistola de laboratorio láser"
				w.call("escopeta_abuelo", 4),     # oro        · "Escopeta recortada del 45"
			]
		shop.force_open(mix)
		await get_tree().create_timer(0.4).timeout
		shop._on_slot_hover(0)                   # muestra el tooltip simplificado (arma m4a1)
		# GM_SHOPBUY: compra un artefacto y captura durante el parpadeo verde +1.
		if OS.has_environment("GM_SHOPBUY"):
			shop._on_buy(2)                      # gallina_ponedora (GRANJA) -> flashea GRANJA
			await get_tree().create_timer(0.10).timeout
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT shopmix saved")
		get_tree().quit()
		return
	# GM_SHOP: abre la tienda con armas y oro para capturar los tooltips/cartas.
	if OS.has_environment("GM_SHOP") and GameState.player != null:
		GameState.add_gold(400)
		for wid in ["m4a1", "escopeta_abuelo", "hacha_vikinga"]:
			GameState.player.add_weapon(wid, 2)
		get_tree().paused = true
		shop.open()
		# Simula el hover sobre la primera carta para mostrar el panel de detalle.
		await get_tree().create_timer(0.4).timeout
		shop._on_slot_hover(0)
		for _i in 3:
			await RenderingServer.frame_post_draw
		var img2 := get_viewport().get_texture().get_image()
		img2.save_png(OS.get_environment("GM_SHOT"))
		print("SHOT shop saved")
		get_tree().quit()
		return
	# GM_WAVECAP=N (Fase 17): salta a la ronda N y deja construir la horda para
	# capturar la densidad "rodeado" de una ronda media. Jugador quieto e inmortal.
	if OS.has_environment("GM_WAVECAP") and GameState.player != null:
		var wmw := get_node_or_null("World/SubViewport/Arena/WaveManager")
		if wmw != null:
			wmw._start_wave(int(OS.get_environment("GM_WAVECAP")))
		GameState.player.current_hp = 999999.0
		GameState.player.max_hp = 999999.0
		# GM_DMGSHOT: equipa un arma de tiro rápido para que la captura garantice números
		# de daño flotantes (Cabin Bold + contorno). El arma inicial melee casi no dispara.
		if OS.has_environment("GM_DMGSHOT"):
			GameState.player.add_weapon("m4a1", 5)
			GameState.player.add_weapon("mg42", 5)
		await get_tree().create_timer(float(OS.get_environment("GM_WAIT")) if OS.has_environment("GM_WAIT") else 14.0).timeout
		# Muestreo de FPS con la horda ya armada (verificación de perf).
		var fmin := 9999.0
		var fsum := 0.0
		var samples := 90
		for _s in samples:
			await get_tree().process_frame
			var f := Engine.get_frames_per_second()
			fmin = minf(fmin, f)
			fsum += f
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT wavecap saved (wave=%s activos=%d FPS min=%.0f avg=%.0f)" % [
			OS.get_environment("GM_WAVECAP"), EnemyPool.active_count(), fmin, fsum / samples])
		get_tree().quit()
		return
	# GM_BOSSCAP (Fase 16-4): salta a una ronda de JEFE y deja construir la horda de
	# fondo para capturar que el mapa NO queda vacío durante el jefe.
	if OS.has_environment("GM_BOSSCAP") and GameState.player != null:
		var wm := get_node_or_null("World/SubViewport/Arena/WaveManager")
		if wm != null:
			# GM_BOSSCAP = ronda de jefe (8/14/20). Cualquier valor no-numérico -> 8.
			var bwave := int(OS.get_environment("GM_BOSSCAP"))
			if bwave != 8 and bwave != 14 and bwave != 20:
				bwave = 8
			wm._start_wave(bwave)                    # ronda de jefe del slot pedido
		GameState.player.current_hp = 99999.0       # que no muera mientras se llena
		GameState.player.max_hp = 99999.0
		await get_tree().create_timer(float(OS.get_environment("GM_WAIT")) if OS.has_environment("GM_WAIT") else 13.0).timeout
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT bosscap saved (activos=%d)" % EnemyPool.active_count())
		get_tree().quit()
		return
	# GM_SHOP6 (Fase 16-0/2/3): tienda con las 6 armas equipadas (máximo) + slots de
	# calidades/tipos mezclados. Verifica: barra Reroll/Siguiente SIEMPRE visible con
	# la lista llena (P0), cartas rediseñadas por calidad (P2) y arma-vs-item (P3).
	if OS.has_environment("GM_SHOP6") and GameState.player != null:
		GameState.add_gold(9999)
		var wpool: Array = GameData.weapons.filter(func(w): return not bool(w.get("character_weapon", false)))
		var rk := [1, 2, 3, 4, 5, 6]
		for j in range(mini(6, wpool.size())):
			GameState.player.add_weapon(str(wpool[j]["id"]), rk[j])
		GameState.player.refresh_synergies()
		var mkw := func(id, rank): return {"type": "weapon", "id": id, "rank": rank, "def": GameData.weapon_def(id)}
		var pick_art := func(rar):
			var s: Array = GameData.artifacts.filter(func(a): return a.get("rarity", "common") == rar and not Artifacts.owns(a["id"]))
			return {"type": "artifact", "def": s[0]} if not s.is_empty() else null
		var specs: Array = []
		# arma rango Tierra(1) + arma rango Rubí(6): rango por color/marco
		specs.append(mkw.call(str(wpool[0]["id"]), 1))
		specs.append(mkw.call(str(wpool[min(1, wpool.size() - 1)]["id"]), 6))
		# un item (stats) común + un artefacto épico + uno legendario: rarezas + tipo
		if not GameData.shop_items.is_empty():
			specs.append({"type": "item", "item": (GameData.shop_items[0] as Dictionary).duplicate(true)})
		for rar in ["epic", "legendary", "rare"]:
			var art = pick_art.call(rar)
			if art != null and specs.size() < 5:
				specs.append(art)
		get_tree().paused = true
		shop.force_open(specs)
		shop._refresh_weapons_panel()
		await get_tree().create_timer(0.4).timeout
		for _i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT shop6 saved (armas=%d slots=%d)" % [GameState.player.weapons.size(), specs.size()])
		get_tree().quit()
		return
	# GM_ORBIT (Fase 15-A2 punto 3): el jugador orbita PEGADO a la cerca este y se
	# guarda una secuencia de frames -> GIF. Prueba: la cerca SIEMPRE nítida al mover
	# la cámara (snap a texel). GM_SHOT es el prefijo; se guardan GM_SHOT_00..N.png.
	if OS.has_environment("GM_ORBIT") and GameState.player != null:
		var base: String = OS.get_environment("GM_SHOT")
		var center := Vector2(-120.0, -450.0)  # junto a la cerca norte (y=-570), bien encuadrada
		var radius := 70.0
		# 1) Llevar al jugador al punto y ESPERAR que la cámara suave se asiente ahí
		#    (arranca en el spawn 0,0; si no esperamos, la cerca queda fuera de cuadro).
		GameState.player.global_position = center
		await get_tree().create_timer(2.0).timeout
		# 2) Orbitar PEGADO a la cerca con la cámara en movimiento y capturar cada frame.
		#    El snap a texel (player.gd _process) mantiene la cerca nítida en cada frame;
		#    stitcheados en GIF, la cerca no vibra ni se borronea al moverse la cámara.
		var frames := 32
		for i in frames:
			var ang := TAU * float(i) / float(frames)
			GameState.player.global_position = center + Vector2(cos(ang), sin(ang)) * radius
			for _f in 2:      # solo 2 frames: la cámara sigue en movimiento al capturar
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [base, i])
		print("SHOT orbit saved (%d frames)" % frames)
		get_tree().quit()
		return
	await get_tree().create_timer(3.5).timeout
	# GM_NORTH: caminar al norte para ver la casa lejana y el trigo.
	if OS.has_environment("GM_NORTH") and GameState.player != null:
		GameState.player.global_position = Vector2(-120, -760)
		await get_tree().create_timer(1.2).timeout
	# GM_PX/GM_PY: reposiciona al jugador para encuadrar el borde/decoración (Fase 15).
	if OS.has_environment("GM_PX") and GameState.player != null:
		GameState.player.global_position = Vector2(
			float(OS.get_environment("GM_PX")), float(OS.get_environment("GM_PY")))
		await get_tree().create_timer(1.0).timeout
	var arena := get_node_or_null("World/SubViewport/Arena")
	if arena != null and GameState.player != null:
		var pos: Vector2 = GameState.player.global_position
		for i in 8:
			var a := TAU * i / 8.0
			var p = arena.PICKUP_SCENE.instantiate()
			arena.get_node("Spawns").add_child(p)
			p.global_position = pos + Vector2(cos(a), sin(a)) * randf_range(60, 150)
			p.setup(i % 2, 3, Vector2.ZERO)
	await get_tree().create_timer(0.8).timeout
	for _i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("GM_SHOT"))
	print("SHOT saved diff=%d" % GameState.difficulty)
	get_tree().quit()

# ---------- Level-up ----------

func _on_level_up(_lvl: int) -> void:
	# Los arneses de test y el modo captura no deben pausar por level-up.
	if OS.has_environment("GM_ENEMYTEST") or OS.has_environment("GM_BOSSTEST") or OS.has_environment("GM_WEAPONTEST") or OS.has_environment("GM_DMGTEST") or OS.has_environment("GM_FPSTEST") or OS.has_environment("GM_SHOT"):
		return
	_pending_levelups += 1
	if shop.visible:
		return   # durante la tienda los level-ups se encolan y se muestran al continuar
	if not _menu_open:
		_menu_open = true
		get_tree().paused = true
		level_up_menu.open()

func _on_upgrade_chosen(values: Dictionary) -> void:
	GameState.player.grant_stats(values)
	_pending_levelups -= 1
	if _pending_levelups > 0:
		level_up_menu.open()   # siguiente nivel pendiente
		return
	_menu_open = false
	level_up_menu.close()
	var action := _after_levelups
	_after_levelups = ""
	match action:
		"shop":
			shop.open()                       # sigue pausado
		"next_wave":
			get_tree().paused = false
			EventBus.request_next_wave.emit()
		_:
			get_tree().paused = false

# ---------- Tienda ----------

const ROUND_COMPLETE_SECS := 2.0

func _on_wave_ended(wave: int) -> void:
	if wave >= GameState.total_waves:
		return   # la victoria la maneja run_won
	if _menu_open:
		_after_levelups = "shop"   # esperar a que terminen los level-ups (del vacuum)
		return
	if _headless_flow():
		get_tree().paused = true   # tests/capturas: sin respiro, tienda ya (no romper timings)
		shop.open()
		return
	_begin_intermission()

## Respiro de fin de ronda: 2s con el cartel "RONDA COMPLETADA" + logro sutil ANTES de
## la tienda. Se mantiene el arbol SIN pausar para que el HUD anime el cartel y suene el
## logro. Si un level-up (del vacuum de XP) interrumpe, la tienda igual abre al cerrarlo
## (via _after_levelups) y el timer no la abre dos veces (guarda _menu_open/shop.visible).
func _begin_intermission() -> void:
	_after_levelups = "shop"
	await get_tree().create_timer(ROUND_COMPLETE_SECS).timeout
	if GameState.run_over or _menu_open or shop.visible:
		return
	_after_levelups = ""
	get_tree().paused = true
	shop.open()

func _headless_flow() -> bool:
	for e in ["GM_AUTOTEST", "GM_ARCHTEST", "GM_SHOT", "GM_FPSTEST", "GM_ENEMYTEST", "GM_BOSSTEST", "GM_WEAPONTEST", "GM_DMGTEST", "GM_CARDTEST", "GM_SHOPICONTEST"]:
		if OS.has_environment(e):
			return true
	return false

func _on_shop_continue() -> void:
	shop.close()
	if _pending_levelups > 0:
		_menu_open = true
		_after_levelups = "next_wave"
		level_up_menu.open()       # sigue pausado
	else:
		get_tree().paused = false
		EventBus.request_next_wave.emit()

# ---------- Fin de run ----------

func _on_run_won() -> void:
	if OS.has_environment("GM_AUTOTEST") or OS.has_environment("GM_ARCHTEST"):
		print("%s VICTORY wave=%d kills=%d gold=%d level=%d" % [_autotest_tag(), GameState.current_wave, GameState.kills, GameState.total_gold_earned, GameState.level])
		_autotest_quit()
		return
	end_screen.show_summary(true)

func _on_player_died() -> void:
	if OS.has_environment("GM_AUTOTEST") or OS.has_environment("GM_ARCHTEST"):
		print("%s DIED wave=%d kills=%d gold=%d level=%d" % [_autotest_tag(), GameState.current_wave, GameState.kills, GameState.total_gold_earned, GameState.level])
		_autotest_quit()
		return
	end_screen.show_summary(false)

## Etiqueta del print de fin: ARCHTEST:<arma> para el test de arquetipos, si no AUTOTEST.
func _autotest_tag() -> String:
	if OS.has_environment("GM_ARCHTEST"):
		return "ARCHTEST[%s]" % OS.get_environment("GM_ARCHTEST")
	return "AUTOTEST"

# ---------- Panel de ajuste en vivo (Fase 22.A) ----------
# El panel deja a Pedro calibrar el balance JUGANDO (F1). NO existe en la build final:
# solo se instancia en build de dev (OS.is_debug_build) o con GM_DEVPANEL. La build de
# release (export template no-debug) devuelve is_debug_build()=false -> sin panel.
const DEV_PANEL_SCRIPT := preload("res://scripts/ui/debug_panel.gd")

func _dev_panel_enabled() -> bool:
	return OS.is_debug_build() or OS.has_environment("GM_DEVPANEL")

func _spawn_dev_panel() -> void:
	if not _dev_panel_enabled() or has_node("DebugPanel"):
		return
	var panel := DEV_PANEL_SCRIPT.new()
	panel.name = "DebugPanel"
	panel.main = self
	add_child(panel)

func get_wave_manager() -> Node:
	return get_node_or_null("World/SubViewport/Arena/WaveManager")

## Atajo del panel: saltar a la ronda n. Cierra menús/tienda, reanuda y arranca la ronda.
func debug_jump_to_wave(n: int) -> void:
	var wm := get_wave_manager()
	if wm == null:
		return
	_menu_open = false
	_pending_levelups = 0
	_after_levelups = ""
	if shop.visible:
		shop.close()
	level_up_menu.close()
	get_tree().paused = false
	wm.debug_jump_to_wave(n)

## Atajo del panel: forzar un jefe AHORA (cierra menús y reanuda para poder pelearlo).
func debug_force_boss() -> void:
	var wm := get_wave_manager()
	if wm == null:
		return
	if shop.visible:
		shop.close()
	level_up_menu.close()
	_menu_open = false
	get_tree().paused = false
	wm.debug_spawn_boss()

## 17.3: el AUTOTEST ahora se cierra solo al terminar la run (antes el EndScreen
## quedaba pausado para siempre y el proceso colgaba hasta que lo mataran a mano).
func _autotest_quit() -> void:
	await get_tree().process_frame
	get_tree().quit(0)
