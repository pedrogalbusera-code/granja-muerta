## EventBus: señales globales para desacoplar gameplay <-> UI <-> sistemas.
extends Node

signal enemy_died(position: Vector2, xp_value: int, gold_value: int)
signal elite_died(position: Vector2, by_crit: bool)
signal damage_dealt(position: Vector2, amount: float, is_crit: bool)

signal player_health_changed(current: float, max_hp: float)
signal player_died
signal gold_changed(amount: int)
signal xp_changed(current: int, needed: int, level: int)
signal level_up(new_level: int)

signal boss_spawned(name: String, max_hp: float)
signal boss_health_changed(current: float, max_hp: float)
signal boss_died
signal boss_relic_collected(name: String)   # el jugador recogió la Reliquia de un jefe

signal wave_started(wave_index: int, total: int)
signal wave_ended(wave_index: int)
signal request_next_wave        # la tienda pide arrancar la próxima ronda
signal run_won

signal synergies_changed(active: Array)   # categorías activas cambiaron (para HUD de tienda)
signal tier_activated(text: String)       # 1ra vez que se activa un escalón de categoría en la run (popup didáctico)

signal event_started(name: String)
signal event_ended

signal run_started
signal player_hit(amount: float)          # el jugador recibió daño (no bloqueado) — resetea rachas
signal player_damaged(amount: float, is_dot: bool)   # daño recibido para número flotante rojo (incluye Enfermedad/veneno)
signal player_healed(amount: float)                  # curación recibida para número flotante verde (regen/robo/comidas)
signal pickup_notice(name: String, icon: Texture2D, detail: String)  # qué agarraste (drop de élite/jefe): nombre, foto y qué suma
signal artifacts_changed
signal clothing_changed
