class_name AICommander
extends RefCounted
## The AI opponent. It plays by the player's rules: it acts only through
## Commands, pays the same costs, needs the same research, materials, power
## and personnel, and knows only what its own fog of war, geological survey
## and remembered sightings tell it. Like a human it knows the map's terrain
## and the two start locations (standard for a 1v1 map), nothing else.
##
## Behaviour (thinks once per second):
##  - Economy: power ahead of demand, refineries with two harvesters each,
##    a factory, research, an aircraft plant once Aviation is known.
##  - Defence: gun emplacements, AA and short walls at its own ramps; a home
##    defence group that answers incursions into its territory.
##  - Research: a fixed engineering priority list, rare-earth programmes when
##    rare earths are available.
##  - Survey: survey aircraft with fighter escort; when a rare-earth deposit is
##    found it runs a pylon line out, builds a Defence Node with guns beside
##    the deposit and its harvesters then mine it.
##  - Attacks: waves of attack-move after a grace period (the player gets
##    time to establish defences), larger as the game goes on.

const GRACE := 540.0          ## no attack before 9 minutes
const WAVE_INTERVAL := 210.0

var world: SimWorld
var army_i: int
var army: Army
var enemy_i: int
var rng := RandomNumberGenerator.new()
var think_t := 0.0
var base: Vector2
var chokes: Array = []
var next_attack := GRACE
var wave := 0
var attack_group: Array = []
var attack_state := "idle"     ## idle | gathering | attacking
var gather_t := 0.0
var _skip_site := {}          ## unreachable construction site id -> retry time
var outpost := {}             ## {deposit, pylons: [Vector2i], node: id, stage}
var saving := false           ## hold back military spending for the outpost
var log: Array = []           ## decisions (debugging / tests)
var research_plan := ["aviation", "ballistics", "reinforced_concrete", "stabilised_mounts", "metallurgy",
	"composite_armour", "rotary_wing", "deep_survey", "radar_fire_control", "walker_systems"]
## (type, count, condition) goals worked through in order.
var build_plan := [
	["power_plant", 1], ["refinery", 1], ["factory", 1], ["refinery", 2], ["research", 1],
	["power_plant", 2], ["gun", 2], ["airfield", 1], ["refinery", 3], ["gun", 4], ["aa_site", 2], ["power_plant", 3],
	["radar", 1], ["refinery", 3], ["power_plant", 4], ["gun", 6], ["aa_site", 3], ["research", 2], ["factory", 2],
]


func _init(p_world: SimWorld, p_army: int, p_seed: int = 7) -> void:
	world = p_world
	army_i = p_army
	army = world.armies[army_i]
	army.is_ai = true
	enemy_i = 1 - army_i if world.armies.size() == 2 else (army_i + 1) % world.armies.size()
	rng.seed = p_seed
	base = world.heartland_center(army_i)
	chokes = world.map.chokes[army_i] if army_i < world.map.chokes.size() else []
	think_t = 0.5


func update(dt: float) -> void:
	if army.defeated or world.winner >= 0:
		return
	think_t -= dt
	if think_t > 0.0:
		return
	think_t = 1.0
	base = world.heartland_center(army_i)
	_constructors()
	_economy_units()
	_research()
	_air()
	_outpost()
	_military()
	_defend()
	_attack()


func _note(s: String) -> void:
	log.append("%.0f %s" % [world.time, s])
	if log.size() > 200:
		log.pop_front()


# --- Construction ---------------------------------------------------------------

func _count(type: String, include_sites: bool = true) -> int:
	return world.army_buildings(army_i, type, not include_sites).size()


func _idle_constructors() -> Array:
	var out := []
	for u in world.army_units(army_i, "constructor"):
		var o: Dictionary = u.current_order()
		if o.is_empty() or o.get("auto", false):
			out.append(u)
	return out


func _projected_power() -> float:
	var gen := 0.0
	var use := 0.0
	for b in world.army_buildings(army_i, "", false):
		var p := float(b.def.power)
		if p > 0.0:
			gen += p
		else:
			use -= p
	return gen - use


func _constructors() -> void:
	var idle := _idle_constructors()
	if idle.is_empty():
		return
	var sites := 0
	for b in world.army_buildings(army_i, "", false):
		if not b.built and b.type != "wall" and b.type != "pylon":
			sites += 1
	# Unfinished sites first (a constructor may have been lost).
	for b in world.army_buildings(army_i, "", false):
		if not b.built and not idle.is_empty():
			var busy := false
			for u in world.army_units(army_i, "constructor"):
				if u.current_order().get("site", -1) == b.id:
					busy = true
			if not busy and world.time >= float(_skip_site.get(b.id, -1.0)):
				var u: SimUnit = idle.back()
				# A site no constructor can reach is left alone for a while
				# (otherwise it would be retried, and given up, every second).
				if b.dist_to(u.pos) > UnitControl.BUILD_REACH and UnitControl.approach_point(world, u, b) == Vector2.INF:
					_skip_site[b.id] = world.time + 120.0
					continue
				idle.pop_back()
				u.orders.clear()
				u.orders.append({"t": "build", "site": b.id})
	if idle.is_empty() or sites >= 2:
		return
	# Power ahead of demand.
	if _projected_power() < 12.0 and army.res.ore > 300.0:
		if _place("power_plant", idle.pop_back()):
			return
	for goal in build_plan:
		if idle.is_empty():
			return
		var type: String = goal[0]
		if _count(type) >= int(goal[1]):
			continue
		if not army.has_tech(Defs.BUILDINGS[type].tech):
			continue
		if army.res.ore < Defs.BUILDINGS[type].cost.ore * 0.35:
			return # save up for the next goal in order
		if type == "gun" or type == "aa_site":
			if _place_defence(type, idle.pop_back()):
				_note("defence %s" % type)
		else:
			_place(type, idle.pop_back())
		return


func _place(type: String, u: SimUnit) -> bool:
	var t := find_spot(type, base, 7.0, Defs.HEARTLAND_RADIUS - 3.0)
	if t.x < 0:
		return false
	var ok := Commands.issue(world, army_i, {"type": "build", "units": [u.id], "building": type, "tile": t})
	if ok:
		_note("build %s at %s" % [type, t])
	return ok


func _place_defence(type: String, u: SimUnit) -> bool:
	if chokes.is_empty():
		return _place(type, u)
	# Spread defences over the ramps, on the plateau behind each ramp top.
	var n := _count(type)
	var c: Dictionary = chokes[n % chokes.size()]
	var dir: Vector2 = c.dir
	var side := dir.orthogonal() * (3.5 if (n / chokes.size()) % 2 == 0 else -3.5)
	var back := -dir * (2.0 if type == "gun" else 6.0)
	var p: Vector2 = c.top + side + back
	var t := find_spot(type, p, 0.0, 7.0, false)
	if t.x < 0:
		return false
	var ok := Commands.issue(world, army_i, {"type": "build", "units": [u.id], "building": type, "tile": t})
	if ok and type == "gun" and n < 2:
		# Short wall stubs either side of the ramp mouth, leaving the middle open.
		var mid: Vector2 = c.top + dir * 2.0
		var o := dir.orthogonal()
		for s in [-1.0, 1.0]:
			var a: Vector2 = mid + o * s * 2.5
			var b: Vector2 = mid + o * s * 5.5
			Commands.issue(world, army_i, {"type": "build_line", "units": [u.id], "building": "wall",
				"from": Vector2i(a), "to": Vector2i(b), "queue": true})
	return ok


## A valid tile for `type` near `around`, keeping a one-tile gap around
## industry and clear of the ramps.
func find_spot(type: String, around: Vector2, min_r: float, max_r: float, avoid_chokes: bool = true) -> Vector2i:
	var size: Vector2i = Defs.BUILDINGS[type].size
	var r := min_r
	var a0 := rng.randf() * TAU
	while r <= max_r:
		var steps := maxi(8, int(r * 1.5))
		for k in steps:
			var ang := a0 + TAU * k / steps
			var p := around + Vector2.from_angle(ang) * r
			var t := Vector2i(int(p.x - size.x * 0.5), int(p.y - size.y * 0.5))
			if Commands.can_place(world, army_i, type, t) != "":
				continue
			if avoid_chokes and _near_choke(Vector2(t) + Vector2(size) * 0.5, 7.0):
				continue
			if size.x > 2 and not _gap_ok(t, size):
				continue
			return t
		r += 1.5
	return Vector2i(-1, -1)


func _near_choke(p: Vector2, d: float) -> bool:
	for c in chokes:
		if p.distance_to(c.top) < d or p.distance_to(c.top - c.dir * 6.0) < d:
			return true
	return false


func _gap_ok(t: Vector2i, size: Vector2i) -> bool:
	for y in range(t.y - 1, t.y + size.y + 1):
		for x in range(t.x - 1, t.x + size.x + 1):
			if world.map.in_bounds(x, y) and world.occupancy[world.map.idx(x, y)] != 0:
				return false
	return true


# --- Units ------------------------------------------------------------------

func _economy_units() -> void:
	var hq := world.hq(army_i)
	var cons := world.army_units(army_i, "constructor").size()
	if hq != null and cons < 3 and hq.queue.is_empty() and army.res.ore > 600.0:
		Commands.issue(world, army_i, {"type": "produce", "building": hq.id, "unit": "constructor"})
	var refineries := world.army_buildings(army_i, "refinery")
	var harvesters := world.army_units(army_i, "harvester").size()
	if harvesters < refineries.size() * 2 and army.res.ore > 250.0:
		for r in refineries:
			if r.queue.is_empty():
				Commands.issue(world, army_i, {"type": "produce", "building": r.id, "unit": "harvester"})
				break


func _research() -> void:
	if not army.research_queue.is_empty() or world.army_buildings(army_i, "research").is_empty():
		return
	for t in research_plan:
		if army.techs.has(t) or not Research.available(army, t):
			continue
		var c: Dictionary = Defs.TECHS[t].cost
		if c.rare > 0 and army.res.rare < c.rare * 0.5:
			continue
		if army.res.ore < c.ore * 0.5:
			return
		Commands.issue(world, army_i, {"type": "research", "tech": t})
		_note("research %s" % t)
		return


func _air() -> void:
	var fields := world.army_buildings(army_i, "airfield")
	if fields.is_empty():
		return
	var f: SimBuilding = fields[0]
	if not f.queue.is_empty():
		return
	var surveys := world.army_units(army_i, "survey")
	var fighters := world.army_units(army_i, "fighter")
	if surveys.is_empty() and army.res.ore > 500.0:
		Commands.issue(world, army_i, {"type": "produce", "building": f.id, "unit": "survey"})
		return
	if fighters.size() < 2 and army.res.ore > 700.0:
		Commands.issue(world, army_i, {"type": "produce", "building": f.id, "unit": "fighter"})
		return
	if army.has_tech("rotary_wing") and army.res.rare > 60.0 and army.res.ore > 1200.0 and world.army_units(army_i, "gunship").size() < 4:
		Commands.issue(world, army_i, {"type": "produce", "building": f.id, "unit": "gunship"})
	# Fighters escort the survey aircraft.
	if not surveys.is_empty():
		for ft in fighters:
			if ft.current_order().is_empty():
				Commands.issue(world, army_i, {"type": "guard", "units": [ft.id], "target": surveys[0].id})


# --- Rare-earth outpost -----------------------------------------------------------

func _outpost() -> void:
	if outpost.is_empty():
		var best: Deposit = null
		var bd := 1e9
		for d in world.map.deposits:
			if d.type != "rare" or not d.is_known(army_i):
				continue
			var dist: float = d.center.distance_to(base)
			# Avoid deposits inside the enemy's sphere.
			if d.center.distance_to(world.map.start_center(enemy_i)) < dist * 0.8:
				continue
			if dist < bd:
				bd = dist
				best = d
		if best == null:
			return
		saving = army.res.ore < 900.0
		if saving:
			return
		outpost = {"deposit": best.id, "stage": "pylons", "pylons": _pylon_route(best.center), "node": -1, "guns": 0}
		_note("outpost at deposit %d" % best.id)
		return
	var d: Deposit = world.map.deposits[outpost.deposit]
	var idle := _idle_constructors()
	match outpost.stage:
		"pylons":
			if idle.is_empty():
				return
			var u: SimUnit = idle[0]
			var placed := 0
			for p in outpost.pylons:
				var t := Vector2i(p)
				if world.building_at(t.x, t.y) != null:
					continue
				var spot := find_spot("pylon", Vector2(t) + Vector2(0.5, 0.5), 0.0, 3.0, false)
				if spot.x >= 0 and Commands.issue(world, army_i, {"type": "build", "units": [u.id], "building": "pylon", "tile": spot, "queue": placed > 0}):
					placed += 1
			outpost.stage = "node"
		"node":
			if outpost.node >= 0 and world.get_entity(outpost.node) != null:
				var n := world.get_entity(outpost.node) as SimBuilding
				if n.built:
					outpost.stage = "guns"
				return
			if idle.is_empty() or army.res.ore < 600.0:
				return
			var toward := (base - d.center).normalized()
			var t := find_spot("node", d.center + toward * (d.radius + 4.0), 0.0, 8.0, false)
			if t.x >= 0 and Commands.issue(world, army_i, {"type": "build", "units": [idle[0].id], "building": "node", "tile": t}):
				outpost.node = world.building_at(t.x, t.y).id
		"guns":
			var n := world.get_entity(outpost.node) as SimBuilding
			if n == null:
				outpost.stage = "node"
				outpost.node = -1
				return
			if idle.is_empty() or army.res.ore < 500.0:
				return
			if outpost.guns >= 3:
				outpost.stage = "done"
				return
			var type := "aa_site" if outpost.guns == 2 else "gun"
			var away := (d.center - base).normalized()
			var t := find_spot(type, n.pos + away * 4.0 + away.orthogonal() * (3.0 if outpost.guns % 2 == 0 else -3.0), 0.0, 6.0, false)
			if t.x >= 0 and Commands.issue(world, army_i, {"type": "build", "units": [idle[0].id], "building": type, "tile": t}):
				outpost.guns += 1
		"done":
			var n := world.get_entity(outpost.node) as SimBuilding
			if n == null:
				outpost.stage = "node"
				outpost.node = -1
				outpost.guns = 0
			else:
				# Repair the line if a pylon was destroyed.
				if not n.connected and not idle.is_empty():
					outpost.stage = "pylons"
				_assign_rare_harvesters(d)


## Once the outpost stands, dedicate two harvesters to the rare earths.
func _assign_rare_harvesters(d: Deposit) -> void:
	var assigned := 0
	var free: Array = []
	for u in world.army_units(army_i, "harvester"):
		if u.h_manual_deposit == d.id:
			assigned += 1
		elif u.h_manual_deposit < 0:
			free.append(u)
	if assigned >= 2 or free.is_empty():
		return
	free.sort_custom(func(a, b): return a.pos.distance_to(d.center) < b.pos.distance_to(d.center))
	var ids: Array = []
	for i in mini(2 - assigned, free.size()):
		ids.append(free[i].id)
	if Commands.issue(world, army_i, {"type": "harvest", "units": ids, "deposit": d.id}):
		_note("harvesters %s to rare deposit %d" % [ids, d.id])


## Pylon positions from the heartland edge to the deposit, ~10 tiles apart.
func _pylon_route(target: Vector2) -> Array:
	var out := []
	var dir := (target - base).normalized()
	var start := base + dir * (Defs.HEARTLAND_RADIUS - 2.0)
	var dist := start.distance_to(target) - 6.0
	var n := int(ceil(dist / 10.0))
	for i in range(1, n + 1):
		out.append(start + dir * minf(i * 10.0, dist))
	return out


# --- Military -----------------------------------------------------------------

func _military_units() -> Array:
	var out := []
	for u in world.units:
		if u.alive and u.army == army_i and u.has_weapons():
			out.append(u)
	return out


func _military() -> void:
	var reserve := 400.0 if world.time > 240.0 else 900.0
	if saving or (not outpost.is_empty() and outpost.stage != "done"):
		reserve = 1300.0
	for f in world.army_buildings(army_i, "factory"):
		if f.queue.size() >= 2 or army.res.ore < reserve:
			continue
		var choice := "light_tank"
		var roll := rng.randf()
		var mil := _military_units()
		var aa := 0
		for u in mil:
			if u.type == "aa_vehicle":
				aa += 1
		var enemy_air := false
		for u in world.units:
			if u.alive and u.army != army_i and u.is_air() and u.has_weapons() and world.visible_to(army_i, u):
				enemy_air = true
		if (enemy_air and aa < 4) or (aa * 6 < mil.size() and roll < 0.3):
			choice = "aa_vehicle"
		elif army.has_tech("walker_systems") and army.res.rare >= 40.0 and roll < 0.25:
			choice = "mech"
		elif army.has_tech("composite_armour") and army.res.rare >= 25.0 and roll < 0.6:
			choice = "heavy_tank"
		elif army.has_tech("ballistics") and roll < 0.75 and _count_units("artillery") < 4:
			choice = "artillery"
		Commands.issue(world, army_i, {"type": "produce", "building": f.id, "unit": choice})
		if f.rally == Vector2.INF:
			Commands.issue(world, army_i, {"type": "rally", "building": f.id, "pos": _home_rally()})


func _count_units(type: String) -> int:
	return world.army_units(army_i, type).size()


func _home_rally() -> Vector2:
	if chokes.is_empty():
		return base
	var p := Vector2.ZERO
	for c in chokes:
		p += c.top
	p /= chokes.size()
	return base.lerp(p, 0.6)


## Answer enemies seen inside or near the territory.
func _defend() -> void:
	var threat: SimEntity = null
	for u in world.units:
		if not u.alive or u.army == army_i or not u.has_weapons():
			continue
		if u.pos.distance_to(base) > Defs.HEARTLAND_RADIUS + 10.0 and not _near_outpost(u.pos):
			continue
		if world.visible_to(army_i, u):
			threat = u
			break
	if threat == null:
		return
	var ids := []
	for u in _military_units():
		if attack_group.has(u.id) and attack_state != "idle":
			continue
		var o: Dictionary = u.current_order()
		if o.is_empty() or o.get("t", "") == "move":
			ids.append(u.id)
	if not ids.is_empty():
		Commands.issue(world, army_i, {"type": "amove", "units": ids, "pos": threat.pos})


func _near_outpost(p: Vector2) -> bool:
	if outpost.is_empty() or outpost.node < 0:
		return false
	var n := world.get_entity(outpost.node)
	return n != null and n.pos.distance_to(p) < 20.0


func _strength(ids: Array) -> float:
	var s := 0.0
	for id in ids:
		var u := world.get_entity(id)
		if u != null:
			s += float(u.def.cost.ore) + float(u.def.cost.rare) * 8.0
	return s


func _attack() -> void:
	attack_group = attack_group.filter(func(id): return world.get_entity(id) != null)
	match attack_state:
		"idle":
			if world.time < next_attack:
				return
			var mil := _military_units()
			var pool := []
			for u in mil:
				if u.type != "aa_vehicle" or pool.size() % 4 == 0:
					pool.append(u.id)
			var need := 4500.0 * pow(1.3, wave)
			if _strength(pool) < need:
				return
			# Keep a quarter at home.
			pool.shuffle()
			attack_group = pool.slice(0, int(pool.size() * 0.75))
			attack_state = "gathering"
			gather_t = 0.0
			var stage := _stage_point()
			Commands.issue(world, army_i, {"type": "move", "units": attack_group, "pos": stage})
			_note("wave %d gathering (%d units)" % [wave + 1, attack_group.size()])
		"gathering":
			gather_t += 1.0
			var stage := _stage_point()
			var near := 0
			for id in attack_group:
				if world.get_entity(id).pos.distance_to(stage) < 10.0:
					near += 1
			if near >= attack_group.size() * 0.8 or gather_t > 45.0:
				attack_state = "attacking"
				wave += 1
				Commands.issue(world, army_i, {"type": "amove", "units": attack_group, "pos": _attack_target()})
				_note("wave %d attacking" % wave)
		"attacking":
			if attack_group.size() < 3:
				attack_state = "idle"
				next_attack = world.time + WAVE_INTERVAL
				# Survivors return home.
				if not attack_group.is_empty():
					Commands.issue(world, army_i, {"type": "move", "units": attack_group, "pos": _home_rally()})
				attack_group.clear()
				return
			# Keep pushing: retarget idle attackers.
			var idle := []
			for id in attack_group:
				var u := world.get_entity(id) as SimUnit
				if u.orders.is_empty():
					idle.append(id)
			if idle.size() > attack_group.size() / 2:
				Commands.issue(world, army_i, {"type": "amove", "units": idle, "pos": _attack_target()})


func _stage_point() -> Vector2:
	if chokes.is_empty():
		return base
	var target := world.map.start_center(enemy_i)
	var best: Dictionary = chokes[0]
	for c in chokes:
		if c.bottom.distance_to(target) < best.bottom.distance_to(target):
			best = c
	return best.bottom + best.dir * 4.0


## Nearest remembered enemy structure, else the enemy's start location.
func _attack_target() -> Vector2:
	var best := world.map.start_center(enemy_i)
	var bd := 1e9
	var from := _stage_point()
	for id in army.known_buildings:
		var k: Dictionary = army.known_buildings[id]
		if k.army != enemy_i:
			continue
		var d: float = k.pos.distance_to(from)
		if k.type == "wall" or k.type == "pylon":
			d += 30.0
		if d < bd:
			bd = d
			best = k.pos
	return best
