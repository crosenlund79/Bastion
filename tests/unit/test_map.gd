extends GutTest
## Qasr Basin: deterministic, point-symmetric, two starting territories,
## natural bottlenecks, basic deposits known and advanced ones hidden.

var map: GameMap


func before_all() -> void:
	map = MapGenerator.generate(1)


func test_deterministic() -> void:
	var m2 := MapGenerator.generate(1)
	assert_eq(m2.height, map.height)
	assert_eq(m2.deposits.size(), map.deposits.size())


func test_point_symmetric_terrain() -> void:
	var bad := 0
	for i in 400:
		var x := (i * 37) % 250 + 3
		var y := (i * 91) % 250 + 3
		if absf(map.level(x, y) - map.level(map.w - 1 - x, map.h - 1 - y)) > 0.6:
			bad += 1
	assert_lt(bad, 40, "mirror mismatch count %d" % bad)


func test_two_starts_on_high_ground() -> void:
	assert_eq(map.starts.size(), 2)
	for s in 2:
		var c := map.start_center(s)
		assert_gte(map.level(int(c.x), int(c.y)), 1.5, "base plateau")


func test_deposits_basic_known_and_rare_hidden() -> void:
	var ore := 0
	var rare := 0
	for d in map.deposits:
		if d.type == "ore":
			ore += 1
			assert_false(d.hidden)
			assert_true(d.is_known(0) and d.is_known(1))
		else:
			rare += 1
			assert_true(d.hidden)
			assert_false(d.is_known(0))
	assert_gte(ore, 8)
	assert_gte(rare, 2)


func test_terrain_affects_movement_classes() -> void:
	# Mechs (legged) can cross ground that tracked vehicles cannot.
	var tracked := 0
	var legged := 0
	for i in map.w * map.h:
		tracked += map.passable[Defs.MOVE_TRACKED][i]
		legged += map.passable[Defs.MOVE_LEGGED][i]
	assert_gt(legged, tracked)
	assert_lt(tracked, map.w * map.h, "some terrain is impassable")


func test_bases_connected_by_ground_and_chokes_defined() -> void:
	var nav := Navigation.new(map)
	assert_true(nav.reachable(Defs.MOVE_TRACKED, map.start_center(0) + Vector2(8, 0), map.start_center(1) + Vector2(-8, 0)))
	assert_false(map.chokes[0].is_empty(), "base approaches are bottlenecks")
