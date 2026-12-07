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
