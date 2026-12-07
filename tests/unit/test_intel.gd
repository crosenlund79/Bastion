extends GutTest
## Fog of war, remembered structures and geological survey.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world()


func test_enemy_hidden_until_seen() -> void:
	var e := w.spawn_unit(1, "light_tank", Vector2(128, 128))
	SimFixture.run(w, 0.5)
	assert_false(w.visible_to(0, e))
	var scout := w.spawn_unit(0, "light_tank", Vector2(124, 128))
	SimFixture.run(w, 0.5)
	assert_true(w.visible_to(0, e))
	assert_true(w.visible_to(0, scout))


func test_enemy_structures_remembered_after_sight_lost() -> void:
	var hq1 := w.hq(1)
	var scout := w.spawn_unit(0, "light_tank", hq1.pos + Vector2(-9, 9))
	SimFixture.run(w, 0.5)
	assert_true(w.armies[0].known_buildings.has(hq1.id))
	w.kill(scout, null)
	SimFixture.run(w, 1.0)
	assert_false(w.visible_to(0, hq1))
	assert_true(w.armies[0].known_buildings.has(hq1.id), "remembered")


func test_survey_reveals_hidden_rare_earths() -> void:
	var a: Army = w.armies[0]
	var rare: Deposit = null
	for d in w.map.deposits:
		if d.hidden:
			rare = d
			break
	assert_false(rare.is_known(0))
	assert_gt(Survey.signal_at(w, rare.center), Survey.signal_at(w, Vector2(5, 5)), "signal stronger near minerals")
	Survey.scan(w, a, rare.center + Vector2(3, 0), 10.0)
	assert_true(rare.is_known(0))
	assert_false(rare.is_known(1), "knowledge is per army")
	assert_eq(a.stats.deposits_found, 1)


func test_survey_aircraft_auto_surveys() -> void:
	var a: Army = w.armies[0]
	var s := w.spawn_unit(0, "survey", SimFixture.toward_centre(w, 0, 6))
	assert_true(s.auto_survey)
	var before := 0
	for v in a.surveyed:
		before += v
	SimFixture.run(w, 60.0)
	var after := 0
	for v in a.surveyed:
		after += v
	assert_gt(after, before + 20, "survey coverage grows")
