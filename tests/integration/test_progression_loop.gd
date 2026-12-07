extends GutTest
## The slice's core loop played through Commands with real units:
## Survey -> Discover -> Secure -> Fortify -> Harvest -> Research -> Manufacture.
## The base is set up instantly; everything after that is simulated.

var w: SimWorld
var a: Army
var log: Array = []


func _run_until(cond: Callable, max_s: float) -> float:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return t
		w.tick()
		t += Defs.TICK
	return -1.0


## A legal spot the constructors can drive up to (sites on mesas may not be).
func _reachable_spot(type: String, near: Vector2, unit_id: int) -> Vector2i:
	var u := w.get_entity(unit_id) as SimUnit
	for r in 8:
		for k in 16:
			var p := near + Vector2(cos(k * TAU / 16), sin(k * TAU / 16)) * r
			var t := Vector2i(p)
			if Commands.can_place(w, 0, type, t) == "" and w.nav.reachable(u.move_class, u.pos, Vector2(t) + Vector2(-0.5, 0.5)):
				return t
	return SimFixture.spot(w, 0, type, near)


func test_survey_to_manufacture() -> void:
	w = SimFixture.world(1)
	a = w.armies[0]
	a.res.ore = 30000.0
	a.techs["aviation"] = true
	var hc := w.hq(0).pos
	for i in 2:
		SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -10) + Vector2(i * 6, 0))
	var refinery := SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var factory := SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 18))
	SimFixture.build_near(w, 0, "research", hc + Vector2(-12, 0))
	var airfield := SimFixture.build_near(w, 0, "airfield", hc + Vector2(0, -14))
	assert_not_null(refinery)
	assert_not_null(airfield)
	# The nearest hidden (rare-earth) deposit outside enemy territory.
	var rare: Deposit = null
	for d in w.map.deposits:
		if d.hidden and (rare == null or d.center.distance_to(hc) < rare.center.distance_to(hc)):
			rare = d
	# 1. SURVEY: build a survey aircraft and survey the area of interest.
	assert_true(Commands.issue(w, 0, {"type": "produce", "building": airfield.id, "unit": "survey"}))
	assert_gt(_run_until(func(): return not w.army_units(0, "survey").is_empty(), 60.0), 0.0, "survey aircraft built")
	var plane: SimUnit = w.army_units(0, "survey")[0]
	Commands.issue(w, 0, {"type": "survey", "units": [plane.id], "pos": rare.center})
	# 2. DISCOVER
	var t_disc := _run_until(func(): return rare.is_known(0), 240.0)
	assert_gt(t_disc, 0.0, "rare earths discovered")
	gut.p("discovered rare earths after %.0f s of surveying" % t_disc)
	# 3. SECURE: constructors run a pylon line and raise a Defence Node.
	a.fog.reveal_all() # (the route was flown over; keep the test independent of flight path)
	var cons: Array = w.army_units(0, "constructor").map(func(u): return u.id)
	var dir := (rare.center - hc).normalized()
	var node_t := SimFixture.spot(w, 0, "node", rare.center - dir * (rare.radius + 5.0))
	assert_gte(node_t.x, 0)
	var node_pos := Vector2(node_t) + Vector2(1.5, 1.5)
	var d0 := Defs.HEARTLAND_RADIUS + 6.0
	var queue := false
	while d0 < hc.distance_to(node_pos) - 5.0:
		var pt := _reachable_spot("pylon", hc + (node_pos - hc).normalized() * d0, cons[0])
		assert_true(Commands.issue(w, 0, {"type": "build", "units": cons, "building": "pylon", "tile": pt, "queue": queue}))
		queue = true
		d0 += 7.5
	var why_node := Commands.can_place(w, 0, "node", node_t)
	assert_eq(why_node, "", "node placement")
	assert_true(Commands.issue(w, 0, {"type": "build", "units": cons, "building": "node", "tile": node_t, "queue": true}))
	var node := w.building_at(node_t.x, node_t.y)
	assert_not_null(node)
	if node == null:
		return
	var nid := node.id
	var ok_node := _run_until(func():
		if not node.alive:
			return true
		return node.built and node.connected, 400.0)
	if not node.connected:
		for b in w.army_buildings(0, "pylon", false):
			gut.p(" pylon %s built %s connected %s" % [b.tile, b.built, b.connected])
		gut.p(" node %s built %s" % [node.tile, node.built])
	if not node.alive:
		gut.p("node destroyed at t=%.0f by %s hp=%f" % [w.time, str(node.last_attacker), node.hp])
	assert_true(node.alive and node.built and node.connected, "node built and powered via pylons (%.0f)" % ok_node)
	if not node.alive:
		return
	# 4. FORTIFY
	var gun_t := SimFixture.spot(w, 0, "gun", node.pos + dir * 4.0)
	assert_true(Commands.issue(w, 0, {"type": "build", "units": cons, "building": "gun", "tile": gun_t}))
	var gun := w.building_at(gun_t.x, gun_t.y)
	assert_gt(_run_until(func(): return gun.built and gun.power_eff > 0.0, 200.0), 0.0, "gun emplacement powered at the outpost")
	# 5. HARVEST rare earths
	var h: SimUnit = w.army_units(0, "harvester")[0]
	assert_true(Commands.issue(w, 0, {"type": "harvest", "units": [h.id], "deposit": rare.id}))
	assert_gt(_run_until(func(): return a.res.rare >= 60.0, 600.0), 0.0, "rare earths delivered")
	# 6. RESEARCH using rare earths
	assert_true(Commands.issue(w, 0, {"type": "research", "tech": "composite_armour"}))
	assert_gt(_run_until(func(): return a.has_tech("composite_armour"), 200.0), 0.0, "composite armour researched")
	# 7. MANUFACTURE an advanced unit
	assert_gt(_run_until(func(): return a.res.rare >= 25.0, 300.0), -0.5)
	assert_true(Commands.issue(w, 0, {"type": "produce", "building": factory.id, "unit": "heavy_tank"}))
	assert_gt(_run_until(func(): return not w.army_units(0, "heavy_tank").is_empty(), 120.0), 0.0, "heavy tank manufactured")
	gut.p("loop complete at t=%.0f s; rare mined %d" % [w.time, int(a.stats.rare_mined)])
