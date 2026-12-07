extends GutTest
## Fifteen minutes of AI vs AI: both sides develop, fight, and the
## simulation stays within its per-tick budget.

var w: SimWorld


func before_all() -> void:
	w = SimFixture.world(2)
	w.record_events = false
	var ais := [AICommander.new(w, 0, 2), AICommander.new(w, 1, 3)]
	var t0 := Time.get_ticks_msec()
	SimFixture.run(w, 900.0, ais)
	var ms := Time.get_ticks_msec() - t0
	set_meta("ms_per_tick", ms / 9000.0)


func test_both_sides_develop() -> void:
	for i in 2:
		assert_gte(w.army_buildings(i).size(), 12, "army %d structures" % i)
		assert_gt(w.armies[i].stats.units_built, 8)
		assert_gte(w.armies[i].techs.size(), 3)


func test_fighting_happens_after_grace() -> void:
	var kills: int = w.armies[0].stats.kills + w.armies[1].stats.kills
	assert_gt(kills, 0)


func test_tick_budget() -> void:
	var ms: float = get_meta("ms_per_tick")
	gut.p("AI vs AI: %.2f ms per tick (sim + 2 AIs)" % ms)
	assert_lt(ms, 10.0)
