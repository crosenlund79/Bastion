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


func test_attacks_only_what_it_knows() -> void:
	# Runs last: continues the match past the grace period until the first
	# wave attacks. The AI attack-moves towards a structure it has discovered,
	# else towards the enemy's start location (public map knowledge); direct
	# attack orders only name entities army 1 can see or has discovered.
	var amoves := 0
	var bad := []
	for step in 400:
		SimFixture.run(w, 3.0, [ai])
		for u in w.army_units(1):
			for o in u.orders:
				if o.t == "attack":
					var t := w.get_entity(o.id)
					if t != null and not (w.visible_to(1, t) or w.armies[1].known_buildings.has(t.id)):
						bad.append("attack on unknown %d" % t.id)
				elif o.t == "amove":
					amoves += 1
					var p: Vector2 = o.p
					var ok := p.distance_to(w.map.start_center(0)) < 14.0
					for id in w.armies[1].known_buildings:
						if p.distance_to(w.armies[1].known_buildings[id].pos) < 14.0:
							ok = true
					if not ok:
						bad.append("amove to unknown point %s" % p)
		if ai.wave > 0 and amoves > 0:
			break
	assert_gt(ai.wave, 0, "an attack wave launched after the grace period")
	assert_gt(amoves, 0, "attack-move orders were issued")
	assert_eq(bad, [], "no order is aimed at unknown enemy positions")
