extends GutTest
## Ground pathfinding: structures block, unreachable goals fail cheaply.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world(1, false)


func test_path_avoids_structures() -> void:
	var a := Vector2(100.5, 128.5)
	var b := Vector2(112.5, 128.5)
	var direct := w.nav.find_path(Defs.MOVE_TRACKED, a, b)
	assert_false(direct.is_empty())
	# A wall of structures across the line.
	w.nav.set_blocked(Rect2i(106, 120, 1, 17), true)
	var p := w.nav.find_path(Defs.MOVE_TRACKED, a, b)
	assert_false(p.is_empty())
	for q in p:
		assert_false(int(q.x) == 106 and int(q.y) >= 120 and int(q.y) < 137, "path crosses wall at %s" % q)


func test_unreachable_goal_returns_partial_and_is_cached() -> void:
	var goal := Vector2(150.5, 150.5)
	# Box the goal in completely.
	w.nav.set_blocked(Rect2i(140, 140, 21, 1), true)
	w.nav.set_blocked(Rect2i(140, 160, 21, 1), true)
	w.nav.set_blocked(Rect2i(140, 140, 1, 21), true)
	w.nav.set_blocked(Rect2i(160, 140, 1, 21), true)
	var p := w.nav.find_path(Defs.MOVE_TRACKED, Vector2(120.5, 150.5), goal)
	assert_false(p.is_empty(), "partial path towards the box")
	assert_gt(p[p.size() - 1].distance_to(goal), 3.0)
	assert_eq(w.nav._partial.size(), 1, "unreachable goal remembered")
	var t0 := Time.get_ticks_usec()
	w.nav.find_path(Defs.MOVE_TRACKED, Vector2(121.5, 151.5), goal)
	var cached_us := Time.get_ticks_usec() - t0
	gut.p("cached unreachable search %d us" % cached_us)
	# Opening the box clears the cache.
	w.nav.set_blocked(Rect2i(140, 150, 1, 1), false)
	assert_eq(w.nav._partial.size(), 0)
