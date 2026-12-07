extends GutTest
## Personnel: staffing from reserves, passive experience, casualties,
## replenishment, experience lost with the dead and modest bonuses.

var w: SimWorld
var a: Army


func before_each() -> void:
	w = SimFixture.world()
	a = w.armies[0]


func test_start_staffs_command_from_reserves() -> void:
	var hq := w.hq(0)
	assert_eq(hq.crew.size(), hq.staff_required())
	assert_eq(a.reserves.size(), Defs.PERSONNEL_START - hq.staff_required())


func test_new_structure_is_staffed_and_gains_experience() -> void:
	var r := SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	assert_eq(r.crew.size(), r.staff_required())
	assert_almost_eq(r.avg_xp(), 0.0, 0.001)
	var hq := w.hq(0)
	SimFixture.run(w, 60.0)
	assert_almost_eq(hq.avg_xp(), 60.0, 2.0, "HQ staff gain 1 XP/s")


func test_experience_gives_modest_bonus() -> void:
	var r := SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	var fresh := r.efficiency()
	for i in r.crew.size():
		r.crew[i] = Defs.XP_VETERAN
	assert_almost_eq(r.xp_bonus(), Defs.XP_MAX_BONUS, 0.001)
	assert_almost_eq(r.efficiency(), fresh * (1.0 + Defs.XP_MAX_BONUS), 0.01)


func test_casualties_and_replenishment() -> void:
	var r := SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	for i in r.crew.size():
		r.crew[i] = 300.0
	var reserves := a.reserves.size()
	w.damage(r, r.max_hp * 0.5, null)
	assert_lt(r.crew.size(), r.staff_required(), "attack kills crew")
	assert_gt(a.stats.personnel_lost, 0)
	assert_gt(a.stats.xp_lost, 0.0, "veterans' experience is lost")
	Personnel.update(w, a, 1.0)
	assert_eq(r.crew.size(), r.staff_required(), "reserves replace the dead")
	assert_lt(a.reserves.size(), reserves)
	assert_lt(r.avg_xp(), 300.0, "replacements are less experienced")


func test_destroyed_structure_survivors_return_with_experience() -> void:
	var r := SimFixture.build_near(w, 0, "research", SimFixture.toward_centre(w, 0, 12))
	for i in r.crew.size():
		r.crew[i] = 250.0
	var before := a.reserves.size()
	w.kill(r, null)
	var returned := a.reserves.size() - before
	assert_gt(returned + a.stats.personnel_lost, 0)
	assert_eq(returned + a.stats.personnel_lost, r.staff_required())
	if returned > 0:
		assert_true(a.reserves.has(250.0), "survivors keep their experience")


func test_recruitment_until_cap() -> void:
	var n := a.reserves.size()
	SimFixture.run(w, Defs.RECRUIT_INTERVAL * 3 + 1.0)
	assert_gt(a.reserves.size(), n)
