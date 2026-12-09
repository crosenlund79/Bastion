class_name SimUnit
extends SimEntity
## A vehicle or aircraft. Orders are executed by UnitControl.

const STANCE_AGGRESSIVE := 0
const STANCE_DEFENSIVE := 1
const STANCE_HOLD_FIRE := 2

const H_SEEK := 0
const H_TO_DEPOSIT := 1
const H_HARVEST := 2
const H_TO_REFINERY := 3
const H_UNLOAD := 4
const H_WAIT := 5

var move_class: int
var speed: float
var radius: float
var facing := 0.0             ## radians, atan2(dir.y, dir.x)
var prev_pos: Vector2
var prev_facing := 0.0
var orders: Array = []        ## queued orders (dictionaries), orders[0] active
var stance := STANCE_AGGRESSIVE
var hold := false             ## hold position
var home: Vector2             ## leash anchor when idle
var moving := false

# Path following
var path := PackedVector2Array()
var path_i := 0
var path_goal := Vector2.INF
var path_wait := 0            ## ticks to wait for a path budget slot
var stuck_t := 0.0
var stuck_count := 0
var last_progress_pos: Vector2
var path_fail_goal := Vector2.INF   ## goal last found unreachable
var path_fail_t := -100.0
var formation_speed := 0.0

# Harvester
var cargo := 0.0
var cargo_type := ""
var h_state := H_SEEK
var h_deposit := -1
var h_spot := Vector2.ZERO
var h_refinery := -1
var h_avoid := {}             ## deposit id -> time until avoided
var h_wait := 0.0
var h_manual_deposit := -1    ## player-chosen deposit (harvest order)
var h_slot := -1              ## extraction slot at the deposit (Harvesting.slot_pos)
var work_id := -1             ## building this constructor applied work to this tick (build / repair / assist)
var work_tile := Vector2i(-1, -1)  ## tile this constructor paved this tick
var auto_assist := true       ## constructor Auto Assist (Operation 002 #011)
var auto_avoid := {}          ## target id -> time until Auto Assist skips it (unreachable)

# Survey aircraft
var auto_survey := true
var orbit_angle := 0.0

var kills := 0


func _init(p_id: int, p_army: int, p_type: String, p_pos: Vector2) -> void:
	id = p_id
	army = p_army
	type = p_type
	def = Defs.UNITS[p_type]
	pos = p_pos
	prev_pos = p_pos
	home = p_pos
	last_progress_pos = p_pos
	max_hp = def.hp
	hp = max_hp
	armour = def.armour
	vision = def.vision
	move_class = def.move
	speed = def.speed
	radius = def.radius
	setup_weapons(def.weapons)
	if type == "fighter":
		stance = STANCE_AGGRESSIVE
	orbit_angle = float(p_id) * 1.7


func is_air() -> bool:
	return move_class == Defs.MOVE_AIR


func is_harvester() -> bool:
	return type == "harvester"


func is_constructor() -> bool:
	return type == "constructor"


func current_order() -> Dictionary:
	return orders[0] if not orders.is_empty() else {}


func clear_path() -> void:
	path = PackedVector2Array()
	path_i = 0
	path_goal = Vector2.INF


func capacity() -> float:
	if not is_harvester():
		return 0.0
	return def.capacity_rare if cargo_type == "rare" else def.capacity_ore
