extends GutTest
## The guided objectives follow the real game state.

func test_steps_follow_the_loop() -> void:
	var w := SimFixture.world(1)
	var o := Objectives.new()
	o.update(w, 0)
	assert_eq(o.count_done(), 0)
	assert_eq(o.current().id, "power")
	SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -10))
	SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var newly := o.update(w, 0)
	assert_eq(newly, ["power", "refinery"])
	assert_eq(o.current().id, "factory")


func test_done_steps_stay_done() -> void:
	var w := SimFixture.world(1)
	var o := Objectives.new()
	var p := SimFixture.build_near(w, 0, "power_plant", SimFixture.toward_centre(w, 0, -10))
	o.update(w, 0)
	w.kill(p, null)
	o.update(w, 0)
	assert_true(o.done.has("power"), "losing the plant does not undo the objective")


func test_secure_needs_a_powered_node_at_a_known_rare_deposit() -> void:
	var w := SimFixture.world(1)
	var dep: Deposit = null
	for d in w.map.deposits:
		if d.type == "rare":
			dep = d
			break
	assert_not_null(dep)
	assert_false(Objectives.check(w, 0, "discover"))
	dep.known[0] = true
	assert_true(Objectives.check(w, 0, "discover"))
	assert_false(Objectives.check(w, 0, "secure"), "no node yet")


func test_every_step_has_text() -> void:
	var ids := {}
	for s in Objectives.STEPS:
		assert_false(String(s.title).is_empty())
		assert_gt(String(s.hint).length(), 20)
		assert_false(ids.has(s.id), "unique id")
		ids[s.id] = true
