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
