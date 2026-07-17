## SaveManager: guardado local versionado. Persiste recursos, sectores, personajes
## y artefactos desbloqueados, progreso de desafíos, dificultades y colección.
extends Node

const SAVE_PATH := "user://granjamuerta_save.json"
const SAVE_VERSION := 1

var data: Dictionary = {}
var save_path := SAVE_PATH   # override por GM_SAVE_PATH (tests)

func _ready() -> void:
	if OS.has_environment("GM_SAVE_PATH"):
		save_path = OS.get_environment("GM_SAVE_PATH")
	load_game()
	if OS.has_environment("GM_DEVUNLOCK"):
		_dev_unlock()
	if OS.has_environment("GM_SAVETEST"):
		call_deferred("_run_save_test")

## Guarda al cerrar la ventana: los recursos/desbloqueos en memoria no se pierden
## si el jugador cierra el juego a mitad de sesión.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not OS.has_environment("GM_SAVETEST"):
		save_game()

## Flag de dev (GM_DEVUNLOCK=1): desbloquea todo para pruebas. No se guarda solo.
func _dev_unlock() -> void:
	for c in GameData.characters:
		if c["id"] not in data["unlocked_characters"]:
			data["unlocked_characters"].append(c["id"])
		data["difficulties"][c["id"]] = 6
	for s in GameData.sectors:
		build_sector(s["id"])
	data["resources"] = { "materiales": 999, "semillas": 999, "reliquias": 99 }

func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"resources": { "materiales": 0, "semillas": 0, "reliquias": 0 },
		"sectors": {},                                   # id -> {built:bool, levels:{upg:lvl}}
		"unlocked_characters": ["granjero"],
		"unlocked_artifacts": [],
		"challenges": {},                                # counter_id -> int
		"difficulties": { "granjero": 1 },               # char -> máx dificultad desbloqueada
		"collection": { "weapons": [], "artifacts": [], "clothing": [], "enemies": [] },
		"selected_character": "granjero",
		"selected_difficulty": 1,
		"stats": { "runs": 0, "wins": 0, "deaths": 0 },
	}

func load_game() -> void:
	# Robustez (Fase 10): si el archivo principal está corrupto/vacío (p.ej. una
	# escritura interrumpida), se recupera del backup .bak antes de resetear.
	var d = _read_valid(save_path)
	if d == null:
		d = _read_valid(save_path + ".bak")
		if d != null:
			push_warning("SaveManager: save principal inválido, recuperado del backup .bak")
	if d == null:
		data = default_data()
		return
	data = _migrate(d)

## Lee un save y devuelve el Dictionary si es válido y no vacío; si no, null.
func _read_valid(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY or (parsed as Dictionary).is_empty():
		return null
	return parsed

## Asegura que existan todas las claves (y sube de versión sin romper saves viejos).
func _migrate(d: Dictionary) -> Dictionary:
	var base := default_data()
	for k in base:
		if not d.has(k):
			d[k] = base[k]
	# Aquí irían migraciones específicas por versión en el futuro.
	d["version"] = SAVE_VERSION
	return d

## Guardado ATÓMICO con backup (Fase 10): escribe a .tmp, verifica que sea JSON
## válido, respalda el save actual a .bak y recién ahí renombra .tmp → principal.
## Si algo se interrumpe, siempre queda o el principal viejo o el .bak intactos.
func save_game() -> void:
	var text := JSON.stringify(data, "\t")
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: no se pudo abrir " + tmp)
		return
	f.store_string(text)
	f.close()
	# Verifica el .tmp antes de tocar el save real.
	if _read_valid(tmp) == null:
		push_error("SaveManager: el .tmp quedó inválido, no se pisa el save")
		return
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		push_error("SaveManager: no se pudo abrir el directorio del save")
		return
	var name := save_path.get_file()
	# Respaldá el save actual (si existe y es válido) antes de reemplazarlo.
	if FileAccess.file_exists(save_path):
		if dir.file_exists(name + ".bak"):
			dir.remove(name + ".bak")
		dir.rename(name, name + ".bak")
	dir.rename(name + ".tmp", name)

# ---------- Helpers ----------

func resources() -> Dictionary:
	return data["resources"]

func add_resource(kind: String, amount: int) -> void:
	data["resources"][kind] = int(data["resources"].get(kind, 0)) + amount

func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if int(data["resources"].get(k, 0)) < int(cost[k]):
			return false
	return true

func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for k in cost:
		data["resources"][k] = int(data["resources"][k]) - int(cost[k])
	return true

func is_character_unlocked(id: String) -> bool:
	return id in data["unlocked_characters"]

func unlock_character(id: String) -> bool:
	if id in data["unlocked_characters"]:
		return false
	data["unlocked_characters"].append(id)
	if not data["difficulties"].has(id):
		data["difficulties"][id] = 1
	save_game()
	return true

## Registra el primer contacto con un arma/artefacto/vestimenta/enemigo.
func discover(category: String, id: String) -> void:
	if id == "":
		return
	var col: Dictionary = data["collection"]
	if not col.has(category):
		col[category] = []
	if id not in col[category]:
		col[category].append(id)

func is_discovered(category: String, id: String) -> bool:
	return id in data["collection"].get(category, [])

func challenge(id: String) -> int:
	return int(data["challenges"].get(id, 0))

func add_challenge(id: String, amount: int = 1) -> void:
	data["challenges"][id] = challenge(id) + amount

func set_challenge(id: String, value: int) -> void:
	data["challenges"][id] = value

func sector(id: String) -> Dictionary:
	return data["sectors"].get(id, { "built": false, "levels": {} })

func is_sector_built(id: String) -> bool:
	return bool(sector(id).get("built", false))

func sector_level(id: String, upg: String) -> int:
	return int(sector(id).get("levels", {}).get(upg, 0))

func build_sector(id: String) -> void:
	if not data["sectors"].has(id):
		data["sectors"][id] = { "built": true, "levels": {} }
	else:
		data["sectors"][id]["built"] = true

func set_sector_level(id: String, upg: String, lvl: int) -> void:
	if not data["sectors"].has(id):
		data["sectors"][id] = { "built": true, "levels": {} }
	data["sectors"][id]["levels"][upg] = lvl

## Bonus meta especial (start_gold / clothing_drop / epic_prob) sumado de sectores.
func meta_bonus(key: String) -> float:
	var total := 0.0
	for sdef in GameData.sectors:
		if not is_sector_built(sdef["id"]):
			continue
		for upg in sdef.get("upgrades", []):
			if str(upg.get("target", "")) == "meta" and str(upg.get("meta_key", "")) == key:
				total += float(upg["per"]) * sector_level(sdef["id"], upg["id"])
	return total

## Respec: resetea las mejoras de un sector y devuelve el 80% de lo gastado.
func respec_sector(id: String) -> void:
	var sdef := GameData.sector_def(id)
	var refund: Dictionary = {}
	for upg in sdef.get("upgrades", []):
		var lvl := sector_level(id, upg["id"])
		for l in lvl:
			var cost := GameData.upgrade_cost(upg, l)
			for k in cost:
				refund[k] = int(refund.get(k, 0)) + int(cost[k])
	if data["sectors"].has(id):
		data["sectors"][id]["levels"] = {}
	for k in refund:
		add_resource(k, int(refund[k] * 0.8))
	save_game()

# ---------- Arné de persistencia (GM_SAVETEST) ----------

## Verifica: guardar → reabrir → todo intacto, y recuperación desde .bak si el
## save principal se corrompe. Usa un archivo temporal: NO toca el save real.
func _run_save_test() -> void:
	var real_path := save_path
	save_path = "user://__savetest.json"
	_savetest_cleanup()
	var ok := true

	# 1) Persistencia básica: modificar, guardar, "reabrir" (load) y verificar.
	data = default_data()
	unlock_character("policia")          # guarda solo
	build_sector("cocina")
	set_sector_level("cocina", "olla", 2)
	add_resource("materiales", 123)
	save_game()
	discover("weapons", "escoba")
	save_game()
	data = {}                            # simula cerrar el juego
	load_game()                          # simula reabrir
	var persist := is_character_unlocked("policia") and is_sector_built("cocina") \
		and sector_level("cocina", "olla") == 2 and int(resources().get("materiales", 0)) >= 123 \
		and is_discovered("weapons", "escoba")
	print("SAVETEST persistencia %s" % ("OK" if persist else "FALLO"))
	ok = ok and persist

	# 2) Recuperación de corrupción: con un .bak bueno, corromper el principal.
	add_resource("materiales", 1)
	save_game()                          # ahora existe .bak (el save previo bueno)
	var cf := FileAccess.open(save_path, FileAccess.WRITE)
	cf.store_string("{ esto no es json valido")
	cf.close()
	data = {}
	load_game()                          # debe recuperar del .bak
	var recover := is_character_unlocked("policia") and int(resources().get("materiales", 0)) >= 123
	print("SAVETEST recuperacion-corrupcion %s" % ("OK" if recover else "FALLO"))
	ok = ok and recover

	_savetest_cleanup()
	save_path = real_path
	print("SAVETEST %s" % ("OK" if ok else "FALLO"))
	get_tree().quit()

func _savetest_cleanup() -> void:
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return
	var base := save_path.get_file()
	for suffix in ["", ".bak", ".tmp"]:
		if dir.file_exists(base + suffix):
			dir.remove(base + suffix)

func max_difficulty(char_id: String) -> int:
	return int(data["difficulties"].get(char_id, 1))

func unlock_difficulty(char_id: String, diff: int) -> void:
	var cur := max_difficulty(char_id)
	if diff > cur:
		data["difficulties"][char_id] = mini(diff, 6)
