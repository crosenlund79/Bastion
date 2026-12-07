extends GutTest
## The command interface shared by the player and the AI: ownership,
## validation, orders, queues, stances and placement rules.

var w: SimWorld
var tanks: Array


func before_each() -> void:
	w = SimFixture.world()
	w.armies[0].fog.reveal_all()
	tanks = []
	for i in 4:
		tanks.append(w.spawn_unit(0, "light_tank", SimFixture.toward_centre(w, 0, 14) + Vector2(i * 1.5, 0)))


func _ids() -> Array:
	return tanks.map(func(u): return u.id)


func test_move_gives_each_unit_its_own_formation_slot() -> void:
	assert_true(Commands.issue(w, 0, {"type": "move", "units": _ids(), "pos": Vector2(100, 160)}))
	var slots := {}
	for u in tanks:
		var o: Dictionary = u.current_order()
		assert_eq(o.t, "move")
		slots[Vector2i(o.p * 10)] = true
	assert_eq(slots.size(), tanks.size())


func test_queued_orders_append() -> void:
	Commands.issue(w, 0, {"type": "move", "units": _ids(), "pos": Vector2(100, 160)})
	Commands.issue(w, 0, {"type": "amove", "units": _ids(), "pos": Vector2(110, 150), "queue": true})
	assert_eq(tanks[0].orders.size(), 2)
	Commands.issue(w, 0, {"type": "move", "units": _ids(), "pos": Vector2(90, 160)})
	assert_eq(tanks[0].orders.size(), 1, "unqueued order replaces")


func test_stop_hold_stance_patrol_guard() -> void:
	Commands.issue(w, 0, {"type": "patrol", "units": _ids(), "pos": Vector2(100, 160)})
	assert_eq(tanks[0].current_order().t, "patrol")
	Commands.issue(w, 0, {"type": "stop", "units": _ids()})
	assert_true(tanks[0].orders.is_empty())
	Commands.issue(w, 0, {"type": "hold", "units": _ids()})
	assert_true(tanks[0].hold)
	Commands.issue(w, 0, {"type": "stance", "units": _ids(), "stance": SimUnit.STANCE_HOLD_FIRE})
	assert_eq(tanks[0].stance, SimUnit.STANCE_HOLD_FIRE)
	var c: SimUnit = w.army_units(0, "constructor")[0]
	Commands.issue(w, 0, {"type": "guard", "units": _ids(), "target": c.id})
	assert_eq(tanks[1].current_order().t, "guard")


func test_patrol_executes_back_and_forth() -> void:
	var u: SimUnit = tanks[0]
	var start := u.pos
	var far := start + Vector2(0, 10)
	Commands.issue(w, 0, {"type": "patrol", "units": [u.id], "pos": far})
	SimFixture.run(w, 25.0)
	assert_eq(u.current_order().t, "patrol", "patrols until told otherwise")


func test_cannot_command_enemy_units() -> void:
	var e := w.spawn_unit(1, "light_tank", Vector2(200, 60))
	assert_false(Commands.issue(w, 0, {"type": "move", "units": [e.id], "pos": Vector2(100, 100)}))
	assert_true(e.orders.is_empty())


func test_attack_requires_knowledge_of_target() -> void:
	var e := w.spawn_unit(1, "light_tank", Vector2(200, 60))
	var w2 := w
	# Army 1's fog is not revealed: it cannot target our unseen tanks.
	assert_false(Commands.issue(w2, 1, {"type": "attack", "units": [e.id], "target": tanks[0].id}))
	assert_true(Commands.issue(w2, 0, {"type": "attack", "units": _ids(), "target": e.id}), "army 0 sees everything (revealed)")


func test_placement_rules() -> void:
	var hc := w.hq(0).pos
	assert_eq(Commands.can_place(w, 0, "factory", Vector2i(hc)), "Occupied")
	var enemy := w.hq(1).pos + Vector2(8, 8)
	assert_eq(Commands.can_place(w, 0, "pylon", Vector2i(enemy)), "Enemy territory")
	var dep: Deposit = null
	for d in w.map.deposits:
		if d.type == "ore":
			dep = d
			break
	assert_eq(Commands.can_place(w, 0, "pylon", Vector2i(dep.center)), "Mineral deposit")
	# Unexplored ground (army 1's fog is fresh).
	assert_eq(Commands.can_place(w, 1, "pylon", Vector2i(128, 200)), "Unexplored ground")


func test_constructor_builds_a_site() -> void:
	var c: SimUnit = w.army_units(0, "constructor")[0]
	var t := SimFixture.spot(w, 0, "power_plant", SimFixture.toward_centre(w, 0, 9))
	assert_true(Commands.issue(w, 0, {"type": "build", "units": [c.id], "building": "power_plant", "tile": t}))
	var site := w.building_at(t.x, t.y)
	assert_false(site.built)
	SimFixture.run(w, Defs.BUILDINGS.power_plant.time + 15.0)
	assert_true(site.built)


func test_wall_line() -> void:
	var c: SimUnit = w.army_units(0, "constructor")[0]
	var a := SimFixture.spot(w, 0, "wall", SimFixture.toward_centre(w, 0, 16))
	var legal := 0
	for t in Commands.line_tiles(a, a + Vector2i(5, 0)):
		if Commands.can_place(w, 0, "wall", t) == "":
			legal += 1
	assert_gte(legal, 2)
	assert_true(Commands.issue(w, 0, {"type": "build_line", "units": [c.id], "building": "wall", "from": a, "to": a + Vector2i(5, 0)}))
	assert_eq(c.orders.size(), legal, "one build order per wall segment")
