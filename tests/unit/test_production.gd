extends GutTest
## Manufacturing: queues, progressive costs, knowledge and material checks.

var w: SimWorld
var a: Army
var f: SimBuilding


func before_each() -> void:
	w = SimFixture.world()
	a = w.armies[0]
	a.res.ore = 20000.0
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -8))
	f = SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 13))
	# Starting constructors would auto-assist the factory (Operation 002 #011).
	for c in w.army_units(0, "constructor"):
		c.auto_assist = false


func test_light_tank_produced_and_paid_for() -> void:
	var n := w.army_units(0, "light_tank").size()
	var ore: float = a.res.ore
	assert_true(Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "light_tank"}))
	SimFixture.run(w, Defs.UNITS.light_tank.time + 2.0)
	assert_eq(w.army_units(0, "light_tank").size(), n + 1)
	assert_almost_eq(ore - a.res.ore, float(Defs.UNITS.light_tank.cost.ore), 2.0)


func test_knowledge_required_to_queue() -> void:
	assert_false(Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "heavy_tank"}))
	a.techs["composite_armour"] = true
	assert_true(Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "heavy_tank"}))


func test_materials_required_to_progress() -> void:
	a.techs["composite_armour"] = true
	a.res.rare = 0.0
	Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "heavy_tank"})
	SimFixture.run(w, 3.0)
	assert_eq(f.stalled, "Insufficient rare earths")
	a.res.rare = 100.0
	SimFixture.run(w, Defs.UNITS.heavy_tank.time + 2.0)
	assert_eq(w.army_units(0, "heavy_tank").size(), 1)


func test_rally_repeat_and_cancel() -> void:
	var rp := f.pos + Vector2(0, -10)
	Commands.issue(w, 0, {"type": "rally", "building": f.id, "pos": rp})
	Commands.issue(w, 0, {"type": "repeat", "building": f.id, "on": true})
	Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "light_tank"})
	SimFixture.run(w, Defs.UNITS.light_tank.time + 1.0)
	assert_eq(f.queue.size(), 1, "repeat re-queues")
	var u: SimUnit = w.army_units(0, "light_tank")[0]
	assert_eq(u.current_order().get("t", ""), "move")
	assert_true(Commands.issue(w, 0, {"type": "cancel_produce", "building": f.id, "index": 0}))
	assert_true(f.queue.is_empty())


func test_cannot_order_enemy_factory() -> void:
	assert_false(Commands.issue(w, 1, {"type": "produce", "building": f.id, "unit": "light_tank"}))


# --- Factory assistance (Operation 002 #002) ------------------------------------

func _assisters(n: int) -> Array:
	var ids: Array = []
	for i in n:
		var c := w.spawn_unit(0, "constructor", Production.exit_point(w, f, Defs.MOVE_WHEELED) + Vector2(i * 0.6 - 1.0, 0.5))
		ids.append(c.id)
	if n > 0:
		assert_true(Commands.issue(w, 0, {"type": "assist", "units": ids, "target": f.id}))
	SimFixture.run(w, 12.0) # walk into reach
	return ids


func _progress_after(seconds: float) -> float:
	Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "light_tank"})
	SimFixture.run(w, seconds)
	return f.prod_progress


func test_assist_speeds_production_and_each_constructor_adds_more() -> void:
	var t := float(Defs.UNITS.light_tank.time) * 0.25
	var base := _progress_after(t)
	before_each()
	_assisters(1)
	var one := _progress_after(t)
	before_each()
	_assisters(3)
	var three := _progress_after(t)
	assert_gt(base, 0.0)
	assert_almost_eq(one / base, Production.speed_mult(1), 0.08, "one assister")
	assert_almost_eq(three / base, Production.speed_mult(3), 0.12, "three assisters")
	assert_eq(f.assist_n, 3)


func test_assisted_unit_costs_the_same() -> void:
	_assisters(3)
	var ore: float = a.res.ore
	Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "light_tank"})
	SimFixture.run(w, float(Defs.UNITS.light_tank.time) / Production.speed_mult(3) + 2.0)
	assert_eq(w.army_units(0, "light_tank").size(), 1, "built faster than unassisted time")
	assert_almost_eq(ore - a.res.ore, float(Defs.UNITS.light_tank.cost.ore), 2.0)


func test_assistance_stops_when_factory_idle_or_stalled() -> void:
	var ids := _assisters(2)
	var c := w.get_entity(ids[0]) as SimUnit
	SimFixture.run(w, 1.0)
	assert_eq(f.assist_n, 0, "idle factory: no assistance")
	assert_eq(c.work_id, -1)
	assert_eq(c.current_order().get("t", ""), "assist", "constructor stands by")
	Commands.issue(w, 0, {"type": "produce", "building": f.id, "unit": "light_tank"})
	SimFixture.run(w, 1.0)
	assert_eq(f.assist_n, 2)
	assert_eq(c.work_id, f.id, "actively assisting")
	a.res.ore = 0.0
	SimFixture.run(w, 1.0)
	assert_ne(f.stalled, "")
	assert_eq(f.assist_n, 0, "stalled factory: no assistance")
	assert_eq(c.work_id, -1)


func test_assist_rejects_enemy_and_unbuilt_targets() -> void:
	var c := w.spawn_unit(0, "constructor", f.pos + Vector2(0, 4))
	assert_false(Commands.issue(w, 1, {"type": "assist", "units": [c.id], "target": f.id}))
	var wall := SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, 22))
	assert_false(Commands.issue(w, 0, {"type": "assist", "units": [c.id], "target": wall.id}), "not a production building")
