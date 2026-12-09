class_name Harvesting
extends RefCounted
## Autonomous Dune-style harvesting: find a known deposit, extract, carry the
## load to the nearest refinery, unload, repeat.
## - Unassigned harvesters choose the nearest suitable, known and reachable
##   deposit (mildly spreading out when one is crowded; rare earths count as
##   nearer while the army is short of them).
## - A player's harvest order is a persistent assignment: the harvester keeps
##   returning to that deposit and is never moved to a richer one; only a new
##   harvest order or "auto-harvest" changes it.
## - Any number of harvesters can share a deposit: each takes one of the
##   deposit's extraction slots (spread over the pit), and harvesters waiting
##   for a busy refinery queue beside the dock instead of on it.
## - Attacked harvesters withdraw: automatic ones avoid that deposit for a
##   while; assigned ones pause and then return (the assignment is kept).

const AVOID_TIME := 45.0
const AVOID_TIME_ASSIGNED := 20.0
const REACH_CACHE_TIME := 60.0

## world instance id -> {key: [reachable, time]}
static var _reach_cache := {}


static func update(world: SimWorld, u: SimUnit, dt: float) -> void:
	var army: Army = world.armies[u.army]
	# Under fire away from base: unload and avoid this deposit for a while.
	if world.time - u.last_hit_time < 0.15 and (u.h_state == SimUnit.H_HARVEST or u.h_state == SimUnit.H_TO_DEPOSIT):
		if u.h_deposit >= 0:
			u.h_avoid[u.h_deposit] = world.time + (AVOID_TIME_ASSIGNED if u.h_deposit == u.h_manual_deposit else AVOID_TIME)
		u.h_state = SimUnit.H_TO_REFINERY
		u.clear_path()
	match u.h_state:
		SimUnit.H_SEEK:
			if u.cargo > 0.0 and u.cargo >= u.capacity() * 0.5:
				u.h_state = SimUnit.H_TO_REFINERY
				return
			var d := choose_deposit(world, u)
			if d == null:
				u.h_state = SimUnit.H_WAIT
				u.h_wait = 3.0
				return
			if u.cargo > 0.0 and u.cargo_type != d.type:
				u.h_state = SimUnit.H_TO_REFINERY
				return
			u.h_deposit = d.id
			u.h_spot = _spot(world, u, d)
			u.h_state = SimUnit.H_TO_DEPOSIT
			u.clear_path()
		SimUnit.H_TO_DEPOSIT:
			var d: Deposit = world.map.deposits[u.h_deposit]
			if UnitControl.go_to(world, u, u.h_spot, 0.6, dt) or u.pos.distance_to(d.center) <= d.radius - 0.3:
				if u.pos.distance_to(d.center) <= d.radius + 0.8:
					u.h_state = SimUnit.H_HARVEST
					u.moving = false
				else:
					u.h_spot = _spot(world, u, d)
					u.clear_path()
		SimUnit.H_HARVEST:
			var d: Deposit = world.map.deposits[u.h_deposit]
			if u.cargo_type != d.type:
				u.cargo_type = d.type
			var cap := capacity(army, u)
			var amount := minf(d.rate() * dt, cap - u.cargo)
			d.take(amount)
			u.cargo += amount
			u.moving = false
			if u.cargo >= cap - 0.01:
				u.h_state = SimUnit.H_TO_REFINERY
				u.clear_path()
		SimUnit.H_TO_REFINERY:
			var r := _refinery(world, u)
			if r == null:
				u.h_state = SimUnit.H_WAIT
				u.h_wait = 3.0
				return
			u.h_refinery = r.id
			var dock := dock_point(world, r)
			var free := r.unloader == -1 or r.unloader == u.id or world.get_entity(r.unloader) == null
			if not free and u.pos.distance_to(dock) > 1.4:
				# Busy: wait beside the dock (spread out), not on it.
				var wait := queue_point(world, r, u)
				if UnitControl.go_to(world, u, wait, 1.0, dt):
					u.moving = false
				return
			if u.pos.distance_to(dock) <= 1.4 or (UnitControl.go_to(world, u, dock, 0.8, dt) and u.pos.distance_to(dock) <= 2.5):
				if free:
					r.unloader = u.id
					u.h_state = SimUnit.H_UNLOAD
					u.moving = false
				else:
					u.moving = false # queue at the dock
		SimUnit.H_UNLOAD:
			var r := world.get_entity(u.h_refinery) as SimBuilding
			if r == null or u.cargo <= 0.0:
				if r != null and r.unloader == u.id:
					r.unloader = -1
				u.cargo = 0.0
				u.h_state = SimUnit.H_SEEK
				return
			var eff := maxf(r.efficiency(), 0.25) # unloading works slowly even unpowered
			var rate: float = Defs.UNLOAD_RATE[u.cargo_type] * eff * (1.25 if army.has_tech("metallurgy") else 1.0)
			var amount := minf(rate * dt, u.cargo)
			u.cargo -= amount
			army.res[u.cargo_type] += amount
			if u.cargo_type == "ore":
				army.stats.ore_mined += amount
			else:
				army.stats.rare_mined += amount
			r.operating = true
			if u.cargo <= 0.001:
				u.cargo = 0.0
				r.unloader = -1
				u.h_state = SimUnit.H_SEEK
		SimUnit.H_WAIT:
			u.moving = false
			u.h_wait -= dt
			if u.h_wait <= 0.0:
				u.h_state = SimUnit.H_SEEK


static func capacity(army: Army, u: SimUnit) -> float:
	var c := u.capacity()
	if army.has_tech("metallurgy"):
		c *= 1.25
	return c


static func wants_rare(world: SimWorld, army: Army) -> bool:
	return army.res.rare < 300.0


const RARE_VALUE := 5.2   ## ore-equivalent value of a unit of rare earths (rates 26:5)


## The deposit this harvester should work next, or null to wait. An assigned
## harvester only ever gets its assigned deposit (null while it is avoiding
## danger there): it is never silently moved elsewhere.
static func choose_deposit(world: SimWorld, u: SimUnit) -> Deposit:
	var army: Army = world.armies[u.army]
	if u.h_manual_deposit >= 0:
		var md: Deposit = world.map.deposits[u.h_manual_deposit]
		if md.is_known(u.army) and world.time >= float(u.h_avoid.get(md.id, 0.0)):
			return md
		return null
	var counts := _workers(world, u)
	var rare := wants_rare(world, army)
	var cands: Array = []
	for d in world.map.deposits:
		if not d.is_known(u.army):
			continue
		if world.time < float(u.h_avoid.get(d.id, 0.0)):
			continue
		var s := u.pos.distance_to(d.center)
		if d.type == "rare":
			s *= 0.5 if rare else 1.5
		# Spread out a little once a deposit is busy (no hard limit).
		s += Defs.HARVEST_CROWD_PENALTY * maxi(0, counts.get(d.id, 0) - slot_count(d) / 2)
		cands.append([s, d])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	for c in cands:
		if reachable(world, u, c[1]):
			return c[1]
	return null


## Harvesters (other than u) working or heading to each deposit.
static func _workers(world: SimWorld, u: SimUnit) -> Dictionary:
	var counts := {}
	for o in world.units:
		if o.alive and o.army == u.army and o.is_harvester() and o != u and o.h_deposit >= 0 \
				and (o.h_state == SimUnit.H_TO_DEPOSIT or o.h_state == SimUnit.H_HARVEST):
			counts[o.h_deposit] = counts.get(o.h_deposit, 0) + 1
	return counts


## Ground reachability of a deposit, cached per area for a minute (A* is costly).
static func reachable(world: SimWorld, u: SimUnit, d: Deposit) -> bool:
	var wid := world.get_instance_id()
	if not _reach_cache.has(wid):
		_reach_cache.clear()   # one world at a time
		_reach_cache[wid] = {}
	var cache: Dictionary = _reach_cache[wid]
	var key := "%d:%d:%d:%d" % [d.id, u.move_class, int(u.pos.x) / 16, int(u.pos.y) / 16]
	var hit: Array = cache.get(key, [])
	if not hit.is_empty() and world.time - float(hit[1]) < REACH_CACHE_TIME:
		return hit[0]
	var t := world.nav.nearest_open(u.move_class, Vector2i(int(d.center.x), int(d.center.y)), int(d.radius) + 2)
	var ok := t.x >= 0 and world.nav.reachable(u.move_class, u.pos, Vector2(t.x + 0.5, t.y + 0.5))
	cache[key] = [ok, world.time]
	return ok


## Extraction slots spread evenly over the pit (a sunflower spiral). More slots
## for larger deposits; harvesters beyond the slot count share the least-used.
static func slot_count(d: Deposit) -> int:
	return clampi(int(PI * d.radius * d.radius / 3.0), 4, 24)


static func slot_pos(d: Deposit, i: int) -> Vector2:
	var n := slot_count(d)
	var r := maxf(0.5, d.radius - 0.7) * sqrt((i + 0.5) / n)
	return d.center + Vector2.from_angle(i * 2.39996 + d.id) * r


static func _spot(world: SimWorld, u: SimUnit, d: Deposit) -> Vector2:
	var used := {}
	for o in world.units:
		if o.alive and o != u and o.army == u.army and o.is_harvester() and o.h_deposit == d.id and o.h_slot >= 0 \
				and (o.h_state == SimUnit.H_TO_DEPOSIT or o.h_state == SimUnit.H_HARVEST):
			used[o.h_slot] = used.get(o.h_slot, 0) + 1
	var best := -1
	var bs := INF
	for i in slot_count(d):
		var p := slot_pos(d, i)
		if not world.nav.is_open(u.move_class, int(p.x), int(p.y)):
			continue
		var s: float = used.get(i, 0) * 1000.0 + u.pos.distance_to(p)
		if s < bs:
			bs = s
			best = i
	u.h_slot = best
	return slot_pos(d, best) if best >= 0 else d.center


## Where a harvester waits while the refinery dock is busy: beside the dock,
## away from the building, spread by unit id.
static func queue_point(world: SimWorld, r: SimBuilding, u: SimUnit) -> Vector2:
	var dock := dock_point(world, r)
	var out := (dock - r.pos).normalized()
	if out == Vector2.ZERO:
		out = Vector2.DOWN
	var side := out.orthogonal()
	var k := (u.id % 4) - 1.5
	var p := dock + out * 3.0 + side * k * 1.8
	if world.nav.is_open(u.move_class, int(p.x), int(p.y)):
		return p
	var t := world.nav.nearest_open(u.move_class, Vector2i(int(p.x), int(p.y)), 4)
	return Vector2(t.x + 0.5, t.y + 0.5) if t.x >= 0 else dock


static func _refinery(world: SimWorld, u: SimUnit) -> SimBuilding:
	var best: SimBuilding = null
	var bd := 1e9
	for b in world.buildings:
		if b.alive and b.army == u.army and b.type == "refinery" and b.built:
			var d: float = b.pos.distance_to(u.pos)
			if b.unloader != -1 and b.unloader != u.id:
				d += 12.0 # busy: prefer a free refinery nearby
			d += 6.0 * _queued(world, b, u)
			if d < bd:
				bd = d
				best = b
	return best


static func dock_point(world: SimWorld, r: SimBuilding) -> Vector2:
	return Production.exit_point(world, r, Defs.MOVE_TRACKED)


## Harvesters (other than u) on their way to unload at refinery r.
static func _queued(world: SimWorld, r: SimBuilding, u: SimUnit) -> int:
	var n := 0
	for o in world.units:
		if o.alive and o != u and o.army == u.army and o.is_harvester() and o.h_refinery == r.id \
				and (o.h_state == SimUnit.H_TO_REFINERY or o.h_state == SimUnit.H_UNLOAD):
			n += 1
	return n
