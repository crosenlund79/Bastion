extends GutTest
## Weapon ranges, target types, armour and powered/staffed defences.

var w: SimWorld


func before_each() -> void:
	w = SimFixture.world()
	for a in w.armies:
		a.fog.reveal_all()


func test_target_types() -> void:
	var tank := w.spawn_unit(0, "light_tank", Vector2(120, 120))
	var jet := w.spawn_unit(1, "fighter", Vector2(124, 120))
	var aa := w.spawn_unit(0, "aa_vehicle", Vector2(120, 124))
	var enemy_tank := w.spawn_unit(1, "light_tank", Vector2(124, 124))
	assert_false(Combat.can_attack(tank, jet), "tank guns cannot hit aircraft")
	assert_true(Combat.can_attack(aa, jet))
	assert_false(Combat.can_attack(aa, enemy_tank), "flak is anti-air only")
	assert_true(Combat.can_attack(tank, enemy_tank))


func test_artillery_outranges_defences() -> void:
	var art := w.spawn_unit(0, "artillery", Vector2(120, 120))
	var r := Combat.weapon_range(w, art, art.weapons[0])
	assert_gt(r, float(Defs.WEAPONS.turret_gun.range))


func test_heavy_beats_light_one_on_one() -> void:
	var h := w.spawn_unit(0, "heavy_tank", Vector2(120.5, 120.5))
	var l := w.spawn_unit(1, "light_tank", Vector2(126.5, 120.5))
	SimFixture.run(w, 40.0)
	assert_false(l.alive, "light tank destroyed")
	assert_true(h.alive)


func test_unpowered_defence_does_not_fire() -> void:
	var hc := w.hq(0).pos
	var dir := (Vector2(128, 128) - hc).normalized()
	w.armies[0].res.ore = 50000.0
	var node := SimFixture.build_near(w, 0, "node", hc + dir * (Defs.HEARTLAND_RADIUS + 22.0))
	var gun := SimFixture.build_near(w, 0, "gun", node.pos + dir * 4.0)
	PowerGrid.update(w, w.armies[0])
	assert_eq(gun.power_eff, 0.0)
	var t := w.spawn_unit(1, "light_tank", gun.pos + dir * 6.0)
	t.stance = SimUnit.STANCE_HOLD_FIRE
	SimFixture.run(w, 10.0)
	assert_almost_eq(t.hp, t.max_hp, 0.01, "unpowered gun stays silent")


func test_staffed_powered_defence_fires() -> void:
	var gun := SimFixture.build_near(w, 0, "gun", SimFixture.toward_centre(w, 0, 20))
	PowerGrid.update(w, w.armies[0])
	assert_gt(gun.power_eff, 0.0)
	var dir := (Vector2(128, 128) - gun.pos).normalized()
	var t := w.spawn_unit(1, "light_tank", gun.pos + dir * 7.0)
	t.stance = SimUnit.STANCE_HOLD_FIRE
	SimFixture.run(w, 10.0)
	assert_lt(t.hp, t.max_hp)


func test_attack_alerts_are_grouped_by_area() -> void:
	# A wall line under fire raises one "under attack" alert, not one per wall.
	var c := SimFixture.base(w, 0) + Vector2(8, 8)
	var walls := []
	for i in 6:
		var t := SimFixture.spot(w, 0, "wall", c + Vector2(i, 0))
		walls.append(SimFixture.build(w, 0, "wall", t))
	var tank := w.spawn_unit(1, "light_tank", c + Vector2(0, 6))
	w.drain_events()
	for b in walls:
		w.damage(b, 10.0, tank)
	assert_eq(_attack_alerts(), 1, "one alert for the wall line")
	# Elsewhere on the map, a new alert.
	var far := SimFixture.build(w, 0, "wall", SimFixture.spot(w, 0, "wall", c + Vector2(-25, -20)))
	w.damage(far, 10.0, tank)
	assert_eq(_attack_alerts(), 1, "new area: new alert")


func _attack_alerts() -> int:
	var n := 0
	for e in w.drain_events():
		if e.type == "notify" and e.army == 0 and e.kind == "attack":
			n += 1
	return n
