extends GutTest
## Engineering: knowledge and materials are separate prerequisites.

var w: SimWorld
var a: Army


func before_each() -> void:
	w = SimFixture.world()
	a = w.armies[0]
	a.res.ore = 20000.0


func test_needs_an_institute() -> void:
	assert_true(Commands.issue(w, 0, {"type": "research", "tech": "aviation"}))
	SimFixture.run(w, 2.0)
	assert_eq(a.research_stalled, "No operational Research Institute")


func test_programme_completes_and_drains_materials() -> void:
	SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -8))
	var ore: float = a.res.ore
	Commands.issue(w, 0, {"type": "research", "tech": "ballistics"})
	SimFixture.run(w, 20.0)
	assert_gt(a.research_progress, 0.2)
	assert_lt(a.res.ore, ore)
	SimFixture.run(w, 40.0)
	assert_true(a.has_tech("ballistics"))
	assert_almost_eq(ore - a.res.ore, float(Defs.TECHS.ballistics.cost.ore), 5.0)


func test_prerequisites_enforced() -> void:
	assert_false(Research.available(a, "deep_survey"))
	assert_false(Commands.issue(w, 0, {"type": "research", "tech": "walker_systems"}))
	Commands.issue(w, 0, {"type": "research", "tech": "aviation"})
	assert_true(Research.available(a, "deep_survey"), "can queue behind its prerequisite")
	Commands.issue(w, 0, {"type": "research", "tech": "deep_survey"})
	Commands.issue(w, 0, {"type": "cancel_research", "tech": "aviation"})
	assert_false(a.research_queue.has("deep_survey"), "cancel cascades to dependants")


func test_rare_earth_programme_stalls_without_material() -> void:
	SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -8))
	a.res.rare = 0.0
	Commands.issue(w, 0, {"type": "research", "tech": "composite_armour"})
	SimFixture.run(w, 5.0)
	assert_eq(a.research_stalled, "Insufficient rare earths")
	assert_almost_eq(a.research_progress, 0.0, 0.0001)
	a.res.rare = 100.0
	SimFixture.run(w, 5.0)
	assert_eq(a.research_stalled, "")
	assert_gt(a.research_progress, 0.0)
