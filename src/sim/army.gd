class_name Army
extends RefCounted
## One participating side: stockpiles, engineering, personnel reserves,
## intelligence (fog of war, geological survey, remembered enemy structures).

const SURVEY_CELL := 4        ## tiles per geological survey cell

var index: int
var name: String
var color: Color
var is_ai := false
var res := {"ore": 0.0, "rare": 0.0}
var techs := {}               ## tech id -> true
var research_queue: Array = []
var research_progress := 0.0
var research_stalled := ""
var reserves := PackedFloat32Array()   ## personnel in reserve (experience each)
var recruit_t := 0.0
var power_gen := 0.0
var power_use := 0.0
var power_def_eff := 1.0
var power_ind_eff := 1.0
var power_links: Array = []   ## [Vector2, Vector2] segments of the grid (for display)
var fog: FogOfWar
var survey_w := 0
var surveyed := PackedByteArray()
var survey_signal := PackedFloat32Array()
var known_buildings := {}     ## enemy building id -> {type, army, pos, tile, size}
var hq_id := -1
var defeated := false
var stats := {"ore_mined": 0.0, "rare_mined": 0.0, "units_built": 0, "units_lost": 0, "kills": 0,
	"buildings_lost": 0, "personnel_lost": 0, "xp_lost": 0.0, "deposits_found": 0}


func _init(p_index: int, p_name: String, p_color: Color, map_w: int, map_h: int) -> void:
	index = p_index
	name = p_name
	color = p_color
	res = Defs.START_RESOURCES.duplicate()
	fog = FogOfWar.new(map_w, map_h)
	survey_w = map_w / SURVEY_CELL
	surveyed.resize(survey_w * (map_h / SURVEY_CELL))
	survey_signal.resize(surveyed.size())
	for i in Defs.PERSONNEL_START:
		reserves.append(0.0)


func has_tech(id: String) -> bool:
	return id == "" or techs.has(id)


func can_afford(cost: Dictionary, frac: float = 1.0) -> bool:
	return res.ore >= cost.ore * frac - 0.001 and res.rare >= cost.rare * frac - 0.001


func spend(cost: Dictionary, frac: float) -> void:
	res.ore -= cost.ore * frac
	res.rare -= cost.rare * frac


## Try to pay a fraction of a cost; returns why it failed ("" = paid).
func try_spend(cost: Dictionary, frac: float) -> String:
	if res.rare < cost.rare * frac - 0.0001:
		return "Insufficient rare earths"
	if res.ore < cost.ore * frac - 0.0001:
		return "Insufficient ore"
	spend(cost, frac)
	return ""


func survey_index(p: Vector2) -> int:
	var cx := clampi(int(p.x) / SURVEY_CELL, 0, survey_w - 1)
	var cy := clampi(int(p.y) / SURVEY_CELL, 0, surveyed.size() / survey_w - 1)
	return cy * survey_w + cx


func total_personnel(world_crews: int) -> int:
	return reserves.size() + world_crews
