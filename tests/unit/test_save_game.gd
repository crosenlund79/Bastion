extends GutTest
## Save / load: a saved match restores to the same state and plays on.

const SLOT := "test_roundtrip"

var w: SimWorld
var ais: Array


func before_all() -> void:
	w = SimFixture.world(2)
	ais = [AICommander.new(w, 0, 2), AICommander.new(w, 1, 3)]
	SimFixture.run(w, 420.0, ais)


func after_all() -> void:
	DirAccess.remove_absolute(SaveGame.path_for(SLOT))


func _roundtrip() -> Dictionary:
	var data := SaveGame.snapshot(w, ais, 2, {"player": 0, "speed_i": 1})
	assert_eq(SaveGame.write(data, SLOT), OK)
	var back := SaveGame.restore(SaveGame.read(SLOT))
	assert_false(back.is_empty(), "save file restores")
	return back


func test_restores_state() -> void:
	var r := _roundtrip()
	var w2: SimWorld = r.world
	assert_eq(w2.time, w.time)
	assert_eq(w2.units.size(), w.units.filter(func(u): return u.alive).size())
	assert_eq(w2.buildings.size(), w.buildings.filter(func(b): return b.alive).size())
	for i in w.armies.size():
		var a: Army = w.armies[i]
		var b: Army = w2.armies[i]
		assert_almost_eq(b.res.ore, a.res.ore, 0.001)
		assert_eq(b.techs.keys(), a.techs.keys())
		assert_eq(b.reserves.size(), a.reserves.size())
		assert_eq(b.fog.explored, a.fog.explored)
		assert_almost_eq(b.power_gen, a.power_gen, 0.01)
	for b in w.buildings:
		if not b.alive:
			continue
		var b2 := w2.get_entity(b.id) as SimBuilding
		assert_not_null(b2)
		if b2 == null:
			continue
		assert_eq(b2.tile, b.tile)
		assert_eq(b2.crew, b.crew)
		assert_almost_eq(b2.hp, b.hp, 0.001)
		assert_eq(w2.occupancy[b.tile.y * w2.map.w + b.tile.x], b.id, "occupancy rebuilt")
	for u in w.units:
		if not u.alive:
			continue
		var u2 := w2.get_entity(u.id) as SimUnit
		assert_not_null(u2)
		if u2 != null:
			assert_eq(u2.pos, u.pos)
			assert_eq(u2.orders.size(), u.orders.size())
	for i in w.map.deposits.size():
		assert_almost_eq(w2.map.deposits[i].extracted, w.map.deposits[i].extracted, 0.001)
	assert_eq(r.meta.player, 0)
	assert_eq(r.ais.size(), 2)
	assert_eq(r.ais[1].research_plan, ais[1].research_plan)


func test_restored_match_plays_on_like_the_original() -> void:
	var r := _roundtrip()
	var w2: SimWorld = r.world
	var ais2: Array = r.ais
	SimFixture.run(w, 120.0, ais)
	SimFixture.run(w2, 120.0, ais2)
	assert_almost_eq(w2.time, w.time, 0.001)
	assert_gt(w2.armies[1].stats.ore_mined, 0.0)
	# The simulation is deterministic, so the copy should stay in step.
	for i in w.armies.size():
		assert_almost_eq(w2.armies[i].res.ore, w.armies[i].res.ore, 1.0, "army %d ore in step" % i)
		assert_eq(w2.army_units(i).size(), w.army_units(i).size(), "army %d units in step" % i)


func test_rejects_unknown_data() -> void:
	assert_true(SaveGame.restore({}).is_empty())
	assert_true(SaveGame.restore({"version": 999}).is_empty())
