extends GutTest
## The AI commander plays by the same rules (Commands only, own fog).

var w: SimWorld
var ai: AICommander


func before_all() -> void:
	w = SimFixture.world(3)
	ai = AICommander.new(w, 1, 3)
	SimFixture.run(w, 360.0, [ai])


func test_builds_an_economy() -> void:
	assert_gte(w.army_buildings(1, "power_plant").size(), 1)
	assert_gte(w.army_buildings(1, "refinery").size(), 1)
	assert_gte(w.army_buildings(1, "factory").size(), 1)
	assert_gt(w.armies[1].stats.ore_mined, 0.0)


func test_builds_defences_and_researches() -> void:
	var defences := w.army_buildings(1, "gun").size() + w.army_buildings(1, "aa_site").size()
	assert_gte(defences, 1)
	assert_true(not w.armies[1].techs.is_empty() or not w.armies[1].research_queue.is_empty())


func test_respects_grace_period() -> void:
	assert_lt(w.time, AICommander.GRACE)
	assert_eq(ai.wave, 0, "no attack wave before the grace period")
	assert_eq(w.armies[0].stats.buildings_lost, 0)


func test_never_targets_unknown_buildings() -> void:
	# Every attack order the AI gives refers to something it can know about.
	for u in w.army_units(1):
		for o in u.orders:
			if o.t == "attack":
				var t := w.get_entity(o.id)
				if t != null:
					assert_true(w.visible_to(1, t) or w.armies[1].known_buildings.has(t.id))
