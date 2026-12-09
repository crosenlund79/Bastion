extends GutTest
## Operation 002 #006: the rare-earth acquisition checklist follows the
## army's real progress through the chain.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world()
	w.armies[0].res.ore = 50000.0


func _done() -> Array:
	return RareEarthGuide.steps(w, 0).map(func(s): return s.done)


func test_chain_order_and_progress() -> void:
	var labels: Array = RareEarthGuide.steps(w, 0).map(func(s): return s.label)
	assert_eq(labels, ["Research Institute", "Aviation Engineering", "Aircraft Plant", "Geological Survey Aircraft",
		"Discover a rare-earth deposit", "Harvest rare earths"])
	assert_eq(_done(), [false, false, false, false, false, false])
	assert_eq(RareEarthGuide.next_step(w, 0).label, "Research Institute")
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -8))
	SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 10))
	assert_eq(_done().slice(0, 2), [true, false])
	w.armies[0].techs["aviation"] = true
	var plant := SimFixture.build_near(w, 0, "airfield", SimFixture.toward_centre(w, 0, 16))
	assert_eq(_done().slice(0, 4), [true, true, true, false])
	w.spawn_unit(0, "survey", plant.pos)
	assert_eq(RareEarthGuide.next_step(w, 0).label, "Discover a rare-earth deposit")
	for d in w.map.deposits:
		if d.type == "rare":
			d.known[0] = true
			break
	assert_eq(RareEarthGuide.next_step(w, 0).label, "Harvest rare earths")
	w.armies[0].stats.rare_mined = 5.0
	assert_true(RareEarthGuide.next_step(w, 0).is_empty(), "chain complete")


func test_shortage_hint_points_to_next_step() -> void:
	w.armies[0].res.rare = 0.0
	var h := RareEarthGuide.shortage_hint(w, 0, 40.0)
	assert_string_contains(h, "Research Institute")
	assert_string_contains(h, "RARE EARTHS")
	w.armies[0].res.rare = 100.0
	assert_eq(RareEarthGuide.shortage_hint(w, 0, 40.0), "", "no hint when affordable")
	assert_string_contains(RareEarthGuide.summary(w, 0), "Next:")
