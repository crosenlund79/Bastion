extends GutTest
## Power generation, consumption, brownout priorities and physical
## distribution through pylon chains to remote Defence Nodes.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world()
	w.armies[0].fog.reveal_all()
	w.armies[0].res.ore = 100000.0


func test_heartland_brownout_supplies_defences_first() -> void:
	var a: Army = w.armies[0]
	var f := SimFixture.build_near(w, 0, "factory", SimFixture.toward_centre(w, 0, 12))
	var g := SimFixture.build_near(w, 0, "gun", SimFixture.toward_centre(w, 0, 22))
	PowerGrid.update(w, a)
	assert_gt(a.power_use, a.power_gen, "factory overloads the HQ's supply")
	assert_almost_eq(g.power_eff, 1.0, 0.001, "defence fully supplied")
	assert_lt(f.power_eff, 1.0, "industry browns out")
	var p := SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -8))
	PowerGrid.update(w, a)
	assert_not_null(p)
	assert_almost_eq(f.power_eff, 1.0, 0.001, "plant restores industry")


func test_remote_node_needs_a_pylon_chain() -> void:
	var a: Army = w.armies[0]
	var hc := w.hq(0).pos
	var dir := (Vector2(128, 128) - hc).normalized()
	var node := SimFixture.build_near(w, 0, "node", hc + dir * (Defs.HEARTLAND_RADIUS + 22.0))
	assert_not_null(node)
	var gun := SimFixture.build_near(w, 0, "gun", node.pos + dir * 5.0)
	assert_not_null(gun, "defences allowed in a node zone")
	PowerGrid.update(w, a)
	assert_false(node.connected)
	assert_eq(gun.power_eff, 0.0, "no line, no power")
	# Pylons every ~9 tiles from the heartland edge.
	var pylons: Array = []
	var d0 := Defs.HEARTLAND_RADIUS + 6.0
	while d0 < hc.distance_to(node.pos) - 4.0:
		var pl := SimFixture.build_near(w, 0, "pylon", hc + dir * d0)
		assert_not_null(pl)
		pylons.append(pl)
		d0 += 9.0
	PowerGrid.update(w, a)
	assert_true(node.connected, "chain connects the node")
	assert_gt(gun.power_eff, 0.0)
	assert_false(a.power_links.is_empty())
	# Cutting the line disconnects everything downstream.
	w.kill(pylons[0], null)
	PowerGrid.update(w, a)
	assert_false(node.connected)
	assert_eq(gun.power_eff, 0.0)


func test_industry_must_stay_in_heartland() -> void:
	var far := SimFixture.toward_centre(w, 0, Defs.HEARTLAND_RADIUS + 10)
	var why := Commands.can_place(w, 0, "factory", Vector2i(far))
	assert_eq(why, "Industry must be inside the heartland")
	assert_ne(Commands.can_place(w, 0, "gun", Vector2i(far)), "", "defences need heartland or node zone")
