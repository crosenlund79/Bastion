extends GutTest
## Autonomous harvesting: refinery comes with a harvester that mines known
## deposits and delivers to the refinery without orders.

var w: SimWorld
var a: Army


func before_each() -> void:
	w = SimFixture.world()
	a = w.armies[0]


func test_refinery_harvester_delivers_ore_autonomously() -> void:
	var r := SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	assert_not_null(r)
	var hs := w.army_units(0, "harvester")
	assert_eq(hs.size(), 1, "free harvester")
	var ore: float = a.res.ore
	SimFixture.run(w, 120.0)
	assert_gt(a.stats.ore_mined, 0.0)
	assert_gt(a.res.ore, ore, "ore delivered")
	var extracted := 0.0
	for d in w.map.deposits:
		extracted += d.extracted
	assert_gt(extracted, 0.0)


func test_harvester_never_targets_unknown_deposits() -> void:
	SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var h: SimUnit = w.army_units(0, "harvester")[0]
	for i in 20:
		var d := Harvesting.choose_deposit(w, h)
		assert_true(d.is_known(0))


func test_rare_earths_are_valued() -> void:
	SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var h: SimUnit = w.army_units(0, "harvester")[0]
	# Reveal every deposit; with no rare earths in stock a rare deposit at
	# moderate range should win over a crowded ore field.
	for d in w.map.deposits:
		d.known[0] = true
	var rare: Deposit = null
	for d in w.map.deposits:
		if d.type == "rare" and (rare == null or d.center.distance_to(h.pos) < rare.center.distance_to(h.pos)):
			rare = d
	h.pos = rare.center + Vector2(8, 0)
	assert_eq(Harvesting.choose_deposit(w, h).type, "rare")


func test_manual_harvest_order() -> void:
	SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var h: SimUnit = w.army_units(0, "harvester")[0]
	var target: Deposit = null
	for d in w.map.deposits:
		if d.type == "ore" and d.center.distance_to(h.pos) > 30:
			target = d
			break
	assert_true(Commands.issue(w, 0, {"type": "harvest", "units": [h.id], "deposit": target.id}))
	assert_eq(Harvesting.choose_deposit(w, h), target)
	var hidden := -1
	for d in w.map.deposits:
		if d.hidden:
			hidden = d.id
	assert_false(Commands.issue(w, 0, {"type": "harvest", "units": [h.id], "deposit": hidden}), "unknown deposit refused")


# --- Operation 002: shared deposits (001) and persistent assignments (005) ----------

func _nearest_ore(p: Vector2) -> Deposit:
	var best: Deposit = null
	for d in w.map.deposits:
		if d.type == "ore" and d.is_known(0) and (best == null or d.center.distance_to(p) < best.center.distance_to(p)):
			best = d
	return best


func test_many_harvesters_share_one_deposit_and_keep_delivering() -> void:
	var r := SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 16))
	var d := _nearest_ore(r.pos)
	for i in 7:
		w.spawn_unit(0, "harvester", r.pos + Vector2(i - 3, 4))
	var ids: Array = []
	for h in w.army_units(0, "harvester"):
		ids.append(h.id)
	assert_true(Commands.issue(w, 0, {"type": "harvest", "units": ids, "deposit": d.id}))
	var trips := {}
	for step in 360:   # 3 minutes in 0.5 s steps
		SimFixture.run(w, 0.5)
		for h in w.army_units(0, "harvester"):
			if h.h_state == SimUnit.H_UNLOAD:
				trips[h.id] = true
	var slots := {}
	for h in w.army_units(0, "harvester"):
		assert_eq(h.h_manual_deposit, d.id, "assignment kept")
		if h.h_slot >= 0 and h.h_state == SimUnit.H_HARVEST:
			slots[h.h_slot] = slots.get(h.h_slot, 0) + 1
	assert_gte(trips.size(), ids.size() - 1, "(nearly) every harvester completed a delivery: %d of %d" % [trips.size(), ids.size()])
	for k in slots:
		assert_lte(slots[k], 1, "harvesters spread over separate extraction slots")


func test_unassigned_harvester_takes_the_nearest_reachable_deposit() -> void:
	SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var h: SimUnit = w.army_units(0, "harvester")[0]
	var near := _nearest_ore(h.pos)
	assert_eq(Harvesting.choose_deposit(w, h), near)


func test_assignment_persists_through_danger_and_can_be_cleared() -> void:
	var r := SimFixture.build_near(w, 0, "refinery", SimFixture.toward_centre(w, 0, 10))
	var h: SimUnit = w.army_units(0, "harvester")[0]
	var near := _nearest_ore(h.pos)
	var far: Deposit = null
	for d in w.map.deposits:
		if d.type == "ore" and d.is_known(0) and d != near and (far == null or d.center.distance_to(r.pos) > far.center.distance_to(r.pos)):
			far = d
	assert_true(Commands.issue(w, 0, {"type": "harvest", "units": [h.id], "deposit": far.id}))
	SimFixture.run(w, 5.0)
	assert_eq(h.h_deposit, far.id, "goes to the assigned deposit, not the nearer one")
	# Under fire: withdraws, but keeps the assignment and does not mine elsewhere.
	h.last_hit_time = w.time
	h.h_state = SimUnit.H_HARVEST
	SimFixture.run(w, 0.2)
	assert_eq(h.h_manual_deposit, far.id, "assignment survives withdrawal")
	assert_null(Harvesting.choose_deposit(w, h), "waits rather than mining elsewhere")
	SimFixture.run(w, Harvesting.AVOID_TIME_ASSIGNED + 1.0)
	assert_eq(Harvesting.choose_deposit(w, h), far, "returns after the pause")
	assert_true(Commands.issue(w, 0, {"type": "harvest_auto", "units": [h.id]}))
	assert_eq(h.h_manual_deposit, -1)
	assert_eq(Harvesting.choose_deposit(w, h), near, "cleared: nearest again")
