class_name Deposit
extends RefCounted
## A compact strip-mining area of concentrated minerals. Productivity falls as
## material is extracted but never reaches zero (Defs.DEPOSIT_FLOOR).

var id: int
var type: String          ## "ore" (common industrial minerals) or "rare" (rare earths)
var center: Vector2
var radius: float
var yield_mult := 1.0     ## geological quality (1.0 = typical)
var extracted := 0.0
var hidden := false       ## advanced deposits: must be found by geological survey
var known := {}           ## army index -> true


func _init(p_id: int, p_type: String, p_center: Vector2, p_radius: float, p_hidden: bool, p_yield := 1.0) -> void:
	id = p_id
	type = p_type
	center = p_center
	radius = p_radius
	hidden = p_hidden
	yield_mult = p_yield


## Current productivity 0..1 (relative to a fresh deposit), never below the floor.
func richness() -> float:
	var f := Defs.DEPOSIT_FLOOR
	return f + (1.0 - f) * exp(-extracted / Defs.DEPOSIT_SCALE[type])


## Extraction rate (units per second) for one harvester working here.
func rate() -> float:
	return Defs.HARVEST_RATE[type] * yield_mult * richness()


func take(amount: float) -> float:
	extracted += amount
	return amount


func is_known(army: int) -> bool:
	return known.has(army)
