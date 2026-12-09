class_name Defs
extends RefCounted
## Static game data for Vertical Slice 001: buildings, units, weapons, armour,
## engineering tree. Pure data: every number here is a provisional balance
## value (docs/DESIGN.md, "Balance"), not a confirmed design decision.
##
## Units of measure: distances in map tiles (1 tile ~ 4 m), time in seconds,
## "ore" = common industrial minerals, "rare" = rare-earth concentrate (the one
## advanced mineral), power in MW.

const TICK := 0.1                ## Simulation step (s); 10 Hz fixed tick.
const LEVEL_H := 1.5             ## World height (tiles) of one terrain level.

## Terrain kinds (GameMap.kind).
const T_SAND := 0
const T_HARDPAN := 1
const T_DUNE := 2
const T_ROCK := 3

## Movement classes (navigation grids).
const MOVE_WHEELED := 0
const MOVE_TRACKED := 1
const MOVE_LEGGED := 2
const MOVE_AIR := 3

## Placement zones.
const ZONE_HEARTLAND := 0        ## Original base territory only.
const ZONE_DEFENCE := 1          ## Heartland or a connected defence node's zone.
const ZONE_FREE := 2             ## Anywhere explored and buildable (pylons, nodes).

const HEARTLAND_RADIUS := 34.0
const NODE_ZONE_RADIUS := 14.0
const PYLON_LINK := 12.0

## Armour multipliers by weapon kind.
const ARMOUR := {
	"mg":        {"light": 1.0, "medium": 0.45, "heavy": 0.2, "structure": 0.25, "wall": 0.1, "air": 0.6},
	"cannon":    {"light": 1.1, "medium": 1.0, "heavy": 0.85, "structure": 0.7, "wall": 0.6, "air": 0.0},
	"he":        {"light": 1.2, "medium": 0.9, "heavy": 0.6, "structure": 1.3, "wall": 1.4, "air": 0.0},
	"rocket":    {"light": 1.0, "medium": 1.0, "heavy": 0.9, "structure": 0.9, "wall": 0.7, "air": 0.0},
	"flak":      {"light": 0.0, "medium": 0.0, "heavy": 0.0, "structure": 0.0, "wall": 0.0, "air": 1.0},
	"aa_missile":{"light": 0.0, "medium": 0.0, "heavy": 0.0, "structure": 0.0, "wall": 0.0, "air": 1.0},
}

## Weapons. targets: bit flags G (ground units), A (air), S (structures).
const TG_GROUND := 1
const TG_AIR := 2
const TG_STRUCT := 4

const WEAPONS := {
	"mg_light":   {"kind": "mg", "damage": 9.0, "range": 6.0, "cooldown": 0.3, "speed": 0.0, "splash": 0.0, "targets": 5, "accuracy": 0.8},
	"cannon_40":  {"kind": "cannon", "damage": 38.0, "range": 7.0, "cooldown": 1.6, "speed": 30.0, "splash": 0.0, "targets": 5, "accuracy": 0.85},
	"cannon_120": {"kind": "cannon", "damage": 120.0, "range": 8.5, "cooldown": 3.2, "speed": 34.0, "splash": 0.6, "targets": 5, "accuracy": 0.85},
	"mech_cannon":{"kind": "cannon", "damage": 34.0, "range": 7.5, "cooldown": 0.9, "speed": 30.0, "splash": 0.0, "targets": 5, "accuracy": 0.8},
	"mech_rocket":{"kind": "rocket", "damage": 60.0, "range": 8.0, "cooldown": 4.0, "speed": 18.0, "splash": 1.0, "targets": 7, "accuracy": 0.75, "vs_air": 0.6},
	"howitzer":   {"kind": "he", "damage": 150.0, "range": 20.0, "min_range": 5.0, "cooldown": 6.0, "speed": 16.0, "splash": 2.2, "targets": 5, "accuracy": 0.55, "ballistic": true},
	"flak_mobile":{"kind": "flak", "damage": 26.0, "range": 10.0, "cooldown": 0.8, "speed": 40.0, "splash": 0.8, "targets": 2, "accuracy": 0.7},
	"aa_missile": {"kind": "aa_missile", "damage": 70.0, "range": 10.0, "cooldown": 3.0, "speed": 26.0, "splash": 0.0, "targets": 2, "accuracy": 0.9},
	"gunship_rkt":{"kind": "rocket", "damage": 55.0, "range": 7.0, "cooldown": 2.2, "speed": 22.0, "splash": 0.8, "targets": 5, "accuracy": 0.8},
	"gunship_gun":{"kind": "mg", "damage": 14.0, "range": 6.0, "cooldown": 0.25, "speed": 0.0, "splash": 0.0, "targets": 5, "accuracy": 0.75},
	"turret_gun": {"kind": "cannon", "damage": 95.0, "range": 11.0, "cooldown": 2.2, "speed": 36.0, "splash": 0.5, "targets": 5, "accuracy": 0.9},
	"turret_flak":{"kind": "flak", "damage": 34.0, "range": 13.0, "cooldown": 0.7, "speed": 44.0, "splash": 1.0, "targets": 2, "accuracy": 0.75},
}

## Units. move: movement class. armour class. cost {ore, rare}. tech: required
## engineering ("" = none). made_at: buildings that can produce it.
const UNITS := {
	"constructor": {
		"name": "Construction Vehicle", "move": MOVE_TRACKED, "hp": 450.0, "armour": "medium",
		"speed": 2.4, "radius": 0.55, "vision": 8.0, "cost": {"ore": 500, "rare": 0}, "time": 14.0,
		"weapons": [], "tech": "", "made_at": ["hq", "factory"], "role": "Builds and repairs structures.",
	},
	"harvester": {
		"name": "Harvester", "move": MOVE_TRACKED, "hp": 1000.0, "armour": "heavy",
		"speed": 2.0, "radius": 0.7, "vision": 6.0, "cost": {"ore": 700, "rare": 0}, "time": 16.0,
		"weapons": [], "tech": "", "made_at": ["refinery", "factory"], "role": "Autonomous mineral extraction.",
		"capacity_ore": 300.0, "capacity_rare": 50.0,
	},
	"light_tank": {
		"name": "Light Tank", "move": MOVE_WHEELED, "hp": 380.0, "armour": "light",
		"speed": 3.8, "radius": 0.5, "vision": 10.0, "cost": {"ore": 320, "rare": 0}, "time": 9.0,
		"weapons": ["cannon_40", "mg_light"], "tech": "", "made_at": ["factory"], "role": "Fast raider and scout.",
	},
	"heavy_tank": {
		"name": "Heavy Tank", "move": MOVE_TRACKED, "hp": 1250.0, "armour": "heavy",
		"speed": 1.9, "radius": 0.7, "vision": 8.0, "cost": {"ore": 780, "rare": 25}, "time": 18.0,
		"weapons": ["cannon_120", "mg_light"], "tech": "composite_armour", "made_at": ["factory"], "role": "Main battle tank; breaks defences.",
	},
	"mech": {
		"name": "Combat Mech", "move": MOVE_LEGGED, "hp": 850.0, "armour": "medium",
		"speed": 2.3, "radius": 0.6, "vision": 9.0, "cost": {"ore": 900, "rare": 40}, "time": 20.0,
		"weapons": ["mech_cannon", "mech_rocket"], "tech": "walker_systems", "made_at": ["factory"],
		"role": "Climbs rock and low escarpments; rockets reach aircraft.",
	},
	"artillery": {
		"name": "Mobile Artillery", "move": MOVE_TRACKED, "hp": 420.0, "armour": "light",
		"speed": 1.8, "radius": 0.65, "vision": 7.0, "cost": {"ore": 820, "rare": 0}, "time": 18.0,
		"weapons": ["howitzer"], "tech": "ballistics", "made_at": ["factory"], "role": "Long-range siege; useless up close.",
	},
	"aa_vehicle": {
		"name": "Mobile AA", "move": MOVE_WHEELED, "hp": 460.0, "armour": "light",
		"speed": 3.1, "radius": 0.55, "vision": 11.0, "cost": {"ore": 450, "rare": 0}, "time": 11.0,
		"weapons": ["flak_mobile"], "tech": "", "made_at": ["factory"], "role": "Escorts against aircraft.",
	},
	"survey": {
		"name": "Geological Survey Aircraft", "move": MOVE_AIR, "hp": 260.0, "armour": "air",
		"speed": 6.0, "radius": 0.6, "vision": 9.0, "cost": {"ore": 600, "rare": 0}, "time": 14.0,
		"weapons": [], "tech": "aviation", "made_at": ["airfield"], "role": "Reveals advanced mineral deposits.",
		"scan": 10.0,
	},
	"fighter": {
		"name": "Fighter", "move": MOVE_AIR, "hp": 320.0, "armour": "air",
		"speed": 9.5, "radius": 0.6, "vision": 12.0, "cost": {"ore": 650, "rare": 0}, "time": 14.0,
		"weapons": ["aa_missile"], "tech": "aviation", "made_at": ["airfield"], "role": "Air superiority; protects survey flights.",
	},
	"gunship": {
		"name": "Attack Gunship", "move": MOVE_AIR, "hp": 720.0, "armour": "air",
		"speed": 4.6, "radius": 0.8, "vision": 9.0, "cost": {"ore": 950, "rare": 30}, "time": 20.0,
		"weapons": ["gunship_rkt", "gunship_gun"], "tech": "rotary_wing", "made_at": ["airfield"], "role": "Ground attack from the air.",
	},
}

## Buildings. size in tiles (w, h). power: +generation / -consumption (MW).
## staff: personnel required. zone: placement rule. defence: powered first.
const BUILDINGS := {
	"hq": {
		"name": "Industrial Command", "size": Vector2i(6, 6), "hp": 9000.0, "armour": "structure",
		"cost": {"ore": 0, "rare": 0}, "time": 1.0, "power": 20.0, "staff": 10, "vision": 14.0,
		"zone": ZONE_HEARTLAND, "tech": "", "buildable": false, "produces": ["constructor"],
		"role": "Heart of the industrial base. Lose it and the war is lost.",
	},
	"power_plant": {
		"name": "Power Plant", "size": Vector2i(4, 4), "hp": 2600.0, "armour": "structure",
		"cost": {"ore": 650, "rare": 0}, "time": 22.0, "power": 70.0, "staff": 6, "vision": 6.0,
		"zone": ZONE_HEARTLAND, "tech": "", "buildable": true, "role": "Gas-turbine generation: +70 MW.",
	},
	"refinery": {
		"name": "Mineral Refinery", "size": Vector2i(5, 4), "hp": 3200.0, "armour": "structure",
		"cost": {"ore": 1000, "rare": 0}, "time": 28.0, "power": -18.0, "staff": 8, "vision": 6.0,
		"zone": ZONE_HEARTLAND, "tech": "", "buildable": true, "produces": ["harvester"], "free_unit": "harvester",
		"role": "Receives harvester loads. Comes with one harvester.",
	},
	"factory": {
		"name": "Armour Works", "size": Vector2i(6, 5), "hp": 4200.0, "armour": "structure",
		"cost": {"ore": 1400, "rare": 0}, "time": 36.0, "power": -25.0, "staff": 12, "vision": 6.0,
		"zone": ZONE_HEARTLAND, "tech": "", "buildable": true,
		"produces": ["light_tank", "heavy_tank", "mech", "artillery", "aa_vehicle", "harvester", "constructor"],
		"role": "Ground vehicle production.",
	},
	"airfield": {
		"name": "Aircraft Plant", "size": Vector2i(6, 6), "hp": 3800.0, "armour": "structure",
		"cost": {"ore": 1600, "rare": 0}, "time": 40.0, "power": -30.0, "staff": 12, "vision": 8.0,
		"zone": ZONE_HEARTLAND, "tech": "aviation", "buildable": true, "produces": ["survey", "fighter", "gunship"],
		"role": "Aircraft production.",
	},
	"research": {
		"name": "Research Institute", "size": Vector2i(4, 4), "hp": 2400.0, "armour": "structure",
		"cost": {"ore": 1000, "rare": 0}, "time": 28.0, "power": -20.0, "staff": 10, "vision": 6.0,
		"zone": ZONE_HEARTLAND, "tech": "", "buildable": true, "role": "Runs engineering programmes.",
	},
	"pylon": {
		"name": "Power Pylon", "size": Vector2i(1, 1), "hp": 380.0, "armour": "structure",
		"cost": {"ore": 60, "rare": 0}, "time": 4.0, "power": 0.0, "staff": 0, "vision": 3.0,
		"zone": ZONE_FREE, "tech": "", "buildable": true, "role": "Carries power up to 12 tiles. Vulnerable.",
	},
	"node": {
		"name": "Defence Node", "size": Vector2i(3, 3), "hp": 3000.0, "armour": "structure",
		"cost": {"ore": 1200, "rare": 0}, "time": 32.0, "power": -10.0, "staff": 6, "vision": 12.0,
		"zone": ZONE_FREE, "tech": "", "buildable": true, "defence": true,
		"role": "Forward command post: allows defences within 14 tiles. Needs a power line.",
	},
	"wall": {
		"name": "Wall", "size": Vector2i(1, 1), "hp": 1600.0, "armour": "wall",
		"cost": {"ore": 25, "rare": 0}, "time": 2.0, "power": 0.0, "staff": 0, "vision": 1.0,
		"zone": ZONE_DEFENCE, "tech": "", "buildable": true, "role": "Blocks ground movement.",
	},
	"gun": {
		"name": "Gun Emplacement", "size": Vector2i(2, 2), "hp": 2200.0, "armour": "structure",
		"cost": {"ore": 450, "rare": 0}, "time": 14.0, "power": -8.0, "staff": 3, "vision": 11.0,
		"zone": ZONE_DEFENCE, "tech": "", "buildable": true, "defence": true, "weapons": ["turret_gun"],
		"role": "Anti-armour cannon. Needs power and crew.",
	},
	"aa_site": {
		"name": "AA Battery", "size": Vector2i(2, 2), "hp": 1800.0, "armour": "structure",
		"cost": {"ore": 400, "rare": 0}, "time": 12.0, "power": -8.0, "staff": 3, "vision": 13.0,
		"zone": ZONE_DEFENCE, "tech": "", "buildable": true, "defence": true, "weapons": ["turret_flak"],
		"role": "Anti-aircraft flak. Needs power and crew.",
	},
	"radar": {
		"name": "Radar Station", "size": Vector2i(2, 2), "hp": 1400.0, "armour": "structure",
		"cost": {"ore": 550, "rare": 0}, "time": 16.0, "power": -15.0, "staff": 4, "vision": 32.0,
		"zone": ZONE_DEFENCE, "tech": "", "buildable": true, "defence": true,
		"role": "Wide-area detection (32 tiles) while powered.",
	},
}

## Engineering tree. cost drained while researching. unlocks: shown in UI.
const TECHS := {
	"aviation": {
		"name": "Aviation Engineering", "cost": {"ore": 900, "rare": 0}, "time": 45.0, "requires": [],
		"unlocks": "Aircraft Plant, Geological Survey Aircraft, Fighter",
	},
	"ballistics": {
		"name": "Ballistic Fire Control", "cost": {"ore": 800, "rare": 0}, "time": 40.0, "requires": [],
		"unlocks": "Mobile Artillery",
	},
	"stabilised_mounts": {
		"name": "Stabilised Gun Mounts", "cost": {"ore": 700, "rare": 0}, "time": 35.0, "requires": [],
		"unlocks": "Gun Emplacements +15% range, +15% damage",
	},
	"reinforced_concrete": {
		"name": "Reinforced Concrete", "cost": {"ore": 600, "rare": 0}, "time": 30.0, "requires": [],
		"unlocks": "Structures +30% integrity",
	},
	"metallurgy": {
		"name": "Process Metallurgy", "cost": {"ore": 800, "rare": 0}, "time": 35.0, "requires": [],
		"unlocks": "Harvester capacity +25%, refinery throughput +25%",
	},
	"deep_survey": {
		"name": "Deep Geological Survey", "cost": {"ore": 600, "rare": 0}, "time": 30.0, "requires": ["aviation"],
		"unlocks": "Survey scanner radius +50%",
	},
	"radar_fire_control": {
		"name": "Radar Fire Control", "cost": {"ore": 700, "rare": 20}, "time": 35.0, "requires": ["aviation"],
		"unlocks": "AA weapons +20% damage and range",
	},
	"composite_armour": {
		"name": "Composite Armour", "cost": {"ore": 900, "rare": 60}, "time": 45.0, "requires": [],
		"unlocks": "Heavy Tank (needs rare earths per vehicle)",
	},
	"rotary_wing": {
		"name": "Rotary-Wing Gunships", "cost": {"ore": 1000, "rare": 40}, "time": 45.0, "requires": ["aviation"],
		"unlocks": "Attack Gunship (needs rare earths per aircraft)",
	},
	"walker_systems": {
		"name": "Walker Systems", "cost": {"ore": 1200, "rare": 120}, "time": 60.0, "requires": ["composite_armour"],
		"unlocks": "Combat Mech (needs rare earths per mech)",
	},
}

## Display order for menus.
const BUILD_MENU := ["power_plant", "refinery", "factory", "research", "airfield", "pylon", "node", "wall", "gun", "aa_site", "radar"]
const TECH_ORDER := ["aviation", "ballistics", "stabilised_mounts", "reinforced_concrete", "metallurgy",
	"composite_armour", "deep_survey", "radar_fire_control", "rotary_wing", "walker_systems"]

## Personnel.
const PERSONNEL_START := 70
const PERSONNEL_CAP := 160
const RECRUIT_INTERVAL := 5.0
const XP_VETERAN := 600.0        ## crew-average xp (seconds of operation) for full bonus
const XP_MAX_BONUS := 0.15       ## modest: +15% at full experience

## Deposits: productivity floor (never exhausted) and decay scale.
const DEPOSIT_FLOOR := 0.3
const DEPOSIT_SCALE := {"ore": 9000.0, "rare": 1800.0}
const HARVEST_RATE := {"ore": 26.0, "rare": 5.0}     ## per second at full richness
const UNLOAD_RATE := {"ore": 90.0, "rare": 15.0}     ## per second at a refinery
const HARVEST_CROWD_PENALTY := 4.0
## Factory assistance (Operation 002 #002): each constructor assisting a
## production building adds this fraction of the building's base production
## speed. Materials drain at the same higher rate; the total cost of a unit is
## unchanged. 0 = no cap on the number of assisting constructors.
const FACTORY_ASSIST_RATE := 0.5
const FACTORY_ASSIST_MAX := 0
## Paving (Operation 002 #010): cost and constructor time per tile, and the
## ground-vehicle speed multiplier on paved tiles (path cost is its inverse).
const PAVE_COST := {"ore": 5.0, "rare": 0.0}
const PAVE_TIME := 0.8
const PAVE_SPEED_MULT := 1.35
const PAVE_MAX_TILES := 3000      ## largest single blueprint
## Constructor Auto Assist (Operation 002 #011): idle constructors with Auto
## Assist on join committed work within AUTO_ASSIST_RANGE tiles, but only while
## the army holds more than AUTO_ASSIST_RESERVE (they drop auto work below
## half of it), so automation never drains the economy.
const AUTO_ASSIST_RANGE := 36.0
const AUTO_ASSIST_RESERVE := {"ore": 400.0}   ## tiles of extra distance per harvester beyond half a deposit's slots

const START_RESOURCES := {"ore": 4000.0, "rare": 0.0}


static func unit(id: String) -> Dictionary:
	return UNITS[id]


static func building(id: String) -> Dictionary:
	return BUILDINGS[id]


static func weapon(id: String) -> Dictionary:
	return WEAPONS[id]


static func is_air_type(id: String) -> bool:
	return UNITS.has(id) and UNITS[id].move == MOVE_AIR


static func armour_mult(kind: String, armour: String) -> float:
	return ARMOUR[kind].get(armour, 1.0)


static func level_name(avg_xp: float) -> String:
	if avg_xp >= XP_VETERAN:
		return "Elite"
	if avg_xp >= 240.0:
		return "Veteran"
	if avg_xp >= 60.0:
		return "Regular"
	return "Trainee"
