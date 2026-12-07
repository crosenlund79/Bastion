class_name Harvesting
extends RefCounted
## Autonomous Dune-style harvesting: find a known deposit, extract, carry the
## load to the nearest refinery, unload, repeat. Harvesters prefer rich, near,
## uncrowded deposits, favour rare earths when the army is short of them, and
## withdraw from a deposit for a while after being attacked there.

const AVOID_TIME := 45.0


static func update(world: SimWorld, u: SimUnit, dt: float) -> void:
	var army: Army = world.armies[u.army]
	# Under fire away from base: unload and avoid this deposit for a while.
	if world.time - u.last_hit_time < 0.15 and (u.h_state == SimUnit.H_HARVEST or u.h_state == SimUnit.H_TO_DEPOSIT):
		if u.h_deposit >= 0:
			u.h_avoid[u.h_deposit] = world.time + AVOID_TIME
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
			if u.pos.distance_to(dock) <= 1.4 or (UnitControl.go_to(world, u, dock, 0.8, dt) and u.pos.distance_to(dock) <= 2.5):
				if r.unloader == -1 or r.unloader == u.id or world.get_entity(r.unloader) == null:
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


static func choose_deposit(world: SimWorld, u: SimUnit) -> Deposit:
	var army: Army = world.armies[u.army]
	if u.h_manual_deposit >= 0:
		var md: Deposit = world.map.deposits[u.h_manual_deposit]
		if md.is_known(u.army) and world.time >= float(u.h_avoid.get(md.id, 0.0)):
			return md
	var counts := {}
	for o in world.units:
		if o.alive and o.army == u.army and o.is_harvester() and o != u and o.h_deposit >= 0 and o.h_state != SimUnit.H_SEEK:
			counts[o.h_deposit] = counts.get(o.h_deposit, 0) + 1
	var rare := wants_rare(world, army)
	var best: Deposit = null
	var bs := -1.0
	for d in world.map.deposits:
		if not d.is_known(u.army):
			continue
		if world.time < float(u.h_avoid.get(d.id, 0.0)):
			continue
		var dist := u.pos.distance_to(d.center)
		var s: float = d.rate() / (dist + 25.0)
		if d.type == "rare":
			# Value parity: one load of rare earths is worth far more ore.
			s *= RARE_VALUE * (2.0 if rare else 0.6)
		s /= 1.0 + 0.6 * counts.get(d.id, 0)
		if s > bs:
			bs = s
			best = d
	return best


static func _spot(world: SimWorld, u: SimUnit, d: Deposit) -> Vector2:
	for i in 8:
		var a := world.rng.randf() * TAU
		var r := sqrt(world.rng.randf()) * maxf(0.5, d.radius - 0.8)
		var p := d.center + Vector2(cos(a), sin(a)) * r
		if world.nav.is_open(u.move_class, int(p.x), int(p.y)):
			return p
	return d.center


static func _refinery(world: SimWorld, u: SimUnit) -> SimBuilding:
	var best: SimBuilding = null
	var bd := 1e9
	for b in world.buildings:
		if b.alive and b.army == u.army and b.type == "refinery" and b.built:
			var d: float = b.pos.distance_to(u.pos)
			if b.unloader != -1 and b.unloader != u.id:
				d += 12.0 # busy: prefer a free refinery nearby
			if d < bd:
				bd = d
				best = b
	return best


static func dock_point(world: SimWorld, r: SimBuilding) -> Vector2:
	return Production.exit_point(world, r, Defs.MOVE_TRACKED)
