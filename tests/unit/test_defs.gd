extends GutTest
## Data integrity of units, structures, weapons and the engineering tree.


func test_every_unit_has_valid_weapons_factories_and_tech() -> void:
	for id in Defs.UNITS:
		var u: Dictionary = Defs.UNITS[id]
		for w in u.weapons:
			assert_true(Defs.WEAPONS.has(w), "%s weapon %s" % [id, w])
		assert_false(u.made_at.is_empty(), "%s has a factory" % id)
		for b in u.made_at:
			assert_true(Defs.BUILDINGS.has(b), "%s made at %s" % [id, b])
			assert_true(Defs.BUILDINGS[b].get("produces", []).has(id), "%s listed in %s.produces" % [id, b])
		assert_true(u.tech == "" or Defs.TECHS.has(u.tech), "%s tech" % id)


func test_required_unit_roster_present_without_infantry_naval_or_commander() -> void:
	for id in ["constructor", "harvester", "light_tank", "heavy_tank", "mech", "artillery", "aa_vehicle", "survey", "fighter", "gunship"]:
		assert_true(Defs.UNITS.has(id), id)
	assert_eq(Defs.UNITS.size(), 10)
	for id in Defs.UNITS:
		assert_ne(Defs.UNITS[id].move, -1)


func test_tech_tree_is_acyclic_and_references_exist() -> void:
	var done := {}
	var guard := 0
	while done.size() < Defs.TECHS.size() and guard < 20:
		guard += 1
		for t in Defs.TECHS:
			var ok := true
			for r in Defs.TECHS[t].requires:
				assert_true(Defs.TECHS.has(r), "%s requires %s" % [t, r])
				ok = ok and done.has(r)
			if ok:
				done[t] = true
	assert_eq(done.size(), Defs.TECHS.size(), "every tech reachable")
	for t in Defs.TECH_ORDER:
		assert_true(Defs.TECHS.has(t))


func test_rare_earth_gates_exist_separately_from_knowledge() -> void:
	# Advanced units need both knowledge (tech) and rare earths (cost).
	for id in ["heavy_tank", "mech", "gunship"]:
		var u: Dictionary = Defs.UNITS[id]
		assert_ne(u.tech, "")
		assert_gt(float(u.cost.rare), 0.0, id)
	var rare_tech := 0
	for t in Defs.TECHS:
		if Defs.TECHS[t].cost.rare > 0:
			rare_tech += 1
	assert_gt(rare_tech, 0)


func test_armour_matrix_complete() -> void:
	for k in Defs.ARMOUR:
		for a in ["light", "medium", "heavy", "structure", "wall", "air"]:
			assert_true(Defs.ARMOUR[k].has(a), "%s vs %s" % [k, a])
	assert_gt(Defs.armour_mult("cannon", "heavy"), Defs.armour_mult("mg", "heavy"))
	assert_gt(Defs.armour_mult("he", "structure"), Defs.armour_mult("mg", "structure"))


func test_buildings_have_zone_power_and_staff() -> void:
	for id in Defs.BUILDINGS:
		var b: Dictionary = Defs.BUILDINGS[id]
		assert_true(b.has("zone") and b.has("power") and b.has("staff"), id)
	assert_gt(float(Defs.BUILDINGS.power_plant.power), 0.0)
	assert_lt(float(Defs.BUILDINGS.factory.power), 0.0)
	assert_true(Defs.BUILDINGS.gun.get("defence", false))
