## StatBlock: plantilla de stats BASE de un personaje (editable como .tres).
## Se convierte a diccionario y alimenta el sistema Stats en runtime.
## Nota: move_speed / pickup_range / attack_range son % sobre una base constante.
class_name StatBlock
extends Resource

# --- Ofensivas ---
@export var damage_percent: float = 0.0     # % daño global
@export var melee_damage: float = 0.0       # daño plano melee
@export var ranged_damage: float = 0.0      # daño plano a distancia
@export var elemental_damage: float = 0.0   # daño plano especial (láser/explosivo/fuego)
@export var crit_chance: float = 5.0        # % crítico
@export var crit_damage: float = 50.0       # % extra en crítico (50 = x1.5)
@export var attack_speed: float = 0.0       # % vel. de ataque
@export var attack_range: float = 0.0       # % rango extra
@export var knockback: float = 0.0          # % empuje extra

# --- Defensivas ---
@export var max_hp: float = 100.0
@export var health_regen: float = 0.5       # HP por segundo
@export var life_steal: float = 0.0         # % prob. de +1 HP al golpear
@export var armor: float = 0.0              # puntos (rendimiento decreciente)
@export var dodge: float = 0.0              # % esquiva (rendimiento decreciente, tope 60)
@export var move_speed: float = 0.0         # % sobre velocidad base

# --- Economía / utilidad ---
@export var luck: float = 0.0               # % suerte (drops, rarezas de tienda)
@export var harvest: float = 2.0            # oro pasivo por ronda
@export var xp_bonus: float = 0.0           # % XP extra
@export var pickup_range: float = 0.0       # % rango del imán
@export var shop_discount: float = 0.0      # % descuento de tienda

# --- Especiales ---
@export var illness: float = 0.0            # drena 1 HP/s por punto (Vagabundo lo invierte)

func to_dict() -> Dictionary:
	return {
		"damage_percent": damage_percent, "melee_damage": melee_damage,
		"ranged_damage": ranged_damage, "elemental_damage": elemental_damage,
		"crit_chance": crit_chance, "crit_damage": crit_damage,
		"attack_speed": attack_speed, "attack_range": attack_range, "knockback": knockback,
		"max_hp": max_hp, "health_regen": health_regen, "life_steal": life_steal,
		"armor": armor, "dodge": dodge, "move_speed": move_speed,
		"luck": luck, "harvest": harvest, "xp_bonus": xp_bonus,
		"pickup_range": pickup_range, "shop_discount": shop_discount,
		"illness": illness,
	}
