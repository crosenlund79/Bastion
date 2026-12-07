class_name Personnel
extends RefCounted
## Lightweight personnel: a reserve pool, crews assigned to staffed
## structures, passive experience from operation, casualties under attack,
## automatic replenishment from reserves. Experience belongs to the people:
## it is lost when they die and kept when survivors return to the reserve.


## Once per second per army.
static func update(world: SimWorld, army: Army, dt: float) -> void:
	var hq := world.hq(army.index)
	# Recruitment while the Industrial Command stands and below the cap.
	if hq != null:
		army.recruit_t += dt
		if army.recruit_t >= Defs.RECRUIT_INTERVAL:
			army.recruit_t = 0.0
			if army.reserves.size() + world.crew_count(army.index) < Defs.PERSONNEL_CAP:
				army.reserves.append(0.0)
	fill_vacancies(world, army)
	# Passive experience.
	for b in world.buildings:
		if not b.alive or b.army != army.index or not b.built or b.crew.is_empty():
			continue
		var rate := 0.0
		if b.operating:
			rate = 1.0
		elif b.has_weapons() and b.power_eff > 0.0:
			rate = 0.3 # on watch
		elif b.type == "hq" or (b.type == "power_plant" and b.connected) or (b.type == "radar" and b.power_eff > 0.0) or (b.type == "node" and b.connected):
			rate = 1.0
		if world.time - b.fire_active_t < 3.0:
			rate = 1.0
		if rate > 0.0:
			for i in b.crew.size():
				b.crew[i] += rate * dt
		b.operating = false


## Assign reserves (most experienced first) to vacancies.
static func fill_vacancies(world: SimWorld, army: Army) -> void:
	if army.reserves.is_empty():
		return
	# Priority: Industrial Command, defences, then the rest (construction order).
	var order: Array = []
	for b in world.buildings:
		if b.alive and b.army == army.index and b.built and b.crew.size() < b.staff_required():
			order.append(b)
	order.sort_custom(func(a, b): return _prio(a) < _prio(b))
	for b in order:
		while b.crew.size() < b.staff_required() and not army.reserves.is_empty():
			var best := 0
			for i in army.reserves.size():
				if army.reserves[i] > army.reserves[best]:
					best = i
			b.crew.append(army.reserves[best])
			army.reserves.remove_at(best)


static func _prio(b: SimBuilding) -> int:
	if b.type == "hq":
		return 0
	if b.is_defence():
		return 1
	if b.type == "power_plant":
		return 2
	return 3


## People killed when a structure takes `amount` damage.
static func casualties(world: SimWorld, b: SimBuilding, amount: float) -> void:
	if b.crew.is_empty():
		return
	var expected := b.crew.size() * amount / b.max_hp * 1.3
	var n := int(expected)
	if world.rng.randf() < expected - n:
		n += 1
	for i in mini(n, b.crew.size()):
		var k := world.rng.randi_range(0, b.crew.size() - 1)
		_lose(world, b.army, b.crew[k])
		b.crew.remove_at(k)
	if n > 0:
		world.emit("casualties", {"id": b.id, "n": n, "army": b.army})


## A destroyed structure: half the remaining crew is lost, survivors return.
static func building_lost(world: SimWorld, b: SimBuilding) -> void:
	var army: Army = world.armies[b.army]
	for x in b.crew:
		if world.rng.randf() < 0.5:
			_lose(world, b.army, x)
		else:
			army.reserves.append(x)
	b.crew.clear()


static func _lose(world: SimWorld, army_i: int, xp: float) -> void:
	var army: Army = world.armies[army_i]
	army.stats.personnel_lost += 1
	army.stats.xp_lost += xp
