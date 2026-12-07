class_name SimEntity
extends RefCounted
## Common state of anything on the battlefield that belongs to an army and can
## be damaged: units and buildings.

var id: int
var army: int
var type: String
var def: Dictionary
var pos: Vector2              ## centre, in tiles
var hp: float
var max_hp: float
var alive := true
var armour: String
var vision: float
## Weapon slots: {"id", "def", "cd", "tgt", "scan"}
var weapons: Array = []
var target_id := -1           ## primary target (ordered or chosen)
var last_hit_time := -100.0
var last_attacker := -1
var last_fire_time := -100.0


func is_building() -> bool:
	return false


func is_air() -> bool:
	return false


func hp_frac() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0


func setup_weapons(ids: Array) -> void:
	weapons.clear()
	for wid in ids:
		weapons.append({"id": wid, "def": Defs.WEAPONS[wid], "cd": 0.0, "tgt": -1, "scan": 0.0})


func has_weapons() -> bool:
	return not weapons.is_empty()


## Longest range among weapons (base values).
func max_range() -> float:
	var r := 0.0
	for w in weapons:
		r = maxf(r, w.def.range)
	return r


## Target flags this entity can attack (Defs.TG_*).
func target_flags() -> int:
	var f := 0
	for w in weapons:
		f |= int(w.def.targets)
	return f
