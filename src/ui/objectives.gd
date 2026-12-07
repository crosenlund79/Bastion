class_name Objectives
extends RefCounted
## The skirmish's guided objectives: the full Survey → Discover → Secure →
## Fortify → Harvest → Research → Manufacture loop as a checklist, each step
## with a one-line hint on how to do it. Steps are checked against the
## simulation once a second and stay done once achieved. Pure logic (the HUD
## shows it), so it is testable headless.

const STEPS := [
	{"id": "power", "title": "Build a Power Plant",
		"hint": "Click a Construction Vehicle, choose Power Plant on the command card (bottom right), then click inside your heartland around the Industrial Command (the placement ghost turns green where you may build)."},
	{"id": "refinery", "title": "Build a Mineral Refinery",
		"hint": "It comes with a Harvester. Harvesters mine ore by themselves and bring it to the nearest refinery."},
	{"id": "factory", "title": "Build an Armour Works",
		"hint": "Ground vehicle production. Select it to queue tanks; right-click the ground to set a rally point."},
	{"id": "fortify", "title": "Fortify a ramp: 2 Gun Emplacements",
		"hint": "Your plateau is reached by two ramps. Guns (with a wall line in front) at a ramp beat much larger attacks. Defences need power and crew."},
	{"id": "aviation", "title": "Research Aviation Engineering",
		"hint": "Build a Research Institute, then press T (Engineering) and start Aviation Engineering."},
	{"id": "survey", "title": "Build a Survey Aircraft",
		"hint": "Build an Aircraft Plant, then a Geological Survey Aircraft. It surveys on its own; V + click sends it to an area. Press F2 for the geology overlay."},
	{"id": "discover", "title": "Discover a rare-earth deposit",
		"hint": "Rare earths are hidden. Follow rising readings on the geology overlay (F2); escort survey flights with Fighters."},
	{"id": "secure", "title": "Secure it: a powered Defence Node",
		"hint": "Run Power Pylons (at most 12 tiles apart) out of your heartland towards the deposit, then build a Defence Node beside it. F3 shows the grid."},
	{"id": "outpost", "title": "Fortify the outpost",
		"hint": "Build a Gun Emplacement or AA Battery within the node's zone. Cut pylons silence it: guard the line."},
	{"id": "harvest", "title": "Harvest rare earths",
		"hint": "Select Harvesters and right-click the rare-earth deposit (or let them find it once it is known)."},
	{"id": "research", "title": "Research Composite Armour",
		"hint": "An advanced programme: it needs rare earths in stock as well as ore."},
	{"id": "manufacture", "title": "Manufacture a Heavy Tank",
		"hint": "Knowledge and materials are separate: each Heavy Tank also costs rare earths."},
	{"id": "victory", "title": "Destroy the enemy Industrial Command",
		"hint": "The Ashkar Consortium holds the opposite plateau. Break its defences with artillery, heavy armour and gunships."},
]

var done := {}   ## step id -> game time achieved


## Updates the checklist; returns ids completed by this call.
func update(world: SimWorld, army_i: int) -> Array:
	var newly: Array = []
	for s in STEPS:
		if done.has(s.id):
			continue
		if check(world, army_i, s.id):
			done[s.id] = world.time
			newly.append(s.id)
	return newly


## First step not yet done (or {} when all are).
func current() -> Dictionary:
	for s in STEPS:
		if not done.has(s.id):
			return s
	return {}


func count_done() -> int:
	return done.size()


static func check(w: SimWorld, a_i: int, id: String) -> bool:
	var a: Army = w.armies[a_i]
	match id:
		"power":
			return not w.army_buildings(a_i, "power_plant").is_empty()
		"refinery":
			return not w.army_buildings(a_i, "refinery").is_empty()
		"factory":
			return not w.army_buildings(a_i, "factory").is_empty()
		"fortify":
			return w.army_buildings(a_i, "gun").size() >= 2
		"aviation":
			return a.has_tech("aviation")
		"survey":
			return not w.army_units(a_i, "survey").is_empty()
		"discover":
			return not _known_rare(w, a_i).is_empty()
		"secure":
			return _secured_node(w, a_i) != null
		"outpost":
			var n := _secured_node(w, a_i)
			if n == null:
				return false
			for b in w.army_buildings(a_i):
				if (b.type == "gun" or b.type == "aa_site") and b.pos.distance_to(n.pos) <= Defs.NODE_ZONE_RADIUS:
					return true
			return false
		"harvest":
			return a.stats.rare_mined > 0.0
		"research":
			return a.has_tech("composite_armour")
		"manufacture":
			return not w.army_units(a_i, "heavy_tank").is_empty()
		"victory":
			return w.winner == a_i
	return false


static func _known_rare(w: SimWorld, a_i: int) -> Array:
	var out: Array = []
	for d in w.map.deposits:
		if d.type == "rare" and d.known.has(a_i):
			out.append(d)
	return out


## A built, powered Defence Node near a known rare-earth deposit.
static func _secured_node(w: SimWorld, a_i: int) -> SimBuilding:
	var deps := _known_rare(w, a_i)
	for n in w.army_buildings(a_i, "node"):
		if not n.connected or n.power_eff <= 0.0:
			continue
		for d in deps:
			if n.pos.distance_to(d.center) <= d.radius + Defs.NODE_ZONE_RADIUS:
				return n
	return null
