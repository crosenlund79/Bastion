extends GutTest
## Operation 002 #010 / #011: paving blueprints laid by constructors, the
## movement bonus, placement shapes, save/load, and constructor Auto Assist.

var w: SimWorld
var a: Army


func before_each() -> void:
	w = SimFixture.world()
	a = w.armies[0]
	a.res.ore = 20000.0
	SimFixture.run(w, 1.0) # fog: explore around the base


func _area_near(d: float, half: int) -> Array:
	var c := SimFixture.toward_centre(w, 0, d)
	var t := Vector2i(int(c.x), int(c.y))
	return Paving.rect_tiles(t - Vector2i(half, half), t + Vector2i(half, half))


func test_blueprint_skips_structures_deposits_and_unexplored_ground() -> void:
	var hq := w.hq(0)
	var tiles := Paving.rect_tiles(hq.tile - Vector2i(2, 2), hq.tile + hq.size + Vector2i(1, 1))
	var ok := Paving.valid_tiles(w, 0, tiles)
	assert_gt(ok.size(), 0)
	for t in ok:
		assert_false(hq.contains_tile(t.x, t.y), "no paving under the Industrial Command")
	var far := Vector2i(w.map.w - 10, w.map.h - 10)
	assert_eq(Paving.why_not(w, 0, far), "Unexplored")
	for d in w.map.deposits:
		var dt := Vector2i(int(d.center.x), int(d.center.y))
		if a.fog.is_explored(d.center):
			assert_eq(Paving.why_not(w, 0, dt), "Mineral deposit")
			break


func test_constructors_pave_a_committed_area_and_vehicles_go_faster() -> void:
	var tiles := Paving.valid_tiles(w, 0, _area_near(10, 3))
	var n := tiles.size()
	assert_gt(n, 20)
	var ids: Array = w.army_units(0, "constructor").map(func(u): return u.id)
	var ore: float = a.res.ore
	assert_true(Commands.issue(w, 0, {"type": "pave", "units": ids, "tiles": tiles}))
	assert_eq(w.pave_jobs.size(), 1)
	SimFixture.run(w, n * Defs.PAVE_TIME / ids.size() + 40.0)
	assert_eq(w.pave_jobs.size(), 0, "job complete")
	var paved := 0
	for t in tiles:
		if w.paved[w.map.idx(t.x, t.y)] == 1:
			paved += 1
	assert_eq(paved, n, "every planned tile paved")
	assert_almost_eq(ore - a.res.ore, float(Defs.PAVE_COST.ore) * n, float(Defs.PAVE_COST.ore) * 2.0, "cost per tile")
	var t0: Vector2i = tiles[0]
	assert_almost_eq(w.map.speed_mult(Defs.MOVE_TRACKED, t0.x, t0.y), Defs.PAVE_SPEED_MULT, 0.01, "movement bonus")
	assert_almost_eq(w.map.speed_mult(Defs.MOVE_WHEELED, t0.x, t0.y), Defs.PAVE_SPEED_MULT, 0.01)


func test_paving_stalls_without_materials() -> void:
	a.res.ore = 0.0
	var ids: Array = w.army_units(0, "constructor").map(func(u): return u.id)
	Commands.issue(w, 0, {"type": "pave", "units": ids, "tiles": Paving.valid_tiles(w, 0, _area_near(10, 1))})
	SimFixture.run(w, 20.0)
	var count := 0
	for v in w.paved:
		count += 1 if v != 0 else 0
	assert_eq(count, 0, "nothing laid without ore")


func test_shapes() -> void:
	var road := Paving.corridor_tiles([Vector2i(10, 10), Vector2i(20, 10)], 3)
	assert_eq(road.size(), 33, "11 long x 3 wide")
	var square := [Vector2i(10, 10), Vector2i(16, 10), Vector2i(16, 16), Vector2i(10, 16), Vector2i(10, 10)]
	assert_true(Paving.is_closed(square))
	assert_false(Paving.is_closed([Vector2i(0, 0), Vector2i(5, 0), Vector2i(5, 5)]))
	var outline := Paving.outline_tiles(square.slice(0, 4))
	var fill := Paving.fill_tiles(square.slice(0, 4))
	assert_eq(outline.size(), 24, "perimeter of a 7x7 square")
	assert_eq(fill.size(), 49, "fill includes the interior")
	assert_eq(Paving.rect_tiles(Vector2i(3, 3), Vector2i(1, 1)).size(), 9)


func test_paving_survives_save_and_load() -> void:
	var tiles := Paving.valid_tiles(w, 0, _area_near(10, 2))
	var done: Array = tiles.slice(0, 5)
	for t in done:
		Paving.pave_tile(w, 0, t)
	Paving.commit(w, 0, tiles.slice(5))
	var back := SaveGame.restore(SaveGame.snapshot(w, [], 1))
	var w2: SimWorld = back.world
	var t0: Vector2i = done[0]
	assert_eq(w2.paved[w2.map.idx(t0.x, t0.y)], 1)
	assert_almost_eq(w2.map.speed_mult(Defs.MOVE_TRACKED, t0.x, t0.y), Defs.PAVE_SPEED_MULT, 0.01)
	assert_eq(w2.pave_jobs.size(), 1)
	assert_eq((w2.pave_jobs[0].tiles as Array).size(), tiles.size() - 5)


func test_old_saves_without_paving_still_load() -> void:
	var data := SaveGame.snapshot(w, [], 1)
	data.world.erase("paved")
	data.world.erase("pave_jobs")
	var back := SaveGame.restore(data)
	assert_false(back.is_empty())
	assert_eq(back.world.pave_jobs.size(), 0)


# --- Auto Assist (#011) ----------------------------------------------------------------

func _site(type: String, d: float) -> SimBuilding:
	var t := SimFixture.spot(w, 0, type, SimFixture.toward_centre(w, 0, d))
	return w.place_building(0, type, t, false)


func test_idle_constructor_auto_assists_committed_construction() -> void:
	var site := _site("power_plant", 12)
	var c: SimUnit = w.army_units(0, "constructor")[0]
	SimFixture.run(w, 2.0)
	assert_eq(c.current_order().get("t", ""), "build")
	assert_true(c.current_order().get("auto", false))
	SimFixture.run(w, float(Defs.BUILDINGS.power_plant.time) + 20.0)
	assert_true(site.built, "auto-assisted site completes")


func test_auto_assist_off_or_low_reserve_means_no_automatic_work() -> void:
	var cs: Array = w.army_units(0, "constructor")
	Commands.issue(w, 0, {"type": "auto_assist", "units": [cs[0].id], "on": false})
	a.res.ore = float(Defs.AUTO_ASSIST_RESERVE.ore) - 1.0
	_site("power_plant", 12)
	SimFixture.run(w, 2.0)
	assert_true(cs[0].orders.is_empty(), "auto assist off")
	assert_true(cs[1].orders.is_empty(), "below the reserve")


func test_manual_orders_replace_automatic_work() -> void:
	_site("power_plant", 12)
	var c: SimUnit = w.army_units(0, "constructor")[0]
	SimFixture.run(w, 2.0)
	assert_true(c.current_order().get("auto", false))
	Commands.issue(w, 0, {"type": "move", "units": [c.id], "pos": c.pos + Vector2(4, 0), "queue": true})
	assert_eq(c.current_order().get("t", ""), "move", "manual order first even when queued")
	assert_eq(c.orders.size(), 1)


func test_construction_takes_priority_over_factory_assistance() -> void:
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -9))
	var f := SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 13))
	Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "light_tank", "count": 5})
	var c: SimUnit = w.army_units(0, "constructor")[0]
	SimFixture.run(w, 2.0)
	assert_eq(c.current_order().get("t", ""), "assist", "helps the producing factory")
	_site("refinery", 16)
	SimFixture.run(w, 3.0)
	assert_eq(c.current_order().get("t", ""), "build", "switches to committed construction")


func test_auto_assist_joins_paving_blueprints() -> void:
	var tiles := Paving.valid_tiles(w, 0, _area_near(10, 3))
	Commands.issue(w, 0, {"type": "pave", "units": [], "tiles": tiles})
	SimFixture.run(w, 2.0)
	var on := 0
	for c in w.army_units(0, "constructor"):
		if c.current_order().get("t", "") == "pave":
			on += 1
	assert_eq(on, 2, "both idle constructors help the blueprint")


func test_unreachable_site_is_skipped_quietly_not_retried() -> void:
	# Regression (Operation 002 performance check): an automatic order to a site
	# out of reach used to notify the player and be re-picked every second,
	# repeating an expensive path search.
	var site := _site("power_plant", 12)
	var c: SimUnit = w.army_units(0, "constructor")[0]
	w.record_events = true
	w.drain_events()
	var o := {"t": "build", "site": site.id, "auto": true}
	c.orders = [o]
	UnitControl._unreachable(w, c, o, site, "unreachable")
	assert_true(c.orders.is_empty())
	assert_eq(SimFixture.count_events(w, "notify"), 0, "automatic work fails quietly")
	assert_false(AutoAssist.find_work(w, c) and c.current_order().get("site", -1) == site.id, "the site is skipped for a while")
	c.orders.clear()
	w.time += AutoAssist.AVOID_TIME + 1.0
	assert_true(AutoAssist.find_work(w, c))
	assert_eq(c.current_order().get("site", -1), site.id, "and tried again later")
	var manual := {"t": "build", "site": site.id}
	c.orders = [manual]
	UnitControl._unreachable(w, c, manual, site, "unreachable")
	assert_eq(SimFixture.count_events(w, "notify"), 1, "the player hears about their own orders")
