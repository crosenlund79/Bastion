class_name PowerGrid
extends RefCounted
## Power generation, consumption and physical distribution for one army.
##
## Everything inside the industrial heartland (Defs.HEARTLAND_RADIUS around
## the Industrial Command) is on the base grid. Beyond it, power travels only
## along chains of pylons (each link <= Defs.PYLON_LINK tiles) to defence
## nodes; defences within a connected node's zone draw from it. Destroying a
## pylon cuts everything downstream. Generation is shared: defences are
## supplied first, then industry (brownout when demand exceeds supply).


static func update(world: SimWorld, army: Army) -> void:
	var hq := world.hq(army.index)
	var mine: Array = []
	for b in world.buildings:
		if b.alive and b.army == army.index:
			mine.append(b)
			b.connected = false
	army.power_links.clear()
	if hq == null:
		for b in mine:
			b.power_eff = 0.0
		army.power_gen = 0.0
		army.power_use = 0.0
		return
	var c := hq.pos
	var r := Defs.HEARTLAND_RADIUS
	# 1. Heartland buildings; collect pylons and nodes.
	var grid_points: Array = []       # built pylons and nodes
	for b in mine:
		if b.pos.distance_to(c) <= r:
			b.connected = true
		if b.built and (b.type == "pylon" or b.type == "node"):
			grid_points.append(b)
	# 2. Flood along links from connected grid points.
	var frontier: Array = []
	for g in grid_points:
		if g.connected:
			frontier.append(g)
	# Pylons just outside the heartland link to its edge.
	for g in grid_points:
		if not g.connected and g.pos.distance_to(c) <= r + Defs.PYLON_LINK:
			g.connected = true
			frontier.append(g)
			var edge: Vector2 = c + (g.pos - c).normalized() * r
			army.power_links.append([edge, g.pos])
	while not frontier.is_empty():
		var g: SimBuilding = frontier.pop_back()
		for o in grid_points:
			if o == g or o.connected:
				continue
			if g.type == "node" and o.type == "node":
				continue
			if g.pos.distance_to(o.pos) <= Defs.PYLON_LINK:
				o.connected = true
				frontier.append(o)
	for i in grid_points.size():
		var g: SimBuilding = grid_points[i]
		if not g.connected:
			continue
		for j in range(i + 1, grid_points.size()):
			var o: SimBuilding = grid_points[j]
			if o.connected and not (g.type == "node" and o.type == "node") and g.pos.distance_to(o.pos) <= Defs.PYLON_LINK:
				army.power_links.append([g.pos, o.pos])
	# 3. Defences in connected node zones.
	var nodes: Array = []
	for g in grid_points:
		if g.type == "node" and g.connected:
			nodes.append(g)
	for b in mine:
		if b.connected or not b.is_defence():
			continue
		for n in nodes:
			if b.pos.distance_to(n.pos) <= Defs.NODE_ZONE_RADIUS:
				b.connected = true
				break
	# 4. Balance.
	var gen := 0.0
	var def_demand := 0.0
	var ind_demand := 0.0
	for b in mine:
		if not b.built or not b.connected:
			continue
		var p := float(b.def.power)
		if p > 0.0:
			var staff: float = 1.0 if b.type == "hq" else (0.4 + 0.6 * b.staff_eff())
			gen += p * staff * (1.0 + b.xp_bonus())
		elif p < 0.0:
			if b.is_defence():
				def_demand += -p
			else:
				ind_demand += -p
	var def_eff := 1.0 if def_demand <= 0.0 else clampf(gen / def_demand, 0.0, 1.0)
	var rem := maxf(0.0, gen - def_demand)
	var ind_eff := 1.0 if ind_demand <= 0.0 else clampf(rem / ind_demand, 0.0, 1.0)
	for b in mine:
		if not b.consumes_power():
			b.power_eff = 1.0 if b.connected else 0.0
			continue
		if not b.connected or not b.built:
			b.power_eff = 0.0
		else:
			b.power_eff = def_eff if b.is_defence() else ind_eff
		# Connection changes of remote nodes are reported to their owner.
		if b.type == "node" and b.built:
			var was: bool = b.get_meta("was_connected", true)
			if was and not b.connected:
				world.notify(army.index, "Defence Node lost its power connection", b.pos, "power")
			elif not was and b.connected:
				world.notify(army.index, "Defence Node power restored", b.pos, "info")
			b.set_meta("was_connected", b.connected)
	army.power_gen = gen
	army.power_use = def_demand + ind_demand
	army.power_def_eff = def_eff
	army.power_ind_eff = ind_eff


## Would a structure at p be connected (for placement hints)?
static func would_connect(world: SimWorld, army_i: int, type: String, p: Vector2) -> bool:
	if world.in_heartland(army_i, p):
		return true
	var c := world.heartland_center(army_i)
	for b in world.army_buildings(army_i):
		if type == "pylon" or type == "node":
			if (b.type == "pylon" or (b.type == "node" and type == "pylon")) and b.connected and b.pos.distance_to(p) <= Defs.PYLON_LINK:
				return true
		elif b.type == "node" and b.connected and b.pos.distance_to(p) <= Defs.NODE_ZONE_RADIUS:
			return true
	if type == "pylon" and p.distance_to(c) <= Defs.HEARTLAND_RADIUS + Defs.PYLON_LINK:
		return true
	return false
