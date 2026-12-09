class_name SimBuilding
extends SimEntity
## A structure: industry, power, defences, walls, pylons. Staffed by personnel
## (crew: one experience value per person, in seconds of operation).

var tile: Vector2i            ## top-left tile
var size: Vector2i
var built := false
var progress := 0.0           ## construction 0..1
var queue: Array = []         ## production queue (unit type ids)
var prod_progress := 0.0
var repeat := false
var rally := Vector2.INF
var crew := PackedFloat32Array()
var connected := false        ## to the power grid
var power_eff := 0.0          ## 0..1 power supplied
var stalled := ""             ## why production / operation is held up
var operating := false        ## did useful work this second (experience)
var fire_active_t := -100.0
var unloader := -1            ## harvester currently unloading (refinery)
var assist_n := 0             ## constructors that assisted production this tick


func _init(p_id: int, p_army: int, p_type: String, p_tile: Vector2i) -> void:
	id = p_id
	army = p_army
	type = p_type
	def = Defs.BUILDINGS[p_type]
	tile = p_tile
	size = def.size
	pos = Vector2(tile.x + size.x * 0.5, tile.y + size.y * 0.5)
	max_hp = def.hp
	hp = max_hp
	armour = def.armour
	vision = def.vision
	setup_weapons(def.get("weapons", []))


func is_building() -> bool:
	return true


func staff_required() -> int:
	return int(def.staff)


func staff_eff() -> float:
	var req := staff_required()
	if req <= 0:
		return 1.0
	return float(crew.size()) / req


func avg_xp() -> float:
	if crew.is_empty():
		return 0.0
	var s := 0.0
	for x in crew:
		s += x
	return s / crew.size()


## Modest operational benefit from the crew's experience (0..XP_MAX_BONUS).
func xp_bonus() -> float:
	return Defs.XP_MAX_BONUS * clampf(avg_xp() / Defs.XP_VETERAN, 0.0, 1.0)


## Overall effectiveness for production / research / refining.
func efficiency() -> float:
	if not built:
		return 0.0
	var p := power_eff if float(def.power) < 0.0 else 1.0
	return p * staff_eff() * (1.0 + xp_bonus())


func is_defence() -> bool:
	return def.get("defence", false)


func consumes_power() -> bool:
	return float(def.power) < 0.0


func contains_tile(x: int, y: int) -> bool:
	return x >= tile.x and y >= tile.y and x < tile.x + size.x and y < tile.y + size.y


## Distance from p to the footprint rectangle (0 inside).
func dist_to(p: Vector2) -> float:
	var cx := clampf(p.x, tile.x, tile.x + size.x)
	var cy := clampf(p.y, tile.y, tile.y + size.y)
	return p.distance_to(Vector2(cx, cy))
