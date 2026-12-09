extends GutTest
## Drag formations (Operation 002 #004): shapes, width and facing, terrain
## snapping, ordering, and that units actually arrive without deadlocks.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world()


func _tanks(n: int, at: Vector2) -> Array:
	var out: Array = []
	for i in n:
		out.append(w.spawn_unit(0, "light_tank", at + Vector2((i % 4) * 1.8, (i / 4) * 1.8)))
	return out


func _open_point(near: Vector2) -> Vector2:
	var t := w.nav.nearest_open(Defs.MOVE_TRACKED, Vector2i(int(near.x), int(near.y)), 20)
	return Vector2(t.x + 0.5, t.y + 0.5)


func test_shapes_have_expected_rows() -> void:
	assert_eq(Formation.shape_rows(8, 20.0, "line", 1.7).size(), 1, "wide line: one row")
	assert_eq(Formation.shape_rows(8, 4.0, "line", 1.7).size(), 3, "narrow line wraps")
	var col := Formation.shape_rows(9, 30.0, "column", 1.7)
	assert_eq(col.size(), 3, "column is at most three abreast")
	var wedge := Formation.shape_rows(6, 10.0, "wedge", 1.7)
	assert_eq(wedge.map(func(r): return r.size()), [1, 2, 3], "wedge rows widen")
	var block := Formation.shape_rows(9, 1.0, "block", 1.7)
	assert_eq(block.size(), 3, "block never thinner than a square")
	for shape in Formation.SHAPES:
		var n := 0
		for r in Formation.shape_rows(13, 12.0, shape, 1.7):
			n += r.size()
		assert_eq(n, 13, "%s holds every unit" % shape)


func test_line_spans_the_drag_width_and_faces_forward() -> void:
	var c := _open_point(SimFixture.toward_centre(w, 0, 30))
	var units := _tanks(6, c + Vector2(0, 12))
	var a := c + Vector2(-8, 0)
	var b := c + Vector2(8, 0)
	var face := Formation.drag_facing(units, a, b)
	assert_almost_eq(face.dot(Vector2(0, -1)), 1.0, 0.01, "faces away from the group")
	var slots := Formation.shaped_slots(w, units, c, face, 16.0, "line")
	var xs: Array = slots.values().map(func(p): return p.x)
	assert_gt(xs.max() - xs.min(), 10.0, "spread across the drag width")
	var keys := {}
	for p in slots.values():
		keys[Vector2i(int(p.x), int(p.y))] = true
	assert_eq(keys.size(), 6, "distinct tiles")


func test_slots_snap_to_open_ground() -> void:
	# A front line dragged straight across the Industrial Command footprint.
	var hq := w.hq(0)
	var units := _tanks(8, SimFixture.toward_centre(w, 0, 14))
	var slots := Formation.shaped_slots(w, units, hq.pos, Vector2(0, -1), 12.0, "block")
	for p in slots.values():
		assert_true(w.nav.is_open(Defs.MOVE_TRACKED, int(p.x), int(p.y)), "slot %s open" % p)


func test_formation_move_arrives_and_turns_to_face() -> void:
	var c := _open_point(SimFixture.toward_centre(w, 0, 32))
	var units := _tanks(8, _open_point(SimFixture.toward_centre(w, 0, 14)))
	var ids: Array = units.map(func(u): return u.id)
	var face := Vector2(1, 0)
	assert_true(Commands.issue(w, 0, {"type": "move", "units": ids, "pos": c,
		"formation": {"shape": "wedge", "facing": face, "width": 8.0}}))
	SimFixture.run(w, 60.0)
	for u in units:
		assert_true(u.orders.is_empty(), "unit %d arrived (no deadlock)" % u.id)
		assert_lt(u.pos.distance_to(c), 12.0)
		assert_lt(absf(angle_difference(u.facing, 0.0)), 0.3, "faces the formation direction")
